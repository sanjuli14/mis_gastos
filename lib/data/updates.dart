import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import '../core/app_info.dart';

/// Una versión publicada en las Releases del repositorio.
class ReleaseInfo {
  const ReleaseInfo({
    required this.tag,
    required this.version,
    required this.build,
    required this.notes,
    required this.publishedAt,
    required this.assets,
  });

  final String tag;
  final String version;
  final int build;

  /// Novedades de la versión (la parte del changelog, sin los detalles técnicos).
  final String notes;
  final DateTime publishedAt;

  /// Archivos de la release por nombre: URL de descarga y tamaño en bytes.
  final Map<String, ({String url, int size})> assets;

  String get label => 'v$version';
}

/// Separador que pone el workflow entre las novedades y los detalles técnicos.
const releaseDetailsMarker = '<!-- detalles -->';

final _tagRe = RegExp(r'^v(\d+\.\d+\.\d+)-build(\d+)$');

/// "v1.2.0-build7" → (version: "1.2.0", build: 7), o null si no sigue el formato.
({String version, int build})? parseTag(String tag) {
  final m = _tagRe.firstMatch(tag.trim());
  if (m == null) return null;
  return (version: m.group(1)!, build: int.parse(m.group(2)!));
}

/// Solo las novedades de las notas de una release.
String releaseNotes(String body) {
  final i = body.indexOf(releaseDetailsMarker);
  return (i < 0 ? body : body.substring(0, i)).trim();
}

/// Interpreta la respuesta de la API de Releases de GitHub. Descarta borradores,
/// prereleases y tags con otro formato; ordena de la más nueva a la más vieja.
List<ReleaseInfo> parseReleases(String json) {
  final list = jsonDecode(json) as List;
  final out = <ReleaseInfo>[];
  for (final r in list.cast<Map<String, dynamic>>()) {
    if (r['draft'] == true || r['prerelease'] == true) continue;
    final tag = parseTag((r['tag_name'] as String?) ?? '');
    if (tag == null) continue;
    final assets = <String, ({String url, int size})>{
      for (final a in ((r['assets'] as List?) ?? const []).cast<Map<String, dynamic>>())
        a['name'] as String: (url: a['browser_download_url'] as String, size: (a['size'] as num?)?.toInt() ?? 0),
    };
    out.add(ReleaseInfo(
      tag: r['tag_name'] as String,
      version: tag.version,
      build: tag.build,
      notes: releaseNotes((r['body'] as String?) ?? ''),
      publishedAt: DateTime.tryParse((r['published_at'] as String?) ?? '')?.toLocal() ?? DateTime(2000),
      assets: assets,
    ));
  }
  out.sort((a, b) => b.build.compareTo(a.build));
  return out;
}

/// APK que corresponde al teléfono según sus arquitecturas (las de Android
/// vienen ordenadas por preferencia). Devuelve (archivo, clave en version.json).
({String file, String key}) apkForAbis(List<String> abis) {
  if (abis.contains('arm64-v8a')) return (file: 'mis-balas.apk', key: 'arm64');
  return (file: 'mis-balas-32bits.apk', key: 'arm32');
}

/// Huella SHA-256 esperada del APK según el version.json de la release.
String? expectedSha256(String versionJson, String key) {
  final data = jsonDecode(versionJson) as Map<String, dynamic>;
  final app = (data['apps'] as Map<String, dynamic>?)?[key] as Map<String, dynamic>?;
  return (app?['sha256'] as String?)?.toLowerCase();
}

class UpdateException implements Exception {
  const UpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Acceso a internet de la sección Actualizaciones (lo único de la app que lo usa).
class UpdateService {
  UpdateService({HttpClient? client}) : _client = client ?? HttpClient();

  final HttpClient _client;
  static const _timeout = Duration(seconds: 20);

  static Uri get releasesApi => Uri.parse('https://api.github.com/repos/${AppInfo.repoSlug}/releases?per_page=30');

  Future<String> _getText(Uri uri, {Map<String, String> headers = const {}}) async {
    try {
      final req = await _client.getUrl(uri).timeout(_timeout);
      req.headers.set(HttpHeaders.userAgentHeader, 'MisBalas-App');
      headers.forEach(req.headers.set);
      final res = await req.close().timeout(_timeout);
      final body = await res.transform(utf8.decoder).join().timeout(_timeout);
      if (res.statusCode == 403 || res.statusCode == 429) {
        throw const UpdateException('GitHub limitó las consultas. Prueba de nuevo en un rato.');
      }
      if (res.statusCode != 200) throw UpdateException('El servidor respondió ${res.statusCode}.');
      return body;
    } on UpdateException {
      rethrow;
    } on SocketException {
      throw const UpdateException('Sin conexión a internet.');
    } on TimeoutException {
      throw const UpdateException('La conexión tardó demasiado.');
    } on HandshakeException {
      throw const UpdateException('No se pudo establecer una conexión segura.');
    } on HttpException catch (e) {
      throw UpdateException('Error de conexión: ${e.message}');
    }
  }

  Future<List<ReleaseInfo>> fetchReleases() async =>
      parseReleases(await _getText(releasesApi, headers: {'Accept': 'application/vnd.github+json'}));

  Future<String> fetchText(String url) => _getText(Uri.parse(url));

  /// Descarga [url] en [dest] informando el progreso (0..1, o null si no se
  /// conoce el tamaño). Se puede cancelar con [cancel].
  Future<void> download(
    String url,
    File dest, {
    required void Function(int received, int total) onProgress,
    Completer<void>? cancel,
  }) async {
    final tmp = File('${dest.path}.part');
    IOSink? sink;
    try {
      final req = await _client.getUrl(Uri.parse(url)).timeout(_timeout);
      req.headers.set(HttpHeaders.userAgentHeader, 'MisBalas-App');
      final res = await req.close().timeout(_timeout);
      if (res.statusCode != 200) throw UpdateException('La descarga falló (${res.statusCode}).');
      final total = res.contentLength;
      var received = 0;
      await tmp.parent.create(recursive: true);
      sink = tmp.openWrite();
      await for (final chunk in res.timeout(_timeout)) {
        if (cancel?.isCompleted ?? false) throw const UpdateException('Descarga cancelada.');
        sink.add(chunk);
        received += chunk.length;
        onProgress(received, total);
      }
      await sink.flush();
      await sink.close();
      sink = null;
      if (await dest.exists()) await dest.delete();
      await tmp.rename(dest.path);
    } on SocketException {
      throw const UpdateException('Se perdió la conexión durante la descarga.');
    } on TimeoutException {
      throw const UpdateException('La descarga se detuvo por falta de conexión.');
    } finally {
      await sink?.close();
      if (await tmp.exists()) await tmp.delete();
    }
  }

  static Future<String> sha256Of(File f) async => (await sha256.bind(f.openRead()).first).toString();
}
