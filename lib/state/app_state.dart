import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:shared_preferences/shared_preferences.dart';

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
  bool _loaded = false;

  bool get loaded => _loaded;
  List<Movement> get movements => _movements;
  List<Category> get categories => _categories;
  DateTime get now => _clock();

  // ---------- Ajustes ----------
  String get userName => _prefs.getString('userName') ?? '';
  String get currency => _prefs.getString('currency') ?? r'$';
  String get avatar => _prefs.getString('avatar') ?? 'cara';
  bool get onboarded => _prefs.getBool('onboarded') ?? false;

  /// Clave de avatar que indica que se usa la foto del usuario.
  static const fotoAvatar = 'foto';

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

  Future<void> saveProfile({String? name, String? currency, String? avatar, Uint8List? photo}) async {
    if (name != null) await _prefs.setString('userName', name.trim());
    if (currency != null) await _prefs.setString('currency', currency.trim());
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
    await generateRecurring();
    await _reload();
    _loaded = true;
    notifyListeners();
  }

  Future<void> _reload() async {
    _categories = await _db.categories();
    _movements = await _db.movements();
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

  // ---------- Cálculos ----------
  bool _inPeriod(DateTime d, int year, int? month) =>
      d.year == year && (month == null || d.month == month);

  Iterable<Movement> inPeriod({TxType? type, required int year, int? month}) => _movements
      .where((m) => (type == null || m.type == type) && _inPeriod(m.date, year, month));

  int total(TxType type, {required int year, int? month}) =>
      inPeriod(type: type, year: year, month: month).fold(0, (a, m) => a + m.amountCents);

  int get balanceTotal => _movements.fold(0, (a, m) => a + m.signedCents);

  MonthTotals monthTotals(int year, int month) => MonthTotals(
        year,
        month,
        total(TxType.ingreso, year: year, month: month),
        total(TxType.gasto, year: year, month: month),
      );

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
    for (final m in _movements.where((m) => m.type == type)) {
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
    await _reload();
    notifyListeners();
  }

  Future<void> wipeAll() async {
    await _db.wipe();
    await _reload();
    notifyListeners();
  }
}
