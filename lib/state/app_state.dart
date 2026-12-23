import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme.dart';
import '../data/database.dart';
import '../data/models.dart';

class MonthTotals {
  final int year;
  final int month;
  final int ingresos;
  final int gastos;
  const MonthTotals(this.year, this.month, this.ingresos, this.gastos);
  int get balance => ingresos - gastos;
}

class CategoryTotal {
  final Category? category;
  final int cents;
  const CategoryTotal(this.category, this.cents);
}

/// Estado global: datos, ajustes y cálculos. Todo local.
class AppState extends ChangeNotifier {
  AppState(this._db, this._prefs, {DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final AppDatabase _db;
  final SharedPreferences _prefs;
  final DateTime Function() _clock;

  List<Movement> _movements = [];
  List<Category> _categories = [];
  List<BankCard> _cards = [];
  List<Account> _accounts = [];
  List<Transfer> _transfers = [];
  List<Loan> _loans = [];
  List<ShoppingList> _shoppingLists = [];
  bool _loaded = false;

  bool get loaded => _loaded;
  List<Movement> get movements => _movements;
  List<Category> get categories => _categories;
  List<BankCard> get cards => _cards;
  List<Account> get accounts => _accounts;
  List<Transfer> get transfers => _transfers;
  List<Loan> get loans => _loans;
  List<ShoppingList> get shoppingLists => _shoppingLists;
  DateTime get now => _clock();

  // ---------- Ajustes ----------
  String get userName => _prefs.getString('userName') ?? '';
  /// Moneda por defecto para movimientos nuevos.
  Currency get currency => _legacyCurrency(_prefs.getString('currency'));

  /// Versiones anteriores guardaban un símbolo ("\$", "€"…): se convierte.
  static Currency _legacyCurrency(String? v) => switch (v) {
        null => Currency.cup,
        '€' => Currency.eur,
        _ => Currency.values.any((c) => c.name == v) ? Currency.fromName(v) : Currency.cup,
      };

  Currency? _view;

  /// Moneda que se está viendo en totales y gráficos (no se mezclan monedas).
  Currency get viewCurrency => _view ?? currency;

  void setViewCurrency(Currency c) {
    if (c == viewCurrency) return;
    _view = c;
    notifyListeners();
  }
  String get avatar => _prefs.getString('avatar') ?? 'cara';
  bool get onboarded => _prefs.getBool('onboarded') ?? false;

  /// Modo privado: los montos se muestran como "****".
  bool get hideAmounts => _prefs.getBool('hideAmounts') ?? false;

  // ---------- Apariencia ----------
  AppTheme get appTheme => AppTheme.fromName(_prefs.getString('theme'));

  /// Modo apagón: negro puro y sin animaciones de más, para ahorrar batería.
  bool get apagon => _prefs.getBool('apagon') ?? false;

  /// Pone en [AppColors] el tema guardado. Se llama al arrancar y al cambiarlo.
  void applyAppearance() => AppColors.apply(appTheme, dark: apagon);

  Future<void> setAppearance({AppTheme? theme, bool? apagon}) async {
    if (theme != null) await _prefs.setString('theme', theme.name);
    if (apagon != null) await _prefs.setBool('apagon', apagon);
    applyAppearance();
    notifyListeners();
  }

  /// Vibración corta al guardar algo.
  bool get haptics => _prefs.getBool('haptics') ?? true;

  Future<void> setHaptics(bool v) async {
    await _prefs.setBool('haptics', v);
    notifyListeners();
  }

  Future<void> toggleHideAmounts() async {
    await _prefs.setBool('hideAmounts', !hideAmounts);
    notifyListeners();
  }

  /// Clave de avatar que indica que se usa la foto del usuario.
  static const fotoAvatar = 'foto';

  /// Sin foto: se muestra el ícono genérico de persona.
  static const avatarPorDefecto = 'persona';

  Uint8List? _photoCache;
  String? _photoKey;

  /// Foto de perfil (guardada localmente, ya reducida), o null.
  Uint8List? get avatarPhoto {
    if (avatar != fotoAvatar) return null;
    final s = _prefs.getString('avatarPhoto');
    if (s == null) return null;
    if (s != _photoKey) {
      _photoKey = s;
      _photoCache = base64Decode(s);
    }
    return _photoCache;
  }

  Future<void> saveProfile({String? name, Currency? currency, String? avatar, Uint8List? photo}) async {
    if (name != null) await _prefs.setString('userName', name.trim());
    if (currency != null) {
      await _prefs.setString('currency', currency.name);
      _view = currency;
    }
    if (photo != null) await _prefs.setString('avatarPhoto', base64Encode(photo));
    if (avatar != null) {
      await _prefs.setString('avatar', avatar);
      if (avatar != fotoAvatar) await _prefs.remove('avatarPhoto');
    }
    await _prefs.setBool('onboarded', true);
    notifyListeners();
  }

  // ---------- Carga ----------
  Future<void> load() async {
    final n = _clock();
    _loadedDay = DateTime(n.year, n.month, n.day);
    // Cualquier movimiento sin cuenta va a la cuenta de su moneda.
    await AppDatabase.assignOrphanMovements(_db.db);
    await generateRecurring();
    await _reload(cards: true);
    _loaded = true;
    notifyListeners();
  }

  /// Recarga categorías y movimientos. Las tarjetas (con sus QR, que pesan)
  /// solo se recargan cuando cambian ellas o todo el conjunto de datos.
  Future<void> _reload({bool cards = false}) async {
    _categories = await _db.categories();
    _movements = await _db.movements();
    _accounts = await _db.accounts();
    _transfers = await _db.transfers();
    _loans = await _db.loans();
    _shoppingLists = await _db.shoppingLists();
    // Monedas con datos: las de los movimientos y las de las cuentas.
    _usedCurrencies = {for (final m in _movements) m.currency, for (final a in _accounts) a.currency};
    _balances = null;
    if (cards) _cards = await _db.cards();
  }

  /// Crea las ocurrencias pendientes de los movimientos repetitivos
  /// hasta el día de hoy.
  Future<int> generateRecurring() async {
    final today = _clock();
    final end = DateTime(today.year, today.month, today.day, 23, 59, 59);
    var created = 0;
    final all = await _db.movements();
    for (final t in all.where((m) => m.isRecurring && m.parentId == null)) {
      var cursor = t.lastGenerated ?? t.date;
      var guard = 0;
      while (guard++ < 2000) {
        final n = t.repeat.next(cursor, t.date);
        if (n.isAfter(end)) break;
        if (t.repeatEnd != null && n.isAfter(t.repeatEnd!)) break;
        await _db.insertMovement(Movement(
          type: t.type,
          amountCents: t.amountCents,
          currency: t.currency,
          accountId: t.accountId,
          categoryId: t.categoryId,
          label: t.label,
          note: t.note,
          date: n,
          createdAt: today,
          parentId: t.id,
        ));
        cursor = n;
        created++;
      }
      if (cursor != (t.lastGenerated ?? t.date)) {
        await _db.updateMovement(t.copyWith(lastGenerated: cursor));
      }
    }
    return created;
  }

  // ---------- Movimientos ----------
  Future<Movement> addMovement(Movement m) async {
    final id = await _db.insertMovement(m);
    await generateRecurring();
    await _reload();
    notifyListeners();
    return m.copyWith(id: id);
  }

  Future<void> updateMovement(Movement m) async {
    await _db.updateMovement(m);
    await generateRecurring();
    await _reload();
    notifyListeners();
  }

  Future<void> deleteMovement(Movement m, {bool wholeSeries = false}) async {
    if (wholeSeries) {
      await _db.deleteSeries(m.parentId ?? m.id!);
    } else {
      await _db.deleteMovement(m.id!);
    }
    await _reload();
    notifyListeners();
  }

  /// Detiene una serie: no se generarán más ocurrencias.
  Future<void> stopSeries(Movement m) async {
    final templateId = m.parentId ?? m.id!;
    final t = _movements.firstWhere((x) => x.id == templateId);
    final today = _clock();
    await _db.updateMovement(t.copyWith(repeatEnd: DateTime(today.year, today.month, today.day)));
    await _reload();
    notifyListeners();
  }

  Movement? byId(int? id) {
    if (id == null) return null;
    for (final m in _movements) {
      if (m.id == id) return m;
    }
    return null;
  }

  // ---------- Categorías ----------
  Category? categoryById(int? id) {
    if (id == null) return null;
    for (final c in _categories) {
      if (c.id == id) return c;
    }
    return null;
  }

  List<Category> categoriesOf(TxType t) => _categories.where((c) => c.type == t).toList();

  Future<Category> saveCategory(Category c) async {
    if (c.id == null) {
      final id = await _db.insertCategory(c);
      await _reload();
      notifyListeners();
      return categoryById(id)!;
    }
    await _db.updateCategory(c);
    await _reload();
    notifyListeners();
    return c;
  }

  Future<void> deleteCategory(Category c) async {
    await _db.deleteCategory(c.id!);
    await _reload();
    notifyListeners();
  }

  int usageOf(Category c) => _movements.where((m) => m.categoryId == c.id).length;

  // ---------- Cuentas ----------
  Account? accountById(int? id) {
    if (id == null) return null;
    for (final a in _accounts) {
      if (a.id == id) return a;
    }
    return null;
  }

  List<Account> accountsOf(Currency c) => _accounts.where((a) => a.currency == c).toList();

  /// Cuenta que se propone al añadir un movimiento: la última usada, o la
  /// primera de la moneda que se está viendo, o la primera que haya.
  Account? get suggestedAccount {
    final last = accountById(_prefs.getInt('lastAccount'));
    if (last != null) return last;
    final same = accountsOf(viewCurrency);
    if (same.isNotEmpty) return same.first;
    return _accounts.isEmpty ? null : _accounts.first;
  }

  Future<void> rememberAccount(int id) => _prefs.setInt('lastAccount', id);

  Future<Account> saveAccount(Account a) async {
    var id = a.id;
    if (id == null) {
      id = await _db.insertAccount(a);
    } else {
      await _db.updateAccount(a);
    }
    await _reload();
    notifyListeners();
    return accountById(id)!;
  }

  /// Borra la cuenta junto con sus movimientos y transferencias.
  Future<void> deleteAccount(Account a) async {
    await _db.deleteAccount(a.id!);
    await _reload();
    notifyListeners();
  }

  List<Movement> movementsOf(Account a) => _movements.where((m) => m.accountId == a.id).toList();

  List<Transfer> transfersOf(Account a) =>
      _transfers.where((t) => t.fromAccountId == a.id || t.toAccountId == a.id).toList();

  DateTime get _endOfToday {
    final n = _clock();
    return DateTime(n.year, n.month, n.day, 23, 59, 59);
  }

  Map<int, int>? _balances;
  DateTime? _balancesDay;

  /// Saldo actual: saldo inicial + ingresos − gastos ± transferencias hasta hoy
  /// (lo programado para más adelante todavía no cuenta). Se calculan todos los
  /// saldos de una pasada y se guardan hasta que cambian los datos o el día.
  int balanceOf(Account a) {
    final end = _endOfToday;
    if (_balances == null || _balancesDay != end) {
      final map = {for (final acc in _accounts) acc.id!: acc.initialCents};
      for (final m in _movements) {
        final id = m.accountId;
        if (id != null && map.containsKey(id) && !m.date.isAfter(end)) map[id] = map[id]! + m.signedCents;
      }
      for (final t in _transfers) {
        if (t.date.isAfter(end)) continue;
        if (map.containsKey(t.toAccountId)) map[t.toAccountId] = map[t.toAccountId]! + t.amountTo;
        if (map.containsKey(t.fromAccountId)) map[t.fromAccountId] = map[t.fromAccountId]! - t.amountFrom;
      }
      _balances = map;
      _balancesDay = end;
    }
    return _balances![a.id] ?? a.initialCents;
  }

  /// Todo lo ahorrado en una moneda (suma de los saldos de sus cuentas).
  int totalSaved(Currency c) => accountsOf(c).fold(0, (sum, a) => sum + balanceOf(a));

  // ---------- Transferencias ----------
  Future<void> addTransfer(Transfer t) async {
    await _db.insertTransfer(t);
    await _reload();
    notifyListeners();
  }

  Future<void> deleteTransfer(Transfer t) async {
    await _db.deleteTransfer(t.id!);
    await _reload();
    notifyListeners();
  }

  // ---------- Préstamos y fiados ----------
  Future<void> saveLoan(Loan l) async {
    if (l.id == null) {
      await _db.insertLoan(l);
    } else {
      await _db.updateLoan(l);
    }
    await _reload();
    notifyListeners();
  }

  Future<void> deleteLoan(Loan l) async {
    await _db.deleteLoan(l.id!);
    await _reload();
    notifyListeners();
  }

  /// Registra un abono; nunca pasa de lo prestado.
  Future<void> addLoanPayment(Loan l, int cents) =>
      saveLoan(l.copyWith(paidCents: (l.paidCents + cents).clamp(0, l.amountCents)));

  /// Lo pendiente de un tipo en una moneda.
  int loansPending(LoanKind kind, Currency c) => _loans
      .where((l) => l.kind == kind && l.currency == c)
      .fold(0, (sum, l) => sum + l.pendingCents);

  // ---------- Listas de compras ----------
  ShoppingList? shoppingListById(int? id) => _shoppingLists.where((l) => l.id == id).firstOrNull;

  /// Lista a la que pertenece un gasto, si la hay.
  ShoppingList? shoppingListOf(Movement m) =>
      m.id == null ? null : _shoppingLists.where((l) => l.movementId == m.id).firstOrNull;

  Future<ShoppingList> saveShoppingList(ShoppingList l) async {
    final id = await _db.saveShoppingList(l, _clock());
    await _reload();
    notifyListeners();
    return shoppingListById(id)!;
  }

  /// Lista nueva con los productos de [from] sin comprar y su precio como referencia.
  Future<ShoppingList> repeatShoppingList(ShoppingList from, {required String name, required int accountId}) {
    // El precio anterior solo sirve de referencia si la moneda es la misma.
    final sameCurrency = accountById(from.accountId)?.currency == accountById(accountId)?.currency;
    return saveShoppingList(ShoppingList(
      name: name,
      accountId: accountId,
      createdAt: _clock(),
      items: [
        for (final i in from.items)
          ShoppingItem(
              listId: 0, name: i.name, lastPriceCents: sameCurrency ? i.priceCents ?? i.lastPriceCents : null),
      ],
    ));
  }

  Future<void> deleteShoppingList(ShoppingList l, {required bool withExpense}) async {
    await _db.deleteShoppingList(l, withExpense: withExpense);
    await _reload();
    notifyListeners();
  }

  Future<void> saveShoppingItem(ShoppingItem i) async {
    if (shoppingListById(i.listId) == null) return; // la lista ya se borró
    await _db.saveShoppingItem(i, _clock());
    await _reload();
    notifyListeners();
  }

  /// Quita un producto; si estaba comprado, su precio vuelve a la cuenta.
  Future<void> deleteShoppingItem(ShoppingItem i) async {
    if (shoppingListById(i.listId) == null) return;
    await _db.deleteShoppingItem(i, _clock());
    await _reload();
    notifyListeners();
  }

  // ---------- Tarjetas ----------
  Future<BankCard> saveCard(BankCard c) async {
    var id = c.id;
    if (id == null) {
      id = await _db.insertCard(c);
    } else {
      await _db.updateCard(c);
    }
    await _reload(cards: true);
    notifyListeners();
    return _cards.firstWhere((x) => x.id == id);
  }

  Future<void> deleteCard(BankCard c) async {
    await _db.deleteCard(c.id!);
    await _reload(cards: true);
    notifyListeners();
  }

  // ---------- Cálculos ----------
  // Todos los cálculos usan solo la moneda que se está viendo.
  bool _inPeriod(DateTime d, int year, int? month) =>
      d.year == year && (month == null || d.month == month);

  /// Movimientos de la moneda que se está viendo.
  Iterable<Movement> get scoped => _movements.where((m) => m.currency == viewCurrency);

  Iterable<Movement> inPeriod({TxType? type, required int year, int? month}) => scoped
      .where((m) => (type == null || m.type == type) && _inPeriod(m.date, year, month));

  // ---------- Gastos fijos ----------
  // Un gasto fijo es un gasto que se repite (la plantilla de la serie) y sigue activo.

  bool _active(Movement t) {
    final n = _clock();
    // Una serie que termina hoy (p. ej. al pulsar "Detener") ya no es un gasto fijo.
    return t.repeatEnd == null || t.repeatEnd!.isAfter(DateTime(n.year, n.month, n.day));
  }

  /// Gastos fijos activos de la moneda que se está viendo, por día del mes.
  List<Movement> get fixedExpenses => fixedExpensesIn(viewCurrency);

  /// Gastos fijos activos de una moneda concreta (el widget usa la principal).
  List<Movement> fixedExpensesIn(Currency c) => _movements
      .where((m) =>
          m.currency == c && m.type == TxType.gasto && m.isRecurring && m.parentId == null && _active(m))
      .toList()
    ..sort((a, b) => a.date.day.compareTo(b.date.day));

  /// Lo que cuesta al mes un gasto fijo (si no es mensual, su equivalente).
  int monthlyEquivalent(Movement t) => switch (t.repeat) {
        Repeat.never => 0,
        Repeat.daily => (t.amountCents * 365 / 12).round(),
        Repeat.weekly => (t.amountCents * 52 / 12).round(),
        Repeat.biweekly => (t.amountCents * 26 / 12).round(),
        Repeat.monthly => t.amountCents,
        Repeat.yearly => (t.amountCents / 12).round(),
      };

  int get fixedMonthlyTotal => fixedExpenses.fold(0, (a, t) => a + monthlyEquivalent(t));

  /// Si la serie ya tiene un movimiento registrado en el mes actual con fecha
  /// de hoy o anterior (uno con fecha futura todavía no cuenta como registrado).
  bool registeredThisMonth(Movement t) {
    final n = _clock();
    final endOfToday = DateTime(n.year, n.month, n.day, 23, 59, 59);
    return _movements.any((m) =>
        (m.id == t.id || m.parentId == t.id) &&
        m.date.year == n.year &&
        m.date.month == n.month &&
        !m.date.isAfter(endOfToday));
  }

  /// Próxima fecha en que se registrará la serie (null si ya terminó).
  DateTime? nextDate(Movement t) {
    final n = _clock();
    final today = DateTime(n.year, n.month, n.day);
    var d = t.date;
    var guard = 0;
    while (!d.isAfter(today) && guard++ < 5000) {
      d = t.repeat.next(d, t.date);
    }
    if (t.repeatEnd != null && d.isAfter(t.repeatEnd!)) return null;
    return d;
  }

  Set<Currency> _usedCurrencies = {};

  /// Monedas que tienen al menos un movimiento (se calcula al recargar).
  Set<Currency> get usedCurrencies => _usedCurrencies;

  int total(TxType type, {required int year, int? month}) =>
      inPeriod(type: type, year: year, month: month).fold(0, (a, m) => a + m.amountCents);

  int get balanceTotal => scoped.fold(0, (a, m) => a + m.signedCents);

  MonthTotals monthTotals(int year, int month) => MonthTotals(
        year,
        month,
        total(TxType.ingreso, year: year, month: month),
        total(TxType.gasto, year: year, month: month),
      );

  /// Totales de un mes en una moneda concreta, sin importar la que se esté viendo.
  MonthTotals monthTotalsIn(Currency c, int year, int month) {
    var inc = 0, exp = 0;
    for (final m in _movements) {
      if (m.currency != c || m.date.year != year || m.date.month != month) continue;
      if (m.type == TxType.ingreso) {
        inc += m.amountCents;
      } else {
        exp += m.amountCents;
      }
    }
    return MonthTotals(year, month, inc, exp);
  }

  /// Recarga si cambió el día desde la última carga (al volver a la app),
  /// para registrar los movimientos repetitivos que tocaban.
  DateTime? _loadedDay;

  Future<void> refreshIfNewDay() async {
    final n = _clock();
    final today = DateTime(n.year, n.month, n.day);
    if (_loadedDay == today) return;
    await load();
  }

  /// Los últimos [count] meses terminando en el mes actual.
  List<MonthTotals> lastMonths(int count) {
    final n = _clock();
    return List.generate(count, (i) {
      final d = DateTime(n.year, n.month - (count - 1 - i));
      return monthTotals(d.year, d.month);
    });
  }

  List<MonthTotals> yearMonths(int year) =>
      List.generate(12, (i) => monthTotals(year, i + 1));

  List<CategoryTotal> byCategory(TxType type, {required int year, int? month}) {
    final map = <int?, int>{};
    for (final m in inPeriod(type: type, year: year, month: month)) {
      map[m.categoryId] = (map[m.categoryId] ?? 0) + m.amountCents;
    }
    final list = map.entries.map((e) => CategoryTotal(categoryById(e.key), e.value)).toList()
      ..sort((a, b) => b.cents.compareTo(a.cents));
    return list;
  }

  DateTime? lastUpdated(TxType type) {
    DateTime? last;
    for (final m in scoped.where((m) => m.type == type)) {
      if (last == null || m.createdAt.isAfter(last)) last = m.createdAt;
    }
    return last;
  }

  List<int> get yearsWithData {
    final set = {..._movements.map((m) => m.date.year), _clock().year};
    return set.toList()..sort();
  }

  // ---------- Respaldo ----------
  Future<String> exportJson() async =>
      const JsonEncoder.withIndent('  ').convert(await _db.exportAll());

  Future<void> importJson(String text) async {
    final data = jsonDecode(text) as Map<String, dynamic>;
    await _db.importAll(data);
    await generateRecurring();
    await _reload(cards: true);
    notifyListeners();
  }

  Future<void> wipeAll() async {
    await _db.wipe();
    await _reload(cards: true);
    notifyListeners();
  }
}
