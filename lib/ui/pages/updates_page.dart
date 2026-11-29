import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../data/updates.dart';
import '../widgets/common.dart';

const _channel = MethodChannel('mis_balas/updates');

/// Número de build propio de la app. Con `--split-per-abi` Flutter suma
/// 1000 × código de arquitectura al versionCode (p. ej. 2001 = arm64, build 1).
int localBuild(String versionCode) => (int.tryParse(versionCode) ?? 0) % 1000;

enum _Status { checking, upToDate, available, downloading, ready, error }

/// Actualizaciones: changelog por versión y descarga e instalación de la
/// última versión. Es la única parte de la app que usa internet.
class UpdatesPage extends StatefulWidget {
  const UpdatesPage({super.key, this.service});

  /// Para pruebas: un servicio que no sale a internet.
  final UpdateService? service;

  @override
  State<UpdatesPage> createState() => _UpdatesPageState();
}

class _UpdatesPageState extends State<UpdatesPage> {
  late final UpdateService _service = widget.service ?? UpdateService();
  _Status _status = _Status.checking;
  String _version = '';
  int _build = 0;
  List<ReleaseInfo> _releases = [];
  String? _error;
  int _received = 0;
  int _total = 0;
  File? _apk;
  Completer<void>? _cancel;

  ReleaseInfo? get _latest => _releases.isEmpty ? null : _releases.first;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void dispose() {
    _cancelDownload();
    super.dispose();
  }

  void _cancelDownload() {
    final c = _cancel;
    if (c != null && !c.isCompleted) c.complete();
  }

  Future<void> _check() async {
    setState(() {
      _status = _Status.checking;
      _error = null;
    });
    try {
      final info = await PackageInfo.fromPlatform();
      _version = info.version;
      _build = localBuild(info.buildNumber);
      final releases = await _service.fetchReleases();
      if (!mounted) return;
      setState(() {
        _releases = releases;
        final latest = _latest;
        _status = latest != null && latest.build > _build ? _Status.available : _Status.upToDate;
      });
    } on UpdateException catch (e) {
      _fail(_Status.error, e.message);
    }
  }

  Future<void> _downloadAndInstall() async {
    final latest = _latest;
    if (latest == null) return;
    setState(() {
      _status = _Status.downloading;
      _received = 0;
      _total = 0;
      _error = null;
    });
    try {
      final abis = (await _channel.invokeListMethod<String>('abis')) ?? const <String>[];
      final apk = apkForAbis(abis);
      final asset = latest.assets[apk.file];
      final versionJson = latest.assets['version.json'];
      if (asset == null || versionJson == null) {
        throw const UpdateException('La versión publicada no tiene el APK para este teléfono.');
      }
      final expected = expectedSha256(await _service.fetchText(versionJson.url), apk.key);
      if (expected == null) throw const UpdateException('No se pudo comprobar la descarga (falta su huella).');

      final dir = Directory('${(await getTemporaryDirectory()).path}/updates');
      await _cleanOld(dir, keep: 'mis-balas-build${latest.build}.apk');
      final file = File('${dir.path}/mis-balas-build${latest.build}.apk');

      // Si ya se había descargado bien, no se baja otra vez.
      final already = await file.exists() && await UpdateService.sha256Of(file) == expected;
      if (!already) {
        _cancel = Completer<void>();
        await _service.download(
          asset.url,
          file,
          cancel: _cancel,
          onProgress: (r, t) {
            if (!mounted) return;
            setState(() {
              _received = r;
              _total = t > 0 ? t : asset.size;
            });
          },
        );
        if (await UpdateService.sha256Of(file) != expected) {
          await file.delete();
          throw const UpdateException('El archivo descargado no coincide con el publicado. Inténtalo de nuevo.');
        }
      }
      _apk = file;
      if (!mounted) return;
      setState(() => _status = _Status.ready);
      await _install();
    } on UpdateException catch (e) {
      _fail(_Status.available, e.message);
    } on PlatformException {
      _fail(_Status.available, 'No se pudo preparar la descarga.');
    } finally {
      _cancel = null;
    }
  }

  void _fail(_Status status, String message) {
    if (!mounted) return;
    setState(() {
      _status = status;
      _error = message;
    });
  }

  Future<void> _install() async {
    final apk = _apk;
    if (apk == null) return;
    final res = await _channel.invokeMethod<String>('install', {'path': apk.path});
    if (!mounted) return;
    final msg = switch (res) {
      'ok' => null,
      'permission' => 'Permite "Instalar apps desconocidas" para Mis Balas, vuelve y toca Instalar.',
      _ => 'No se pudo abrir el instalador.',
    };
    if (msg != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _cleanOld(Directory dir, {required String keep}) async {
    if (!await dir.exists()) return;
    await for (final f in dir.list()) {
      if (f is File && !f.path.endsWith('/$keep')) await f.delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const CurvedAppBar(title: 'Actualizaciones'),
      body: RefreshIndicator(
        onRefresh: _check,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          children: [
            _statusCard(),
            const SizedBox(height: 10),
            const Text(
              'Esta es la única parte de Mis Balas que usa internet. Todo lo demás funciona sin conexión.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: AppColors.tenue),
            ),
            if (_releases.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: SectionTitle('Novedades por versión'),
              ),
              for (final r in _releases) _ReleaseTile(release: r, installedBuild: _build),
            ],
          ],
        ),
      ),
    );
  }

