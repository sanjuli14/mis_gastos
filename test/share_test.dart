import 'package:flutter_test/flutter_test.dart';
import 'package:mis_balas/core/app_info.dart';

void main() {
  test('el texto para compartir presenta la app y sus funciones', () {
    final t = AppInfo.shareText;
    expect(t, startsWith('Mis Balas — '));
    for (final (title, _) in AppInfo.features) {
      expect(t, contains('• $title'));
    }
    if (AppInfo.hasRepoUrl) {
      expect(t, contains('https://github.com/sanjuli14/mis_gastos/releases/latest'));
    } else {
      expect(t, isNot(contains('Descárgala')));
    }
  });
}
