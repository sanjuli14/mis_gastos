import 'package:flutter_test/flutter_test.dart';
import 'package:mis_balas/core/format.dart';

void main() {
  test('montos escritos o pegados se normalizan', () {
    expect(normalizeAmountInput('1234'), '1234');
    expect(normalizeAmountInput('12,5'), '12,5');
    expect(normalizeAmountInput('12.5'), '12,5'); // punto decimal
    expect(normalizeAmountInput('12.'), '12,'); // escribiendo
    expect(normalizeAmountInput('1.234,50'), '1234,50'); // formato es
    expect(normalizeAmountInput('1,234.50'), '1234,50'); // formato en
    expect(normalizeAmountInput('1.234'), '1234'); // miles
    expect(normalizeAmountInput('1.234.567'), '1234567');
    expect(normalizeAmountInput('1,234,567'), '1234567');
    expect(normalizeAmountInput(' 50 '), '50');
    expect(normalizeAmountInput(''), '');
    expect(normalizeAmountInput('12,345'), isNull); // 3 decimales
    expect(normalizeAmountInput('abc'), isNull);
    expect(normalizeAmountInput('-5'), isNull);
    expect(parseAmountInput(normalizeAmountInput('1.234,50')!), 123450);
  });
}
