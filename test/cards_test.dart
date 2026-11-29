import 'package:flutter_test/flutter_test.dart';
import 'package:mis_balas/ui/pages/cards_page.dart';

void main() {
  test('detecta si el QR es PNG por su cabecera', () {
    expect(isPng([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A]), isTrue);
    expect(isPng([0xFF, 0xD8, 0xFF, 0xE0, 0x00]), isFalse); // JPEG
    expect(isPng([0x89]), isFalse);
  });
}
