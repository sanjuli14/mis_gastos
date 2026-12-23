import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mis_balas/core/format.dart';
import 'package:mis_balas/data/database.dart';
import 'package:mis_balas/data/models.dart';
import 'package:mis_balas/state/app_state.dart';
import 'package:mis_balas/ui/pages/shopping_page.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late AppState state;
  late Account account;
  late ShoppingList list;
  final today = DateTime(2026, 1, 10);

  Future<void> init() async {
    await initializeDateFormatting(appLocale);
    SharedPreferences.setMockInitialValues({});
    final db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    state = AppState(db, await SharedPreferences.getInstance(), clock: () => today);
    await state.load();
    account = await state.saveAccount(
        Account(name: 'Ahorros', currency: Currency.usd, initialCents: 10000, color: 0, createdAt: today));
    list = await state
        .saveShoppingList(ShoppingList(name: 'Compras de enero', accountId: account.id!, createdAt: today));
    for (final n in ['Arroz', 'Aceite']) {
      await state.saveShoppingItem(ShoppingItem(listId: list.id!, name: n));
    }
  }

  ShoppingList current() => state.shoppingListById(list.id)!;
  ShoppingItem item(String n) => current().items.firstWhere((i) => i.name == n);
  int balance() => state.balanceOf(state.accountById(account.id)!);
  Future<void> buy(String n, int cents) => state.saveShoppingItem(item(n).withPrice(cents));

  group('datos', () {
    setUp(init);

    test('los precios suman un solo gasto y se descuentan de la cuenta', () async {
      expect(state.movements, isEmpty);
      await buy('Arroz', 1500);
      await buy('Aceite', 2000);
      expect(state.movements.single.amountCents, 3500);
      expect(state.movements.single.currency, Currency.usd);
      expect(state.categoryById(state.movements.single.categoryId)!.name, 'Mercado');
      expect(balance(), 6500);

      await buy('Arroz', 1000);
      expect(balance(), 7000);
      await state.saveShoppingItem(item('Arroz').withPrice(null));
      expect(item('Arroz').lastPriceCents, 1000);
      expect(balance(), 8000);
    });

    test('borrar un producto devuelve su precio, y deshacer lo repone', () async {
      await buy('Arroz', 1500);
      final rice = item('Arroz');
      await state.deleteShoppingItem(rice);
      expect(current().items.map((i) => i.name), ['Aceite']);
      expect(current().movementId, isNull);
      expect(state.movements, isEmpty);
      expect(balance(), 10000);
      await state.saveShoppingItem(rice);
      expect(balance(), 8500);
    });

    test('borrar el gasto desde el historial deja los productos pendientes', () async {
      await buy('Arroz', 1500);
      await state.deleteMovement(state.movements.single);
      expect(item('Arroz').bought, isFalse);
      expect(item('Arroz').lastPriceCents, 1500);
      expect(balance(), 10000);
    });

    test('repetir copia los productos pendientes con el precio anterior', () async {
      await buy('Arroz', 1500);
      final copy = await state.repeatShoppingList(current(), name: 'Compras de febrero', accountId: account.id!);
      expect(copy.items.map((i) => (i.name, i.priceCents, i.lastPriceCents)),
          [('Arroz', null, 1500), ('Aceite', null, null)]);
      expect(balance(), 8500);
    });

    test('cambiar la cuenta mueve el gasto', () async {
      await buy('Arroz', 1500);
      final other = await state.saveAccount(
          Account(name: 'Otra', currency: Currency.usd, initialCents: 5000, color: 0, createdAt: today));
      await state.saveShoppingList(ShoppingList(
          id: list.id, name: 'Mercado', accountId: other.id!, createdAt: today));
      expect(balance(), 10000);
      expect(state.balanceOf(other), 3500);
      expect(state.movements.single.label, 'Mercado');
    });

    test('borrar la lista conserva o quita el gasto', () async {
      await buy('Arroz', 1500);
      final copy = await state.repeatShoppingList(current(), name: 'x', accountId: account.id!);
      await state.saveShoppingItem(copy.items.first.withPrice(500));
      await state.deleteShoppingList(state.shoppingListById(copy.id)!, withExpense: true);
      expect(balance(), 8500);
      await state.deleteShoppingList(current(), withExpense: false);
      expect(state.shoppingLists, isEmpty);
      expect(balance(), 8500);
    });

    test('van en el respaldo y se borran con la cuenta', () async {
      await buy('Arroz', 1500);
      final json = await state.exportJson();
      await state.wipeAll();
      expect(state.shoppingLists, isEmpty);
      await state.importJson(json);
      expect(item('Arroz').priceCents, 1500);
      expect(current().movementId, state.movements.single.id);
      await state.deleteAccount(state.accountById(account.id)!);
      expect(state.shoppingLists, isEmpty);
    });
  });

  test('actualizar desde la versión 6 crea las tablas y conserva los datos', () async {
    final dir = await Directory.systemTemp.createTemp('porket_v6');
    final path = '${dir.path}/db.sqlite';
    var db = await AppDatabase.open(path: path, factory: databaseFactoryFfiNoIsolate);
    await db.insertAccount(Account(name: 'Vieja', currency: Currency.cup, color: 0, createdAt: today));
    await db.db.execute('DROP TABLE shopping_items');
    await db.db.execute('DROP TABLE shopping_lists');
    await db.db.execute('PRAGMA user_version = 6');
    await db.db.close();
    db = await AppDatabase.open(path: path, factory: databaseFactoryFfiNoIsolate);
    expect((await db.accounts()).single.name, 'Vieja');
    expect(await db.shoppingLists(), isEmpty);
    await db.db.close();
    await dir.delete(recursive: true);
  });

  testWidgets('en pantalla: añadir, poner precio y borrar un producto', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.runAsync(init);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: state,
      child: MaterialApp(home: ShoppingListPage(listId: list.id!)),
    ));
    Future<void> settle() async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField), 'Jabón');
    await tester.tap(find.byIcon(Icons.add_rounded));
    await settle();
    expect(find.text('Jabón'), findsOneWidget);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '15,50');
    await tester.tap(find.text('Guardar'));
    await settle();
    expect(find.text('Quedan 84,50 USD en Ahorros'), findsOneWidget);

    await tester.tap(find.byTooltip('Eliminar Arroz'));
    await settle();
    expect(find.text('Arroz'), findsNothing);
    expect(find.text('Quedan 100,00 USD en Ahorros'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
