import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:mis_balas/data/database.dart';
import 'package:mis_balas/main.dart';
import 'package:mis_balas/state/app_state.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  setUp(mockHomeWidget);

  testWidgets('flujo: bienvenida → inicio → añadir ingreso → éxito', (tester) async {
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.6;
    addTearDown(tester.view.reset);

    late AppState state;
    await tester.runAsync(() async {
      Intl.defaultLocale = 'es';
      await initializeDateFormatting('es');
      SharedPreferences.setMockInitialValues({});
      final db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
      state = AppState(db, await SharedPreferences.getInstance());
      await state.load();
    });

    await tester.pumpWidget(ChangeNotifierProvider.value(value: state, child: const MisBalasApp()));
    expect(find.text('Mis Balas'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Julio');
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Empezar'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pumpAndSettle();
    expect(find.text('Julio'), findsOneWidget);
    expect(find.text('TOTAL AHORRADO'), findsOneWidget);
    expect(find.text('Crear mi primera cuenta'), findsOneWidget);

    // Botón + → hoja → Añadir ingreso
    await tester.tap(find.byTooltip('Añadir movimiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir ingreso'));
    await settle(tester);
    expect(find.text('AÑADIR INGRESO'), findsOneWidget);

    for (final k in ['8', '0', '0', '0', '0']) {
      await tester.tap(find.text(k).last);
    }
    await tester.pump();
    expect(find.text('80.000'), findsOneWidget);

    // Sin cuentas todavía: se crea una desde el propio formulario y queda elegida.
    final newAccount = find.text('Crear una cuenta');
    await tester.scrollUntilVisible(newAccount, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(newAccount);
    await settle(tester);
    expect(find.text('NUEVA CUENTA'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Efectivo');
    await tester.pump();
    final saveAccount = find.widgetWithText(FilledButton, 'Guardar cuenta');
    await tester.scrollUntilVisible(saveAccount, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(saveAccount);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(tester);
    expect(find.text('Efectivo · CUP'), findsOneWidget);

    // Sin categoría: al tocar Añadir se abre el selector y, al elegir, se guarda directo.
    final addButton = find.widgetWithText(FilledButton, 'Añadir ingreso');
    await tester.scrollUntilVisible(addButton, 200, scrollable: find.byType(Scrollable).first);
    await tester.tap(addButton);
    await settle(tester);
    await tester.tap(find.text('Freelance'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(tester);
    expect(find.text('¡Ingreso añadido!'), findsOneWidget);
    expect(state.movements.single.amountCents, 8000000);
    expect(state.movements.single.accountId, state.accounts.single.id);
    expect(state.balanceOf(state.accounts.single), 8000000);

    await tester.tap(find.text('Listo'));
    await settle(tester);
    final recent = find.text('Freelance');
    await tester.scrollUntilVisible(recent, 300, scrollable: find.byType(Scrollable).first);
    expect(recent, findsWidgets);
  });
}

/// El cursor del monto parpadea siempre, así que avanzamos tiempo fijo.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Simula los canales del plugin home_widget (en las pruebas no hay Android).
void mockHomeWidget() {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('home_widget'), (call) async => null);
  m.setMockStreamHandler(const EventChannel('home_widget/updates'), MockStreamHandler.inline(onListen: (_, _) {}));
}