  Widget _statusCard() {
    final latest = _latest;
    final (IconData icon, Color color, String title, String subtitle) = switch (_status) {
      _Status.checking => (Icons.sync_rounded, AppColors.pizarra, 'Buscando actualizaciones…', ''),
      _Status.upToDate => (Icons.verified_rounded, AppColors.accion, 'Tienes la última versión', ''),
      _Status.available || _Status.downloading || _Status.ready => (
          Icons.system_update_rounded,
          AppColors.naranja,
          'Nueva versión ${latest?.label ?? ''}',
          latest == null ? '' : 'Publicada el ${formatDate(latest.publishedAt)}',
        ),
      _Status.error => (Icons.wifi_off_rounded, AppColors.rojo, 'No se pudo comprobar', ''),
    };

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [BoxShadow(color: AppColors.carbon.withValues(alpha: 0.06), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
            child: _status == _Status.checking
                ? const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator(strokeWidth: 2.5))
                : Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 12),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          if (subtitle.isNotEmpty)
            Text(subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.tenue)),
          const SizedBox(height: 4),
          Text(
            _version.isEmpty ? '' : 'Instalada: v$_version (build $_build)',
            style: const TextStyle(fontSize: 12.5, color: AppColors.tenue),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.rojo, fontSize: 13)),
            ),
          const SizedBox(height: 14),
          ..._actions(),
        ],
      ),
    );
  }

  List<Widget> _actions() {
    switch (_status) {
      case _Status.checking:
        return const [];
      case _Status.upToDate:
      case _Status.error:
        return [
          OutlinedButton.icon(onPressed: _check, icon: const Icon(Icons.refresh_rounded), label: const Text('Buscar de nuevo')),
        ];
      case _Status.available:
        final size = _latest?.assets['mis-balas.apk']?.size ?? 0;
        return [
          FilledButton.icon(
            onPressed: _downloadAndInstall,
            icon: const Icon(Icons.download_rounded),
            label: Text(size > 0 ? 'Descargar e instalar (${_mb(size)})' : 'Descargar e instalar'),
          ),
        ];
      case _Status.downloading:
        final p = _total > 0 ? _received / _total : null;
        return [
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(value: p, minHeight: 8, backgroundColor: AppColors.gris),
          ),
          const SizedBox(height: 8),
          Text(
            _total > 0 ? '${_mb(_received)} de ${_mb(_total)}' : 'Descargando… ${_mb(_received)}',
            style: const TextStyle(fontSize: 12.5, color: AppColors.tenue),
          ),
          TextButton(onPressed: _cancelDownload, child: const Text('Cancelar')),
        ];
      case _Status.ready:
        return [
          FilledButton.icon(onPressed: _install, icon: const Icon(Icons.install_mobile_rounded), label: const Text('Instalar')),
        ];
    }
  }

  static String _mb(int bytes) => '${(bytes / 1048576).toStringAsFixed(1).replaceAll('.', ',')} MB';
}

class _ReleaseTile extends StatelessWidget {
  const _ReleaseTile({required this.release, required this.installedBuild});
  final ReleaseInfo release;
  final int installedBuild;

  @override
  Widget build(BuildContext context) {
    final isNew = release.build > installedBuild;
    final isInstalled = release.build == installedBuild;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: isNew ? AppColors.naranja.withValues(alpha: 0.5) : Colors.transparent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(release.label, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              const SizedBox(width: 8),
              if (isNew) const _Badge('Nueva', AppColors.naranja),
              if (isInstalled) const _Badge('Instalada', AppColors.accion),
              const Spacer(),
              Text(formatShortDate(release.publishedAt), style: const TextStyle(fontSize: 12, color: AppColors.tenue)),
            ],
          ),
          const SizedBox(height: 8),
          if (release.notes.isEmpty)
            const Text('Sin notas para esta versión.', style: TextStyle(color: AppColors.tenue, fontSize: 13))
          else
            ChangelogText(release.notes),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, this.color);
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
      );
}

/// Muestra el changelog (Markdown sencillo): "### título", "- punto" y párrafos.
class ChangelogText extends StatelessWidget {
  const ChangelogText(this.markdown, {super.key});
  final String markdown;

  static String _clean(String s) => s.replaceAll('**', '').replaceAll('`', '').trim();

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final raw in markdown.split('\n')) {
      final line = raw.trimRight();
      if (line.trim().isEmpty) continue;
      final heading = RegExp(r'^#{1,6}\s+(.*)$').firstMatch(line);
      final bullet = RegExp(r'^\s*[-*]\s+(.*)$').firstMatch(line);
      if (heading != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: Text(_clean(heading.group(1)!),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: AppColors.grafito)),
        ));
      } else if (bullet != null) {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 7, right: 8),
                child: CircleAvatar(radius: 2.5, backgroundColor: AppColors.accion),
              ),
              Expanded(child: Text(_clean(bullet.group(1)!), style: const TextStyle(fontSize: 13.5, height: 1.35))),
            ],
          ),
        ));
      } else {
        children.add(Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text(_clean(line), style: const TextStyle(fontSize: 13.5, height: 1.35)),
        ));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: children);
  }
}
