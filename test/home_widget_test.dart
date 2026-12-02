import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:mis_balas/data/database.dart';
import 'package:mis_balas/data/models.dart';
import 'package:mis_balas/state/app_state.dart';
import 'package:mis_balas/state/home_widget_sync.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late DateTime today;
  late AppState state;

  setUpAll(() async {
    Intl.defaultLocale = 'es';
    await initializeDateFormatting('es');
  });

  setUp(() async {
    today = DateTime(2026, 5, 20);
    SharedPreferences.setMockInitialValues({'currency': 'cup'});
    final db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    state = AppState(db, await SharedPreferences.getInstance(), clock: () => today);
    await state.load();
  });

  Future<void> add(TxType t, int cents, {Currency c = Currency.cup, DateTime? date, Repeat r = Repeat.never}) async {
    final cat = state.categoriesOf(t).first;
    await state.addMovement(Movement(
        type: t, amountCents: cents, currency: c, categoryId: cat.id, label: '',
        date: date ?? DateTime(2026, 5, 2), createdAt: today, repeat: r));
  }

  test('resumen del mes en la moneda principal, aunque se vea otra', () async {
    await add(TxType.ingreso, 10000000);
    await add(TxType.gasto, 2500050);
    await add(TxType.gasto, 9900, c: Currency.usd);
    await add(TxType.gasto, 7700, date: DateTime(2026, 4, 30)); // otro mes
    state.setViewCurrency(Currency.usd);

    final w = WidgetSummary.from(state);
    expect(w.monthKey, '2026-05');
    expect(w.monthLabel, 'Mayo');
    expect(w.currency, 'CUP');
    expect(w.ingresos, '100.000,00');
    expect(w.gastos, '25.000,50');
    expect(w.balance, '+74.999,50');
    expect(w.balanceNegative, isFalse);
    expect(w.spentPercent, 25);
    expect(w.hidden, isFalse);
    expect(w.fixedText, '');
  });

  test('sin ingresos el porcentaje gastado es -1; modo privado oculta montos', () async {
    await add(TxType.gasto, 1000);
    expect(WidgetSummary.from(state).spentPercent, -1);
    await state.toggleHideAmounts();
    final w = WidgetSummary.from(state);
    expect(w.hidden, isTrue);
    expect(w.balance, '****');
    expect(w.toMap()['w_hidden'], isTrue);
  });

  test('balance negativo y gastos fijos pendientes', () async {
    await add(TxType.gasto, 500, date: DateTime(2026, 1, 5), r: Repeat.monthly); // ya registrado en mayo
    await add(TxType.gasto, 500, date: DateTime(2026, 1, 25), r: Repeat.monthly); // el 25 aún no
    await add(TxType.gasto, 500, date: DateTime(2026, 1, 28), r: Repeat.monthly); // el 28 aún no
    final w = WidgetSummary.from(state);
    expect(w.balanceNegative, isTrue);
    expect(w.balance, startsWith('-'));
    expect(w.fixedText, '2 gastos fijos pendientes');
    expect(w.toMap()['w_balance_neg'], isTrue);
  });

  test('el widget recibe todas las monedas con datos, la principal primero', () async {
    await add(TxType.ingreso, 10000);
    await add(TxType.gasto, 2500, c: Currency.usd);
    final list = jsonDecode(WidgetSummary.widgetData(state)['w_currencies'] as String) as List;
    expect(list.map((e) => e['code']), ['cup', 'usd']);
    expect(list[1]['label'], 'USD');
    expect(list[1]['gastos'], '25,00');
    expect(list[1]['pct'], -1);
    expect(list[0]['pct'], 0);
  });

  test('botones del widget', () {
    expect(widgetAddType(Uri.parse('misbalas://nuevo?tipo=ingreso')), TxType.ingreso);
    expect(widgetAddType(Uri.parse('misbalas://nuevo?tipo=gasto')), TxType.gasto);
    expect(widgetAddType(Uri.parse('misbalas://abrir')), isNull);
    expect(widgetAddType(Uri.parse('https://nuevo?tipo=gasto')), isNull);
    expect(widgetAddType(null), isNull);
    expect(widgetCurrency(Uri.parse('misbalas://nuevo?tipo=gasto&moneda=usd')), Currency.usd);
    expect(widgetCurrency(Uri.parse('misbalas://nuevo?tipo=gasto&moneda=xyz')), isNull);
    expect(widgetCurrency(Uri.parse('misbalas://nuevo?tipo=gasto')), isNull);
  });

  test('al volver otro día se registran los gastos fijos que tocaban', () async {
    await add(TxType.gasto, 500, date: DateTime(2026, 1, 25), r: Repeat.monthly);
    expect(state.registeredThisMonth(state.fixedExpenses.single), isFalse);
    await state.refreshIfNewDay(); // mismo día: no hace nada
    today = DateTime(2026, 5, 26);
    await state.refreshIfNewDay();
    expect(state.registeredThisMonth(state.fixedExpenses.single), isTrue);
  });
}
