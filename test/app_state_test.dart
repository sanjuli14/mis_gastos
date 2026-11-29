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
}
