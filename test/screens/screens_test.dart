// Capturas de revisión: flutter test test/screens --run-skipped --update-goldens
@Tags(['screens'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:mis_balas/data/database.dart';
import 'package:mis_balas/data/models.dart';
import 'package:mis_balas/main.dart';
import 'package:mis_balas/core/theme.dart';
import 'package:mis_balas/ui/pages/accounts_page.dart';
import 'package:mis_balas/ui/pages/appearance_page.dart';
import 'package:mis_balas/ui/pages/loans_page.dart';
import 'package:mis_balas/ui/pages/bank_page.dart';
import 'package:mis_balas/ui/pages/transfer_page.dart';
import 'package:mis_balas/ui/pages/cards_page.dart';
import 'package:mis_balas/ui/pages/settings_page.dart';
import 'package:mis_balas/ui/pages/share_page.dart';
import 'package:mis_balas/ui/pages/updates_page.dart';
import 'package:mis_balas/data/updates.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:mis_balas/state/app_state.dart';
import 'package:mis_balas/ui/widgets/common.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _loadFonts() async {
  const dir = '/opt/flutter/bin/cache/artifacts/material_fonts';
  final outfit = FontLoader('Outfit');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    outfit.addFont(Future.value(ByteData.sublistView(File('assets/fonts/Outfit-$w.ttf').readAsBytesSync())));
  }
  await outfit.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(Future.value(ByteData.sublistView(File('$dir/MaterialIcons-Regular.otf').readAsBytesSync())));
  await icons.load();
}

class _FakeUpdates extends UpdateService {
  @override
  Future<List<ReleaseInfo>> fetchReleases() async => [
        ReleaseInfo(
          tag: 'v1.1.0-build2', version: '1.1.0', build: 2, publishedAt: DateTime(2026, 12, 10),
          notes: '### Novedades\n- Gastos fijos con su total al mes\n- Tarjetas con QR\n- Actualizaciones desde la app',
          assets: {'mis-balas.apk': (url: '', size: 24 * 1048576)},
        ),
        ReleaseInfo(
          tag: 'v1.0.0-build1', version: '1.0.0', build: 1, publishedAt: DateTime(2026, 11, 29),
          notes: '### Primera versión\n- Ingresos y gastos\n- Gráficos y categorías',
          assets: const {},
        ),
      ];
}

