import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:mis_balas/data/database.dart';
import 'package:mis_balas/data/models.dart';
import 'package:mis_balas/state/app_state.dart';
import 'package:mis_balas/ui/widgets/account_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late DateTime today;
  late AppState state;

  setUp(() async {
    today = DateTime(2026, 1, 10);
    SharedPreferences.setMockInitialValues({});
    final db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    state = AppState(db, await SharedPreferences.getInstance(), clock: () => today);
    await state.load();
  });

  Future<Account> account(String name, Currency c, int initial) => state.saveAccount(
      Account(name: name, currency: c, initialCents: initial, color: 0xFF463AF9, createdAt: today));

  Future<Movement> move(Account a, TxType t, int cents, DateTime date, {Repeat r = Repeat.never}) =>
      state.addMovement(Movement(
          type: t, amountCents: cents, currency: a.currency, accountId: a.id,
          categoryId: state.categoriesOf(t).first.id, label: '', date: date, createdAt: today, repeat: r));

  test('el ejemplo: 50 USD guardados, entran 30 y salen 20 de Claude cada mes', () async {
    final usd = await account('Efectivo USD', Currency.usd, 5000);
    await move(usd, TxType.ingreso, 3000, DateTime(2026, 1, 1), r: Repeat.monthly);
    await move(usd, TxType.gasto, 2000, DateTime(2026, 1, 5), r: Repeat.monthly); // Claude

    expect(state.balanceOf(usd), 6000); // enero: 50 + 30 − 20 = 60

    today = DateTime(2026, 3, 10); // pasan febrero y marzo
    await state.load();
    expect(state.balanceOf(state.accountById(usd.id)!), 8000); // +10 cada mes
    state.setViewCurrency(Currency.usd);
    expect(state.monthTotals(2026, 3).balance, 1000); // "Ahorraste 10" este mes
    // Las ocurrencias generadas siguen en la misma cuenta.
    expect(state.movements.every((m) => m.accountId == usd.id), isTrue);
  });

  test('lo programado para más adelante aún no cuenta en el saldo', () async {
    final a = await account('PayPal', Currency.usd, 0);
    await move(a, TxType.ingreso, 1000, DateTime(2026, 1, 10));
    await move(a, TxType.gasto, 400, DateTime(2026, 1, 20)); // futuro
    expect(state.balanceOf(a), 1000);
    today = DateTime(2026, 1, 20);
    expect(state.balanceOf(a), 600);
  });

  test('transferencias: misma moneda y con cambio de moneda; total ahorrado por moneda', () async {
    final cash = await account('Efectivo USD', Currency.usd, 5000);
    final pp = await account('PayPal', Currency.usd, 2000);
    final cup = await account('Efectivo CUP', Currency.cup, 0);

    await state.addTransfer(Transfer(fromAccountId: cash.id!, toAccountId: pp.id!, amountFrom: 1500, amountTo: 1500,
        date: DateTime(2026, 1, 9), createdAt: today));
    await state.addTransfer(Transfer(fromAccountId: pp.id!, toAccountId: cup.id!, amountFrom: 1000, amountTo: 370000,
        date: DateTime(2026, 1, 9), createdAt: today));

    expect(state.balanceOf(cash), 3500);
    expect(state.balanceOf(pp), 2500);
    expect(state.balanceOf(cup), 370000);
    expect(state.totalSaved(Currency.usd), 6000);
    expect(state.totalSaved(Currency.cup), 370000);
    // No son ingresos ni gastos.
    expect(state.movements, isEmpty);

    await state.deleteTransfer(state.transfers.first);
    expect(state.transfers.length, 1);
  });

  test('borrar una cuenta borra sus movimientos y transferencias', () async {
    final a = await account('A', Currency.cup, 0);
    final b = await account('B', Currency.cup, 0);
    await move(a, TxType.ingreso, 100, DateTime(2026, 1, 1));
    await move(b, TxType.ingreso, 200, DateTime(2026, 1, 1));
    await state.addTransfer(Transfer(fromAccountId: a.id!, toAccountId: b.id!, amountFrom: 50, amountTo: 50,
        date: DateTime(2026, 1, 2), createdAt: today));

    await state.deleteAccount(a);
    expect(state.accounts.map((x) => x.name), ['B']);
    expect(state.movements.single.accountId, b.id);
    expect(state.transfers, isEmpty);
    expect(state.balanceOf(state.accountById(b.id)!), 200);
  });

  test('cambiar la moneda de una cuenta cambia la de sus movimientos', () async {
    final a = await account('Ahorro', Currency.cup, 0);
    await move(a, TxType.ingreso, 100, DateTime(2026, 1, 1));
    await state.saveAccount(state.accountById(a.id)!.copyWith(currency: Currency.usd));
    expect(state.movements.single.currency, Currency.usd);
  });

  test('respaldo con cuentas y transferencias; respaldos viejos crean una cuenta por moneda', () async {
    final a = await account('Efectivo USD', Currency.usd, 5000);
    final b = await account('PayPal', Currency.usd, 0);
    await move(a, TxType.gasto, 2000, DateTime(2026, 1, 5));
    await state.addTransfer(Transfer(fromAccountId: a.id!, toAccountId: b.id!, amountFrom: 1000, amountTo: 1000,
        date: DateTime(2026, 1, 6), createdAt: today));

    final json = await state.exportJson();
    await state.wipeAll();
    expect(state.accounts, isEmpty);
    await state.importJson(json);
    expect(state.accounts.map((x) => x.name), ['Efectivo USD', 'PayPal']);
    expect(state.balanceOf(state.accounts.first), 2000);
    expect(state.balanceOf(state.accounts.last), 1000);

    // Respaldo anterior a las cuentas: sin "accounts" ni "account_id".
    final old = jsonDecode(json) as Map<String, dynamic>;
    old
      ..remove('accounts')
      ..remove('transfers')
      ..['version'] = 4;
    for (final m in (old['movements'] as List).cast<Map<String, dynamic>>()) {
      m.remove('account_id');
    }
    await state.importJson(jsonEncode(old));
    expect(state.accounts.single.name, 'Mi dinero USD');
    expect(state.movements.single.accountId, state.accounts.single.id);
  });

  test('cuenta sugerida: la última usada', () async {
    final a = await account('A', Currency.cup, 0);
    final b = await account('B', Currency.usd, 0);
    expect(state.suggestedAccount?.id, a.id); // primera de la moneda que se ve (CUP)
    await state.rememberAccount(b.id!);
    expect(state.suggestedAccount?.id, b.id);
  });

  test('una cuenta sin movimientos ya marca su moneda como usada', () async {
    expect(state.usedCurrencies, isEmpty);
    await account('PayPal', Currency.usd, 2000);
    expect(state.usedCurrencies, {Currency.usd});
  });

  test('el saldo guardado se recalcula al cambiar los datos o el día', () async {
    final a = await account('A', Currency.cup, 100);
    expect(state.balanceOf(a), 100);
    await move(a, TxType.ingreso, 50, DateTime(2026, 1, 1));
    expect(state.balanceOf(a), 150); // cambiaron los datos
    await move(a, TxType.gasto, 20, DateTime(2026, 1, 12)); // futuro
    expect(state.balanceOf(a), 150);
    today = DateTime(2026, 1, 12); // cambió el día
    expect(state.balanceOf(a), 130);
  });

  test('la etiqueta de la cuenta no repite la moneda', () async {
    expect(accountLabel(await account('Efectivo USD', Currency.usd, 0)), 'Efectivo USD');
    expect(accountLabel(await account('PayPal', Currency.usd, 0)), 'PayPal · USD');
    expect(accountLabel(await account('Ahorro transf', Currency.transf, 0)), 'Ahorro transf');
  });
}
