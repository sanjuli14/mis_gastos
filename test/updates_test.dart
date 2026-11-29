import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mis_balas/data/updates.dart';
import 'package:mis_balas/ui/pages/updates_page.dart';

/// Respuesta de la API de GitHub recortada a lo que usa la app.
String _releasesJson() => jsonEncode([
      {
        'tag_name': 'v1.0.0-build1',
        'draft': false,
        'prerelease': false,
        'published_at': '2026-11-29T10:00:00Z',
        'body': '### Primera versión\n- Todo\n\n<!-- detalles -->\n\n---\nFirma: `AA:BB`',
        'assets': [
          {'name': 'mis-balas.apk', 'browser_download_url': 'https://x/1/a.apk', 'size': 100},
        ],
      },
      {
        'tag_name': 'v1.1.0-build3',
        'draft': false,
        'prerelease': false,
        'published_at': '2026-12-10T10:00:00Z',
        'body': '- Nueva sección',
        'assets': [
          {'name': 'mis-balas.apk', 'browser_download_url': 'https://x/3/a.apk', 'size': 2048},
          {'name': 'version.json', 'browser_download_url': 'https://x/3/v.json', 'size': 10},
        ],
      },
      {'tag_name': 'v9.0.0-build9', 'draft': true, 'prerelease': false, 'body': '', 'assets': []},
      {'tag_name': 'v2.0.0-build8', 'draft': false, 'prerelease': true, 'body': '', 'assets': []},
      {'tag_name': 'otra-cosa', 'draft': false, 'prerelease': false, 'body': '', 'assets': []},
    ]);

void main() {
  test('tags de release', () {
    expect(parseTag('v1.2.0-build7'), (version: '1.2.0', build: 7));
    expect(parseTag('v1.2-build7'), isNull);
    expect(parseTag('1.2.0'), isNull);
  });

  test('las notas excluyen los detalles técnicos', () {
    expect(releaseNotes('- A\n<!-- detalles -->\nFirma'), '- A');
    expect(releaseNotes('- Solo notas'), '- Solo notas');
  });

  test('lista de releases: sin borradores ni prereleases, la más nueva primero', () {
    final r = parseReleases(_releasesJson());
    expect(r.map((x) => x.tag), ['v1.1.0-build3', 'v1.0.0-build1']);
    expect(r.first.assets['mis-balas.apk']!.size, 2048);
    expect(r.last.notes, '### Primera versión\n- Todo');
  });

  test('APK según la arquitectura del teléfono', () {
    expect(apkForAbis(['arm64-v8a', 'armeabi-v7a']).file, 'mis-balas.apk');
    expect(apkForAbis(['armeabi-v7a', 'armeabi']).file, 'mis-balas-32bits.apk');
    expect(apkForAbis([]).key, 'arm32');
  });

  test('huella esperada desde version.json', () {
    const json = '{"apps":{"arm64":{"file":"mis-balas.apk","sha256":"ABC"},"arm32":{"sha256":"def"}}}';
    expect(expectedSha256(json, 'arm64'), 'abc');
    expect(expectedSha256(json, 'arm32'), 'def');
    expect(expectedSha256('{}', 'arm64'), isNull);
  });

  test('build local sin el prefijo de arquitectura de --split-per-abi', () {
    expect(localBuild('2001'), 1); // arm64, build 1
    expect(localBuild('1003'), 3); // armeabi-v7a, build 3
    expect(localBuild('5'), 5);
    expect(localBuild(''), 0);
  });

  group('con un servidor local', () {
    late HttpServer server;
    late Directory tmp;
    final apk = List<int>.generate(300000, (i) => i % 251);

    setUp(() async {
      // flutter_test cambia HttpClient por uno falso que siempre responde 400;
      // aquí se usa el real contra un servidor en localhost (sin internet).
      HttpOverrides.global = null;
      tmp = await Directory.systemTemp.createTemp('mis_balas_upd');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((req) async {
        if (req.uri.path == '/apk') {
          req.response.contentLength = apk.length;
          req.response.add(apk);
        } else if (req.uri.path == '/texto') {
          req.response.write('hola');
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
      await tmp.delete(recursive: true);
    });

    String url(String path) => 'http://${server.address.address}:${server.port}$path';

    test('descarga con progreso y huella correcta', () async {
      final dest = File('${tmp.path}/updates/app.apk');
      var last = (0, 0);
      await UpdateService().download(url('/apk'), dest, onProgress: (r, t) => last = (r, t));
      expect(last, (apk.length, apk.length));
      expect(await dest.length(), apk.length);
      expect(await UpdateService.sha256Of(dest), sha256.convert(apk).toString());
      expect(File('${dest.path}.part').existsSync(), isFalse);
    });

    test('descarga cancelada no deja archivos', () async {
      final dest = File('${tmp.path}/app.apk');
      final cancel = Completer<void>()..complete();
      await expectLater(
        UpdateService().download(url('/apk'), dest, onProgress: (_, _) {}, cancel: cancel),
        throwsA(isA<UpdateException>()),
      );
      expect(dest.existsSync(), isFalse);
      expect(File('${dest.path}.part').existsSync(), isFalse);
    });

    test('errores HTTP se informan', () async {
      expect(await UpdateService().fetchText(url('/texto')), 'hola');
      await expectLater(UpdateService().fetchText(url('/nada')), throwsA(isA<UpdateException>()));
    });
  });

  testWidgets('el changelog muestra títulos y puntos', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: ChangelogText('### Novedades\n- **Monedas** nuevas\n\nTexto suelto')),
    ));
    expect(find.text('Novedades'), findsOneWidget);
    expect(find.text('Monedas nuevas'), findsOneWidget);
    expect(find.text('Texto suelto'), findsOneWidget);
  });
}