void main() {
  sqfliteFfiInit();
  setUp(mockHomeWidget);
  _novedades();

  testWidgets('capturas', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    late AppState state;
    await tester.runAsync(() async {
      await _loadFonts();
      Intl.defaultLocale = 'es';
      await initializeDateFormatting('es');
      SharedPreferences.setMockInitialValues({'userName': 'Julio', 'onboarded': true, 'avatar': 'genial'});
      final db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
      state = AppState(db, await SharedPreferences.getInstance());
      await state.load();
      final inc = state.categoriesOf(TxType.ingreso);
      final exp = state.categoriesOf(TxType.gasto);
      final n = DateTime.now();
      final efectivoUsd = await state.saveAccount(Account(
          name: 'Efectivo USD', currency: Currency.usd, initialCents: 5000, icon: 'efectivo',
          color: 0xFF463AF9, createdAt: n));
      final paypal = await state.saveAccount(Account(
          name: 'PayPal', currency: Currency.usd, initialCents: 2000, icon: 'online',
          color: 0xFF603F8B, createdAt: n));
      await state.addMovement(Movement(type: TxType.gasto, amountCents: 2000, currency: Currency.usd,
          accountId: paypal.id, categoryId: exp[6].id, label: 'Claude', date: DateTime(n.year, n.month - 2, 2),
          createdAt: n, repeat: Repeat.monthly));
      await state.addTransfer(Transfer(fromAccountId: efectivoUsd.id!, toAccountId: paypal.id!,
          amountFrom: 1500, amountTo: 1500, date: DateTime(n.year, n.month, 1), note: 'Recarga', createdAt: n));
      await state.saveCard(BankCard(
          alias: 'Sueldo CUP', bank: 'BANMET', number: '9200123456781234', phone: '55512345',
          color: 0xFF463AF9, createdAt: n));
      await state.saveCard(BankCard(
          alias: 'Ahorro USD', bank: 'BPA', number: '9225000011112222', color: 0xFFDF8D4B, createdAt: n));
      await state.addMovement(Movement(type: TxType.gasto, amountCents: 350000, categoryId: exp[0].id,
          label: 'Alquiler', date: DateTime(n.year, n.month - 3, 5), createdAt: n, repeat: Repeat.monthly));
      await state.addMovement(Movement(type: TxType.gasto, amountCents: 45000, categoryId: exp[6].id,
          label: 'Corriente', date: DateTime(n.year, n.month - 3, 15), createdAt: n, repeat: Repeat.monthly));
      await state.addMovement(Movement(type: TxType.gasto, amountCents: 90000, categoryId: exp[6].id,
          label: 'Internet Nauta', date: DateTime(n.year, n.month - 3, 30), createdAt: n, repeat: Repeat.monthly));
      await state.addMovement(Movement(type: TxType.ingreso, amountCents: 25000, currency: Currency.usd,
          categoryId: inc[1].id, label: 'Remesa', date: DateTime(n.year, n.month, 3), createdAt: n));
      for (var i = 0; i < 6; i++) {
        final d = DateTime(n.year, n.month - i, 5);
        await state.addMovement(Movement(type: TxType.ingreso, amountCents: 8000000 + i * 730000, categoryId: inc[4].id, label: 'Quincena', date: d, createdAt: n));
        await state.addMovement(Movement(type: TxType.ingreso, amountCents: 1500000 - i * 120000, categoryId: inc[1].id, label: 'Diseño web', date: d.add(const Duration(days: 8)), createdAt: n));
        for (var j = 0; j < exp.length; j++) {
          await state.addMovement(Movement(type: TxType.gasto, amountCents: (900000 / (j + 1)).round() + i * 41000, categoryId: exp[j].id, label: '', date: d.add(Duration(days: j)), createdAt: n));
        }
      }
    });
    await tester.runAsync(() async {
      // Los movimientos sembrados sin cuenta van a "Mi dinero <moneda>".
      await state.load();
      final cup = state.accounts.firstWhere((x) => x.currency == Currency.cup);
      await state.saveAccount(cup.copyWith(name: 'Efectivo CUP', initialCents: 1200000));
      state.setViewCurrency(Currency.usd);
    });
    await tester.pumpWidget(ChangeNotifierProvider.value(value: state, child: const MisBalasApp()));
    Future<void> shot(String name) async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
    }

    await shot('1_inicio');
    await tester.tap(find.text('Ver todas'));
    await shot('e_cuentas');
    await tester.tap(find.text('PayPal').first);
    await shot('f_cuenta');
    await tester.tap(find.text('De Efectivo USD'));
    await shot('g_transferencia');
    Navigator.of(tester.element(find.text('Eliminar transferencia'))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Transferir a otra cuenta'));
    await shot('h_transferir');
    Navigator.of(tester.element(find.byType(TransferPage))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    Navigator.of(tester.element(find.byType(AccountDetailPage))).pop();
    await tester.pump(const Duration(milliseconds: 300));
    Navigator.of(tester.element(find.byType(AccountsPage))).pop();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(UserAvatar).first);
    await shot('a_ajustes');
    await tester.tap(find.text('Compartir Mis Balas'));
    await shot('b_compartir');
    PackageInfo.setMockInitialValues(
        appName: 'Mis Balas', packageName: 'x', version: '1.0.0', buildNumber: '2001', buildSignature: '');
    Navigator.of(tester.element(find.byType(SharePage)))
        .push(MaterialPageRoute(builder: (_) => UpdatesPage(service: _FakeUpdates())));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await shot('d_actualizaciones');
    Navigator.of(tester.element(find.byType(UpdatesPage))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    Navigator.of(tester.element(find.byType(SharePage))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    Navigator.of(tester.element(find.byType(SettingsPage))).pop();
    await shot('1_inicio');
    await tester.tap(find.byTooltip('Banca móvil'));
    await shot('0_banca');
    await tester.tap(find.text('SUELDO CUP').first);
    await shot('c_tarjeta');
    Navigator.of(tester.element(find.byType(CardDetailPage))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(BankPage), findsOneWidget);
    Navigator.of(tester.element(find.byType(BankPage))).pop();
    await shot('1_inicio');
    await tester.tap(find.text('Ingresos').last);
    await shot('2_ingresos');
    await tester.tap(find.text('Gastos').last);
    await shot('3_gastos');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -520));
    await shot('3b_gastos_fijos');
    await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 520));
    await tester.tap(find.text('Gráficos').last);
    await shot('4_graficos');
    await tester.tap(find.text('Inicio').last);
    await tester.pump();
    await tester.tap(find.byTooltip('Añadir movimiento'));
    await shot('5_hoja');
    await tester.tap(find.text('Añadir gasto'));
    await shot('6_form');
    for (final k in ['8', '0', '0', '0', '0']) {
      await tester.tap(find.text(k).last);
    }
    await tester.tap(find.text('Elegir categoría'));
    await shot('7_categorias');
    await tester.tap(find.text('Comida').last);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), 'Almuerzo');
    await shot('8_form_lleno');
    await tester.tap(find.widgetWithText(FilledButton, 'Añadir gasto'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await shot('9_exito');
  });
}

