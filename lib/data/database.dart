import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// Acceso a la base de datos SQLite local. Todo vive en el dispositivo.
class AppDatabase {
  AppDatabase._(this.db);
  final Database db;

  static const _version = 7;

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
          if (oldV < 5) {
            // v5: cuentas y transferencias. Los movimientos existentes se
            // reparten en una cuenta por moneda ("Mi dinero USD"...).
            await _createAccounts(db);
            await db.execute(
                'ALTER TABLE movements ADD COLUMN account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL');
            await assignOrphanMovements(db);
          }
          if (oldV < 6) await _createLoans(db); // v6: préstamos y fiados
          if (oldV < 7) await _createShopping(db); // v7: listas de compras
        },
        onCreate: (db, _) async {
          await _createAccounts(db);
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
              account_id INTEGER REFERENCES accounts(id) ON DELETE SET NULL,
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
          await _createLoans(db);
          await _createShopping(db);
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

  static Future<void> _createLoans(DatabaseExecutor db) => db.execute('''
        CREATE TABLE loans(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          kind TEXT NOT NULL,
          person TEXT NOT NULL,
          phone TEXT NOT NULL DEFAULT '',
          amount_cents INTEGER NOT NULL,
          paid_cents INTEGER NOT NULL DEFAULT 0,
          currency TEXT NOT NULL,
          date INTEGER NOT NULL,
          due_date INTEGER,
          note TEXT NOT NULL DEFAULT '',
          created_at INTEGER NOT NULL
        )''');

  static Future<void> _createShopping(DatabaseExecutor db) async {
    await db.execute('''
        CREATE TABLE shopping_lists(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
          movement_id INTEGER REFERENCES movements(id) ON DELETE SET NULL,
          created_at INTEGER NOT NULL
        )''');
    await db.execute('''
        CREATE TABLE shopping_items(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          list_id INTEGER NOT NULL REFERENCES shopping_lists(id) ON DELETE CASCADE,
          name TEXT NOT NULL,
          price_cents INTEGER,
          last_price_cents INTEGER
        )''');
  }

  static Future<void> _createAccounts(DatabaseExecutor db) async {
    await db.execute('''
        CREATE TABLE accounts(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT NOT NULL,
          currency TEXT NOT NULL,
          initial_cents INTEGER NOT NULL DEFAULT 0,
          icon TEXT NOT NULL DEFAULT 'efectivo',
          color INTEGER NOT NULL,
          created_at INTEGER NOT NULL
        )''');
    await db.execute('''
        CREATE TABLE transfers(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          from_account INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
          to_account INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
          amount_from INTEGER NOT NULL,
          amount_to INTEGER NOT NULL,
          date INTEGER NOT NULL,
          note TEXT NOT NULL DEFAULT '',
          created_at INTEGER NOT NULL
        )''');
  }

  /// Los movimientos sin cuenta (de versiones anteriores o de respaldos viejos)
  /// van a una cuenta "Mi dinero (moneda)" por cada moneda, que se crea si falta.
  static Future<void> assignOrphanMovements(DatabaseExecutor db) async {
    final rows = await db.rawQuery('SELECT DISTINCT currency FROM movements WHERE account_id IS NULL');
    for (final r in rows) {
      final cur = Currency.fromName(r['currency'] as String?);
      final id = await db.insert('accounts', Account(
        name: 'Mi dinero ${cur.label}',
        currency: cur,
        color: 0xFF463AF9,
        createdAt: DateTime.now(),
      ).toMap());
      await db.update('movements', {'account_id': id},
          where: 'account_id IS NULL AND currency = ?', whereArgs: [cur.name]);
    }
  }

  // ---------- Cuentas y transferencias ----------
  Future<List<Account>> accounts() async {
    final rows = await db.query('accounts', orderBy: 'created_at, id');
    return rows.map(Account.fromMap).toList();
  }

  Future<int> insertAccount(Account a) => db.insert('accounts', a.toMap());

  /// Actualiza la cuenta y la moneda de sus movimientos (van siempre a la par).
  Future<void> updateAccount(Account a) => db.transaction((tx) async {
        await tx.update('accounts', a.toMap(), where: 'id = ?', whereArgs: [a.id]);
        await tx.update('movements', {'currency': a.currency.name}, where: 'account_id = ?', whereArgs: [a.id]);
      });

  /// Borra la cuenta con sus movimientos y transferencias.
  Future<void> deleteAccount(int id) => db.transaction((tx) async {
        await tx.delete('movements', where: 'account_id = ?', whereArgs: [id]);
        await tx.delete('transfers', where: 'from_account = ? OR to_account = ?', whereArgs: [id, id]);
        await tx.delete('accounts', where: 'id = ?', whereArgs: [id]);
      });

  Future<List<Transfer>> transfers() async {
    final rows = await db.query('transfers', orderBy: 'date DESC, id DESC');
    return rows.map(Transfer.fromMap).toList();
  }

  Future<int> insertTransfer(Transfer t) => db.insert('transfers', t.toMap());

  Future<void> deleteTransfer(int id) => db.delete('transfers', where: 'id = ?', whereArgs: [id]);

  // ---------- Préstamos y fiados ----------
  Future<List<Loan>> loans() async {
    final rows = await db.query('loans', orderBy: 'date DESC, id DESC');
    return rows.map(Loan.fromMap).toList();
  }

  Future<int> insertLoan(Loan l) => db.insert('loans', l.toMap());

  Future<void> updateLoan(Loan l) => db.update('loans', l.toMap(), where: 'id = ?', whereArgs: [l.id]);

  Future<void> deleteLoan(int id) => db.delete('loans', where: 'id = ?', whereArgs: [id]);

  // ---------- Listas de compras ----------
  Future<List<ShoppingList>> shoppingLists() async {
    final byList = <int, List<ShoppingItem>>{};
    for (final r in await db.query('shopping_items', orderBy: 'id')) {
      final i = ShoppingItem.fromMap(r);
      (byList[i.listId] ??= []).add(i);
    }
    final rows = await db.query('shopping_lists', orderBy: 'created_at DESC, id DESC');
    return [for (final r in rows) ShoppingList.fromMap(r, byList[r['id']] ?? const [])];
  }

  /// Crea la lista con sus productos, o actualiza su nombre y su cuenta.
  Future<int> saveShoppingList(ShoppingList l, DateTime now) => db.transaction((tx) async {
        var id = l.id;
        if (id == null) {
          id = await tx.insert('shopping_lists', l.toMap());
          for (final i in l.items) {
            await tx.insert('shopping_items', {...i.toMap(), 'list_id': id});
          }
        } else {
          await tx.update('shopping_lists', {'name': l.name, 'account_id': l.accountId},
              where: 'id = ?', whereArgs: [id]);
        }
        await _syncShoppingExpense(tx, id, now);
        return id;
      });

  Future<void> saveShoppingItem(ShoppingItem i, DateTime now) => db.transaction((tx) async {
        await tx.insert('shopping_items', i.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
        await _syncShoppingExpense(tx, i.listId, now);
      });

  Future<void> deleteShoppingItem(ShoppingItem i, DateTime now) => db.transaction((tx) async {
        await tx.delete('shopping_items', where: 'id = ?', whereArgs: [i.id]);
        await _syncShoppingExpense(tx, i.listId, now);
      });

  /// Borra la lista; con [withExpense] también su gasto (el dinero vuelve a la cuenta).
  Future<void> deleteShoppingList(ShoppingList l, {required bool withExpense}) => db.transaction((tx) async {
        await tx.delete('shopping_lists', where: 'id = ?', whereArgs: [l.id]);
        if (withExpense && l.movementId != null) {
          await tx.delete('movements', where: 'id = ?', whereArgs: [l.movementId]);
        }
      });

  /// Deja el gasto de la lista igual a la suma de lo comprado: lo crea con la
  /// primera compra, lo ajusta con las demás y lo quita si no queda ninguna.
  static Future<void> _syncShoppingExpense(DatabaseExecutor tx, int listId, DateTime now) async {
    final r = (await tx.rawQuery('''
        SELECT l.name, l.account_id, l.movement_id, a.currency,
          (SELECT COALESCE(SUM(price_cents), 0) FROM shopping_items WHERE list_id = l.id) AS total
        FROM shopping_lists l JOIN accounts a ON a.id = l.account_id WHERE l.id = ?''', [listId])).single;
    final movementId = r['movement_id'] as int?;
    final total = r['total'] as int;
    if (total == 0) {
      if (movementId != null) await tx.delete('movements', where: 'id = ?', whereArgs: [movementId]);
      return;
    }
    final values = {
      'amount_cents': total,
      'account_id': r['account_id'],
      'currency': r['currency'],
      'label': r['name'],
    };
    if (movementId != null) {
      await tx.update('movements', values, where: 'id = ?', whereArgs: [movementId]);
      return;
    }
    final cat = await tx.query('categories',
        columns: ['id'], where: "type = 'gasto' AND icon = 'mercado'", orderBy: 'id', limit: 1);
    final id = await tx.insert('movements', {
      ...values,
      'type': TxType.gasto.name,
      'category_id': cat.firstOrNull?['id'],
      'date': now.millisecondsSinceEpoch,
      'created_at': now.millisecondsSinceEpoch,
    });
    await tx.update('shopping_lists', {'movement_id': id}, where: 'id = ?', whereArgs: [listId]);
  }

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

  /// Si es el gasto de una lista de compras, sus productos vuelven a pendientes.
  Future<void> deleteMovement(int id) => db.transaction((tx) async {
        await tx.rawUpdate('''
            UPDATE shopping_items SET last_price_cents = price_cents, price_cents = NULL
            WHERE price_cents IS NOT NULL
              AND list_id IN (SELECT id FROM shopping_lists WHERE movement_id = ?)''', [id]);
        await tx.delete('movements', where: 'id = ?', whereArgs: [id]);
      });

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
        'accounts': await db.query('accounts'),
        'transfers': await db.query('transfers'),
        'loans': await db.query('loans'),
        'shopping_lists': await db.query('shopping_lists'),
        'shopping_items': await db.query('shopping_items'),
        // El QR es binario: va en base64 dentro del JSON.
        'cards': [
          for (final c in await db.query('cards'))
            {...c, 'qr': c['qr'] == null ? null : base64Encode(c['qr']! as List<int>)},
        ],
      };

  Future<void> importAll(Map<String, dynamic> data) async {
    if (data['app'] != 'mis_balas') {
      throw const FormatException('El archivo no es una copia de Porket');
    }
    final cats = (data['categories'] as List).cast<Map<String, dynamic>>();
    final movs = (data['movements'] as List).cast<Map<String, dynamic>>();
    final cards = ((data['cards'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final accounts = ((data['accounts'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final transfers = ((data['transfers'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final loans = ((data['loans'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final lists = ((data['shopping_lists'] as List?) ?? const []).cast<Map<String, dynamic>>();
    final items = ((data['shopping_items'] as List?) ?? const []).cast<Map<String, dynamic>>();
    await db.transaction((tx) async {
      await tx.delete('shopping_lists'); // sus productos se borran en cascada
      await tx.delete('loans');
      await tx.delete('transfers');
      await tx.delete('movements');
      await tx.delete('accounts');
      await tx.delete('categories');
      await tx.delete('cards');
      // Cuentas antes que movimientos y transferencias (las referencian).
      for (final a in accounts) {
        await tx.insert('accounts', Map<String, Object?>.from(a));
      }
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
      for (final t in transfers) {
        await tx.insert('transfers', Map<String, Object?>.from(t));
      }
      for (final l in loans) {
        await tx.insert('loans', Map<String, Object?>.from(l));
      }
      for (final l in lists) {
        await tx.insert('shopping_lists', Map<String, Object?>.from(l));
      }
      for (final i in items) {
        await tx.insert('shopping_items', Map<String, Object?>.from(i));
      }
      // Respaldos anteriores a las cuentas: una cuenta por moneda.
      await assignOrphanMovements(tx);
      // Respaldos de versiones anteriores traen los colores de paletas viejas.
      if (((data['version'] as num?) ?? 1) < 3) await _migrateColors(tx);
    });
  }

  Future<void> wipe() => db.transaction((tx) async {
        await tx.delete('cards');
        await tx.delete('shopping_lists');
        await tx.delete('loans');
        await tx.delete('transfers');
        await tx.delete('movements');
        await tx.delete('accounts');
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
