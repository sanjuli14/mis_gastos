import 'package:flutter_test/flutter_test.dart';
import 'package:mis_balas/data/ussd_codes.dart';

void main() {
  test('los códigos USSD están bien formados y sin repetir', () {
    final all = ussdGroups.expand((g) => g.codes).toList();
    expect(all.length, 34);
    for (final c in all) {
      expect(c.code, matches(RegExp(r'^\*444\*[0-9*{}a-z]+#$')), reason: c.name);
    }
    expect(all.map((c) => c.code).toSet().length, all.length);
  });

  test('registro arma el código con la tarjeta y se codifica para el marcador', () {
    final reg = ussdGroups.expand((g) => g.codes).firstWhere((c) => c.name == 'Registrarse');
    final code = reg.build('9200123412341234');
    expect(code, '*444*49*03*9200123412341234#');
    expect(reg.display, '*444*49*03*<tarjeta>#');
    expect(Uri.parse('tel:${Uri.encodeComponent(code)}').toString(), 'tel:*444*49*03*9200123412341234%23');
  });
}
