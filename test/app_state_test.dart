import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mis_balas/core/format.dart';
import 'package:mis_balas/data/database.dart';
import 'package:mis_balas/data/models.dart';
import 'package:mis_balas/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  late DateTime today;
  late AppState state;

  Future<AppState> make() async {
    SharedPreferences.setMockInitialValues({});
    final db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    final s = AppState(db, await SharedPreferences.getInstance(), clock: () => today);
    await s.load();
    return s;
  }

  setUpAll(() => initializeDateFormatting('es'));

  setUp(() async {
    today = DateTime(2026, 5, 20);
    state = await make();
  });

  test('crea categorías por defecto', () {
    expect(state.categoriesOf(TxType.ingreso), isNotEmpty);
    expect(state.categoriesOf(TxType.gasto), isNotEmpty);
  });

  test('parse y formato de montos', () {
    expect(parseAmountInput('80000'), 8000000);
    expect(parseAmountInput('12,5'), 1250);
    expect(parseAmountInput('0,07'), 7);
    expect(amountToInput(1250), '12,5');
    expect(amountToInput(8000000), '80000');
    expect(splitAmount(9500096).entero, '95.000');
    expect(splitAmount(9500096).decimal, '96');
  });

  test('totales y desglose por mes', () async {
    final sueldo = state.categoriesOf(TxType.ingreso).first;
    final comida = state.categoriesOf(TxType.gasto).first;
    await state.addMovement(Movement(
        type: TxType.ingreso, amountCents: 100000, categoryId: sueldo.id, label: 'Quincena',
        date: DateTime(2026, 5, 1), createdAt: today));
    await state.addMovement(Movement(
        type: TxType.gasto, amountCents: 30000, categoryId: comida.id, label: '',
        date: DateTime(2026, 5, 3), createdAt: today));
    await state.addMovement(Movement(
        type: TxType.gasto, amountCents: 5000, categoryId: comida.id, label: '',
        date: DateTime(2026, 4, 3), createdAt: today));

    final may = state.monthTotals(2026, 5);
    expect(may.ingresos, 100000);
    expect(may.gastos, 30000);
    expect(may.balance, 70000);
    expect(state.total(TxType.gasto, year: 2026), 35000);
    expect(state.byCategory(TxType.gasto, year: 2026).single.cents, 35000);
    expect(state.lastMonths(6).last.month, 5);
  });

  test('genera ocurrencias mensuales hasta hoy y respeta el fin', () async {
    final cat = state.categoriesOf(TxType.gasto).first;
    final t = await state.addMovement(Movement(
      type: TxType.gasto, amountCents: 1000, categoryId: cat.id, label: 'Netflix',
      date: DateTime(2026, 1, 31), createdAt: today, repeat: Repeat.monthly,
    ));
    // ene 31, feb 28, mar 31, abr 30 (may 31 aún no llega)
    var series = state.movements.where((m) => m.id == t.id || m.parentId == t.id).toList();
    expect(series.length, 4);
    expect(series.map((m) => m.date.day).toSet(), {31, 28, 30});

    // Al avanzar el reloj se crea la de mayo, sin duplicar.
    today = DateTime(2026, 6, 1);
    await state.load();
    series = state.movements.where((m) => m.id == t.id || m.parentId == t.id).toList();
    expect(series.length, 5);

    // Detener la serie: no se generan más.
    await state.stopSeries(series.first);
    today = DateTime(2026, 9, 1);
    await state.load();
    expect(state.movements.where((m) => m.id == t.id || m.parentId == t.id).length, 5);

    await state.deleteMovement(series.first, wholeSeries: true);
    expect(state.movements, isEmpty);
  });

  test('respaldo exporta e importa', () async {
    final cat = state.categoriesOf(TxType.ingreso).first;
    await state.addMovement(Movement(
        type: TxType.ingreso, amountCents: 4200, categoryId: cat.id, label: 'x',
        date: DateTime(2026, 5, 1), createdAt: today));
    final json = await state.exportJson();
    await state.wipeAll();
    expect(state.movements, isEmpty);
    await state.importJson(json);
    expect(state.movements.single.amountCents, 4200);
    expect(state.categoryById(state.movements.single.categoryId)?.name, cat.name);
  });

  test('los totales no mezclan monedas y se elige cuál ver', () async {
    final cat = state.categoriesOf(TxType.ingreso).first;
    await state.addMovement(Movement(
        type: TxType.ingreso, amountCents: 100000, currency: Currency.cup, categoryId: cat.id, label: '',
        date: DateTime(2026, 5, 2), createdAt: today));
    await state.addMovement(Movement(
        type: TxType.ingreso, amountCents: 5000, currency: Currency.usd, categoryId: cat.id, label: '',
        date: DateTime(2026, 5, 3), createdAt: today));

    expect(state.viewCurrency, Currency.cup);
    expect(state.total(TxType.ingreso, year: 2026), 100000);
    state.setViewCurrency(Currency.usd);
    expect(state.total(TxType.ingreso, year: 2026), 5000);
    expect(state.usedCurrencies, {Currency.cup, Currency.usd});
    // La moneda viaja en el respaldo.
    final json = await state.exportJson();
    await state.importJson(json);
    expect(state.movements.map((m) => m.currency).toSet(), {Currency.cup, Currency.usd});
  });

  test('el símbolo de moneda de versiones viejas pasa a CUP', () async {
    SharedPreferences.setMockInitialValues({'currency': r'$'});
    final db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    final s = AppState(db, await SharedPreferences.getInstance(), clock: () => today);
    expect(s.currency, Currency.cup);
    await s.saveProfile(currency: Currency.eur);
    expect(s.currency, Currency.eur);
    expect(s.viewCurrency, Currency.eur);
  });

  test('tarjetas: guardar, editar, respaldo con QR y borrar', () async {
    final qr = Uint8List.fromList(List.generate(64, (i) => i));
    var c = await state.saveCard(BankCard(
      alias: 'Sueldo', bank: 'BANMET', number: '9200123412341234', phone: '55555555',
      color: 0xFF463AF9, qr: qr, createdAt: today,
    ));
    expect(c.formattedNumber, '9200 1234 1234 1234');
    expect(c.maskedNumber, '•••• 1234');
    c = await state.saveCard(c.copyWith(alias: 'Sueldo CUP'));
    expect(state.cards.single.alias, 'Sueldo CUP');

    final json = await state.exportJson();
    await state.wipeAll();
    expect(state.cards, isEmpty);
    await state.importJson(json);
    expect(state.cards.single.qr, qr);

    await state.deleteCard(state.cards.single);
    expect(state.cards, isEmpty);
  });

  test('gastos fijos: total al mes, registrado este mes y próximo', () async {
    // Hoy es 20 de mayo de 2026.
    final cat = state.categoriesOf(TxType.gasto).first;
    final alquiler = await state.addMovement(Movement(
        type: TxType.gasto, amountCents: 300000, categoryId: cat.id, label: 'Alquiler',
        date: DateTime(2026, 1, 5), createdAt: today, repeat: Repeat.monthly));
    final internet = await state.addMovement(Movement(
        type: TxType.gasto, amountCents: 60000, categoryId: cat.id, label: 'Internet',
        date: DateTime(2026, 1, 28), createdAt: today, repeat: Repeat.monthly));
    await state.addMovement(Movement(
        type: TxType.gasto, amountCents: 120000, categoryId: cat.id, label: 'Seguro',
        date: DateTime(2026, 3, 1), createdAt: today, repeat: Repeat.yearly));
    // Uno en USD no entra en el total de CUP.
    await state.addMovement(Movement(
        type: TxType.gasto, amountCents: 1000, currency: Currency.usd, categoryId: cat.id, label: 'App',
        date: DateTime(2026, 1, 1), createdAt: today, repeat: Repeat.monthly));

    final fixed = state.fixedExpenses;
    expect(fixed.map((m) => m.label), ['Seguro', 'Alquiler', 'Internet']); // por día del mes
    expect(state.fixedMonthlyTotal, 300000 + 60000 + 10000); // anual / 12

    final a = fixed.firstWhere((m) => m.id == alquiler.id);
    final i = fixed.firstWhere((m) => m.id == internet.id);
    expect(state.registeredThisMonth(a), isTrue); // el 5 de mayo ya pasó
    expect(state.registeredThisMonth(i), isFalse); // el 28 aún no
    expect(state.nextDate(i), DateTime(2026, 5, 28));
    expect(state.nextDate(a), DateTime(2026, 6, 5));

    // Al detener la serie deja de ser un gasto fijo.
    await state.stopSeries(i);
    expect(state.fixedExpenses.map((m) => m.label), isNot(contains('Internet')));
  });

  test('un gasto fijo con fecha futura en el mes aún no está registrado', () async {
    // Hoy es 20 de mayo; se crea un gasto fijo que empieza el 28 de mayo.
    final cat = state.categoriesOf(TxType.gasto).first;
    final t = await state.addMovement(Movement(
        type: TxType.gasto, amountCents: 1000, categoryId: cat.id, label: 'Gimnasio',
        date: DateTime(2026, 5, 28), createdAt: today, repeat: Repeat.monthly));
    final fixed = state.fixedExpenses.single;
    expect(fixed.id, t.id);
    expect(state.registeredThisMonth(fixed), isFalse);
    expect(state.nextDate(fixed), DateTime(2026, 5, 28));
  });

  test('las monedas usadas se actualizan al añadir y borrar', () async {
    expect(state.usedCurrencies, isEmpty);
    final cat = state.categoriesOf(TxType.gasto).first;
    final m = await state.addMovement(Movement(
        type: TxType.gasto, amountCents: 100, currency: Currency.transf, categoryId: cat.id, label: '',
        date: DateTime(2026, 5, 1), createdAt: today));
    expect(state.usedCurrencies, {Currency.transf});
    await state.deleteMovement(m);
    expect(state.usedCurrencies, isEmpty);
  });
}
