import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:mis_balas/core/format.dart';
import 'package:mis_balas/data/database.dart';
import 'package:mis_balas/data/models.dart';
import 'package:mis_balas/state/app_state.dart';
import 'package:mis_balas/ui/pages/loans_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  late AppState state;
  final today = DateTime(2026, 1, 10);

  setUpAll(() => initializeDateFormatting(appLocale));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    final db = await AppDatabase.open(path: inMemoryDatabasePath, factory: databaseFactoryFfiNoIsolate);
    state = AppState(db, await SharedPreferences.getInstance(), clock: () => today);
    await state.load();
  });

  Loan loan(LoanKind k, int cents, {Currency c = Currency.cup, String person = 'Pedro Pérez', String phone = ''}) =>
      Loan(kind: k, person: person, phone: phone, amountCents: cents, currency: c, date: today, createdAt: today);

  test('suma lo pendiente por tipo y moneda, con abonos', () async {
    await state.saveLoan(loan(LoanKind.meDeben, 50000));
    await state.saveLoan(loan(LoanKind.meDeben, 2000, c: Currency.usd));
    await state.saveLoan(loan(LoanKind.debo, 10000));
    expect(state.loansPending(LoanKind.meDeben, Currency.cup), 50000);
    expect(state.loansPending(LoanKind.debo, Currency.cup), 10000);

    final p = state.loans.firstWhere((l) => l.amountCents == 50000);
    await state.addLoanPayment(p, 20000);
    expect(state.loansPending(LoanKind.meDeben, Currency.cup), 30000);

    // Un abono mayor que lo pendiente lo deja saldado, sin pasarse.
    await state.addLoanPayment(state.loans.firstWhere((l) => l.id == p.id), 99999);
    final done = state.loans.firstWhere((l) => l.id == p.id);
    expect(done.settled, isTrue);
    expect(done.paidCents, 50000);
    expect(state.loansPending(LoanKind.meDeben, Currency.cup), 0);
  });

  test('los préstamos van en el respaldo y se borran con todo', () async {
    await state.saveLoan(loan(LoanKind.debo, 7000));
    final json = await state.exportJson();
    await state.wipeAll();
    expect(state.loans, isEmpty);
    await state.importJson(json);
    expect(state.loans.single.amountCents, 7000);
    expect(state.loans.single.kind, LoanKind.debo);
  });

  test('número de WhatsApp: 8 cifras se toman como de Cuba', () {
    expect(whatsappNumber('5 123 4567'), '5351234567');
    expect(whatsappNumber('+53 51234567'), '5351234567');
    expect(whatsappNumber(''), isNull);
  });

  test('el recordatorio lleva el nombre y el monto pendiente', () {
    final l = loan(LoanKind.meDeben, 150000).copyWith(paidCents: 50000);
    final text = loanReminderText(l);
    expect(text, startsWith('Hola Pedro'));
    expect(text, contains('1.000,00 CUP'));
  });
}
