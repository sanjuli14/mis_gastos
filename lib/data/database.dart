import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Acceso a la base de datos SQLite local. Todo vive en el dispositivo.
class AppDatabase {
  AppDatabase._(this.db);
  final Database db;

  static const _version = 4;

  static Future<AppDatabase> open({String? path, DatabaseFactory? factory}) async {
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), 'mis_balas.db');
    final db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: _version,
        singleInstance: path != inMemoryDatabasePath,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onUpgrade: (db, oldV, newV) async {
          if (oldV < 3) await _migrateColors(db);
          if (oldV < 4) {
            // v4: moneda por movimiento (los anteriores quedan en CUP) y tarjetas.
            await db.execute("ALTER TABLE movements ADD COLUMN currency TEXT NOT NULL DEFAULT 'cup'");
            await _createCards(db);
          }
        },
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE categories(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              name TEXT NOT NULL,
              type TEXT NOT NULL,
              icon TEXT NOT NULL,
              color INTEGER NOT NULL
            )''');
          await db.execute('''
            CREATE TABLE movements(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              type TEXT NOT NULL,
              amount_cents INTEGER NOT NULL,
              currency TEXT NOT NULL DEFAULT 'cup',
              category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
              label TEXT NOT NULL DEFAULT '',
              note TEXT NOT NULL DEFAULT '',
              date INTEGER NOT NULL,
              created_at INTEGER NOT NULL,
              repeat TEXT NOT NULL DEFAULT 'never',
              repeat_end INTEGER,
              parent_id INTEGER REFERENCES movements(id) ON DELETE SET NULL,
              last_generated INTEGER
            )''');
          await db.execute('CREATE INDEX idx_mov_date ON movements(date)');
          await _createCards(db);
          await _seedCategories(db);
        },
      ),
    );
    return AppDatabase._(db);
  }

  /// v3: pasa los colores de categorías de paletas anteriores (verde y gris)
  /// a la paleta de color. Un solo UPDATE para que unos cambios no pisen a otros.
  static Future<void> _migrateColors(DatabaseExecutor db) async {
    final cases = _oldToNewColor.entries.map((e) => 'WHEN ${e.key} THEN ${e.value}').join(' ');
    await db.execute('UPDATE categories SET color = CASE color $cases ELSE color END');
  }

  static Future<void> _createCards(DatabaseExecutor db) => db.execute('''
        CREATE TABLE cards(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          alias TEXT NOT NULL,
          bank TEXT NOT NULL,
          number TEXT NOT NULL,
          phone TEXT NOT NULL DEFAULT '',
          color INTEGER NOT NULL,
          qr BLOB,
          created_at INTEGER NOT NULL
        )''');

  // ---------- Tarjetas ----------
  Future<List<BankCard>> cards() async {
    final rows = await db.query('cards', orderBy: 'created_at');
    return rows.map(BankCard.fromMap).toList();
  }

  Future<int> insertCard(BankCard c) => db.insert('cards', c.toMap());

  Future<void> updateCard(BankCard c) => db.update('cards', c.toMap(), where: 'id = ?', whereArgs: [c.id]);

  Future<void> deleteCard(int id) => db.delete('cards', where: 'id = ?', whereArgs: [id]);

  static Future<void> _seedCategories(DatabaseExecutor db) async {
    for (final c in defaultCategories) {
      await db.insert('categories', c.toMap());
    }
  }

  // ---------- Categorías ----------
  Future<List<Category>> categories() async {
    final rows = await db.query('categories', orderBy: 'type, name COLLATE NOCASE');
    return rows.map(Category.fromMap).toList();
  }

  Future<int> insertCategory(Category c) => db.insert('categories', c.toMap());

  Future<void> updateCategory(Category c) =>
      db.update('categories', c.toMap(), where: 'id = ?', whereArgs: [c.id]);

  Future<void> deleteCategory(int id) => db.delete('categories', where: 'id = ?', whereArgs: [id]);

  // ---------- Movimientos ----------
  Future<List<Movement>> movements() async {
    final rows = await db.query('movements', orderBy: 'date DESC, id DESC');
    return rows.map(Movement.fromMap).toList();
  }

  Future<int> insertMovement(Movement m) => db.insert('movements', m.toMap());

  Future<void> updateMovement(Movement m) =>
      db.update('movements', m.toMap(), where: 'id = ?', whereArgs: [m.id]);

  Future<void> deleteMovement(int id) => db.delete('movements', where: 'id = ?', whereArgs: [id]);

  /// Borra la plantilla y todas sus ocurrencias generadas.
  Future<void> deleteSeries(int templateId) => db.transaction((tx) async {
        await tx.delete('movements', where: 'parent_id = ?', whereArgs: [templateId]);
        await tx.delete('movements', where: 'id = ?', whereArgs: [templateId]);
      });

  // ---------- Copias de seguridad ----------
  Future<Map<String, Object?>> exportAll() async => {
        'app': 'mis_balas',
        'version': _version,
        'exported_at': DateTime.now().toIso8601String(),
        'categories': await db.query('categories'),
        'movements': await db.query('movements'),
        // El QR es binario: va en base64 dentro del JSON.
        'cards': [
          for (final c in await db.query('cards'))
            {...c, 'qr': c['qr'] == null ? null : base64Encode(c['qr']! as List<int>)},
        ],
      };

  Future<void> importAll(Map<String, dynamic> data) async {
    if (data['app'] != 'mis_balas') {
      throw const FormatException('El archivo no es una copia de Mis Balas');
    }
    final cats = (data['categories'] as List).cast<Map<String, dynamic>>();
    final movs = (data['movements'] as List).cast<Map<String, dynamic>>();
    final cards = ((data['cards'] as List?) ?? const []).cast<Map<String, dynamic>>();
    await db.transaction((tx) async {
      await tx.delete('movements');
      await tx.delete('categories');
      await tx.delete('cards');
      for (final c in cards) {
        final qr = c['qr'] as String?;
        await tx.insert('cards', {...c, 'qr': qr == null ? null : base64Decode(qr)});
      }
      for (final c in cats) {
        await tx.insert('categories', Map<String, Object?>.from(c));
      }
      // Primero plantillas (sin padre) para respetar las claves foráneas.
      final sorted = [...movs]..sort((a, b) => (a['parent_id'] == null ? 0 : 1)
          .compareTo(b['parent_id'] == null ? 0 : 1));
      for (final m in sorted) {
        await tx.insert('movements', Map<String, Object?>.from(m));
      }
      // Respaldos de versiones anteriores traen los colores de paletas viejas.
      if (((data['version'] as num?) ?? 1) < 3) await _migrateColors(tx);
    });
  }

  Future<void> wipe() => db.transaction((tx) async {
        await tx.delete('cards');
        await tx.delete('movements');
        await tx.delete('categories');
        await _seedCategories(tx);
      });
}

const defaultCategories = <Category>[
  Category(name: 'Sueldo', type: TxType.ingreso, icon: 'trabajo', color: 0xFF463AF9),
  Category(name: 'Freelance', type: TxType.ingreso, icon: 'freelance', color: 0xFF603F8B),
  Category(name: 'Ventas', type: TxType.ingreso, icon: 'ventas', color: 0xFFDF8D4B),
  Category(name: 'Inversiones', type: TxType.ingreso, icon: 'inversion', color: 0xFFDA890F),
  Category(name: 'Regalos', type: TxType.ingreso, icon: 'regalo', color: 0xFFC9323C),
  Category(name: 'Otro', type: TxType.ingreso, icon: 'otro', color: 0xFF6A6E74),
  Category(name: 'Comida', type: TxType.gasto, icon: 'comida', color: 0xFFDF8D4B),
  Category(name: 'Mercado', type: TxType.gasto, icon: 'mercado', color: 0xFF463AF9),
  Category(name: 'Transporte', type: TxType.gasto, icon: 'transporte', color: 0xFF524C78),
  Category(name: 'Casa', type: TxType.gasto, icon: 'casa', color: 0xFF603F8B),
  Category(name: 'Servicios', type: TxType.gasto, icon: 'servicios', color: 0xFFDA890F),
  Category(name: 'Salud', type: TxType.gasto, icon: 'salud', color: 0xFFC9323C),
  Category(name: 'Ocio', type: TxType.gasto, icon: 'ocio', color: 0xFFB30C11),
  Category(name: 'Otro', type: TxType.gasto, icon: 'otro', color: 0xFF6A6E74),
];

/// Colores de paletas anteriores (verde v1 y gris v2) y su equivalente actual.
const _oldToNewColor = <int, int>{
  // v1 (verde/dorada)
  0xFF3DDC97: 0xFF463AF9,
  0xFF1E5A45: 0xFF603F8B,
  0xFFF2C14E: 0xFFDF8D4B,
  0xFF5FA88A: 0xFFDA890F,
  0xFFB9851A: 0xFFC9323C,
  0xFF7A8F86: 0xFF6A6E74,
  0xFF0E3B2C: 0xFF524C78,
  0xFFD9A63A: 0xFFB30C11,
  0xFFA8F0CF: 0xFFD4C1B1,
  0xFFF8DFA2: 0xFFD4C1B1,
  0xFF8FEBC3: 0xFFD4C1B1,
  0xFFF7DA94: 0xFFD4C1B1,
  0xFF2E7D62: 0xFF603F8B,
  // v2 (gris)
  0xFF3F3F3F: 0xFF463AF9,
  0xFF6A6E74: 0xFF603F8B,
  0xFFA09F98: 0xFFDF8D4B,
  0xFF575757: 0xFFDA890F,
  0xFFBFBFB6: 0xFFC9323C,
  0xFFACACAC: 0xFF6A6E74,
  0xFF4E5156: 0xFF524C78,
  0xFF8D8B84: 0xFFB30C11,
  0xFFDBD8CD: 0xFFD4C1B1,
  0xFFC9C6BA: 0xFFD4C1B1,
};