/// Préstamos, apariencia y el modo apagón.
void _novedades() {
  testWidgets('capturas: préstamos y apariencia', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    addTearDown(() => AppColors.apply(AppTheme.balas, dark: false));
    late AppState state;
    await tester.runAsync(() async {
      await _loadFonts();
      Intl.defaultLocale = 'es';
      await initializeDateFormatting('es');
      SharedPreferences.setMockInitialValues({'userName': 'Julio', 'onboarded': true});
      final db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
      state = AppState(db, await SharedPreferences.getInstance());
      state.applyAppearance();
      await state.load();
      final n = DateTime.now();
      await state.saveAccount(Account(name: 'Efectivo CUP', currency: Currency.cup, initialCents: 4500000,
          color: 0xFF463AF9, createdAt: n));
      final exp = state.categoriesOf(TxType.gasto);
      final inc = state.categoriesOf(TxType.ingreso);
      await state.addMovement(Movement(type: TxType.ingreso, amountCents: 8000000, categoryId: inc[0].id,
          accountId: state.accounts.first.id, label: 'Quincena', date: DateTime(n.year, n.month, 2), createdAt: n));
      await state.addMovement(Movement(type: TxType.gasto, amountCents: 1250000, categoryId: exp[0].id,
          accountId: state.accounts.first.id, label: 'Mercado', date: DateTime(n.year, n.month, 3), createdAt: n));
      await state.saveLoan(Loan(kind: LoanKind.meDeben, person: 'Pedro Pérez', phone: '51234567', amountCents: 500000,
          paidCents: 200000, currency: Currency.cup, date: DateTime(n.year, n.month, 1),
          dueDate: DateTime(n.year, n.month + 1, 1), createdAt: n));
      await state.saveLoan(Loan(kind: LoanKind.meDeben, person: 'Bodega de Mary', amountCents: 120000,
          currency: Currency.cup, date: DateTime(n.year, n.month - 1, 20), dueDate: DateTime(n.year, n.month - 1, 28),
          createdAt: n));
      await state.saveLoan(Loan(kind: LoanKind.debo, person: 'Tía Carmen', amountCents: 300000,
          currency: Currency.cup, date: DateTime(n.year, n.month, 4), createdAt: n));
      await state.saveLoan(Loan(kind: LoanKind.meDeben, person: 'Luis', amountCents: 80000, paidCents: 80000,
          currency: Currency.cup, date: DateTime(n.year, n.month - 2, 4), createdAt: n));
    });
    await tester.pumpWidget(ChangeNotifierProvider.value(value: state, child: const MisBalasApp()));
    Future<void> shot(String name) async {
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('out/$name.png'));
    }

    await shot('n1_inicio');
    await tester.tap(find.text('Préstamos y fiados'));
    await shot('n2_prestamos');
    await tester.tap(find.text('Pedro Pérez'));
    await shot('n3_prestamo');
    Navigator.of(tester.element(find.text('Registrar abono'))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Nuevo'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Presté o fié'));
    await shot('n4_prestamo_nuevo');
    Navigator.of(tester.element(find.byType(LoanEditorPage))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    Navigator.of(tester.element(find.byType(LoansPage))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byType(UserAvatar).first);
    await shot('n5_ajustes');
    await tester.tap(find.text('Apariencia'));
    await shot('n6_apariencia');
    await tester.runAsync(() => state.setAppearance(theme: AppTheme.verde));
    await shot('n7_tema_verde');
    await tester.runAsync(() => state.setAppearance(apagon: true));
    await shot('n8_apagon');
    Navigator.of(tester.element(find.byType(AppearancePage))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    Navigator.of(tester.element(find.byType(SettingsPage))).pop();
    await shot('n9_inicio_apagon');
    await tester.tap(find.text('Préstamos y fiados'));
    await shot('na_prestamos_apagon');
    Navigator.of(tester.element(find.byType(LoansPage))).pop();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Gráficos').last);
    await shot('nb_graficos_apagon');
    await tester.tap(find.text('Inicio').last);
    await tester.pump();
    await tester.tap(find.byTooltip('Añadir movimiento'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.tap(find.text('Añadir gasto'));
    await shot('nc_form_apagon');
  });
}

/// Simula los canales del plugin home_widget (en las pruebas no hay Android).
void mockHomeWidget() {
  final m = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  m.setMockMethodCallHandler(const MethodChannel('home_widget'), (call) async => null);
  m.setMockStreamHandler(const EventChannel('home_widget/updates'), MockStreamHandler.inline(onListen: (_, _) {}));
}
