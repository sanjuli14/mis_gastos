import 'package:intl/intl.dart';

const appLocale = 'es';

/// Formatea céntimos como "1.234,56" con separadores locales.
String formatAmount(int cents, {bool decimals = true}) {
  final f = NumberFormat.decimalPatternDigits(
    locale: appLocale,
    decimalDigits: decimals ? 2 : 0,
  );
  return f.format(cents / 100);
}

/// Parte entera y decimal por separado (para el estilo "95.000,96").
({String entero, String decimal}) splitAmount(int cents) {
  final abs = cents.abs();
  final entero = NumberFormat.decimalPatternDigits(locale: appLocale, decimalDigits: 0)
      .format(abs ~/ 100);
  final decimal = (abs % 100).toString().padLeft(2, '0');
  return (entero: '${cents < 0 ? '-' : ''}$entero', decimal: decimal);
}

/// Formato compacto para ejes de gráficos: 1,2 k, 3,4 M.
String formatCompact(double value) {
  final a = value.abs();
  String f(double v, String suf) {
    final t = v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1).replaceAll('.', ',');
    return '${value < 0 ? '-' : ''}$t$suf';
  }
  if (a >= 1e6) return f(a / 1e6, 'M');
  if (a >= 1e3) return f(a / 1e3, 'k');
  return f(a, '');
}

String formatDate(DateTime d) => DateFormat("d 'de' MMMM y", appLocale).format(d);
String formatShortDate(DateTime d) => DateFormat('d MMM y', appLocale).format(d);
String formatLongToday(DateTime d) {
  final s = DateFormat("EEEE, d 'de' MMMM", appLocale).format(d);
  return s[0].toUpperCase() + s.substring(1);
}

String monthShort(int month) =>
    DateFormat('MMM', appLocale).format(DateTime(2000, month)).replaceAll('.', '').substring(0, 3).toUpperCase();

String monthLong(int year, int month) {
  final s = DateFormat('MMMM y', appLocale).format(DateTime(year, month));
  return s[0].toUpperCase() + s.substring(1);
}

/// Convierte texto escrito con el teclado ("1234,5") a céntimos.
int parseAmountInput(String input) {
  if (input.isEmpty) return 0;
  final parts = input.split(',');
  final entero = int.tryParse(parts[0].isEmpty ? '0' : parts[0]) ?? 0;
  var dec = parts.length > 1 ? parts[1] : '';
  dec = dec.padRight(2, '0').substring(0, 2);
  return entero * 100 + (int.tryParse(dec) ?? 0);
}

/// Inversa de [parseAmountInput], para editar un monto existente.
String amountToInput(int cents) {
  final entero = cents ~/ 100;
  final dec = cents % 100;
  if (dec == 0) return '$entero';
  final d = dec.toString().padLeft(2, '0');
  return '$entero,${d.endsWith('0') ? d.substring(0, 1) : d}';
}
