import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mis_balas/data/database.dart';
import 'package:mis_balas/data/models.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('v2 → v5: colores, moneda CUP y una cuenta por moneda para los movimientos viejos', () async {
    final dir = await Directory.systemTemp.createTemp('mis_balas_mig');
    final path = '${dir.path}/db.sqlite';
    final f = databaseFactoryFfiNoIsolate;

    // Base de datos tal como la dejaba la versión 2 (paleta gris, sin moneda,
    // sin tarjetas ni cuentas).
    final old = await f.openDatabase(path);
    await old.execute('''
      CREATE TABLE categories(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
        type TEXT NOT NULL, icon TEXT NOT NULL, color INTEGER NOT NULL)''');
    await old.execute('''
      CREATE TABLE movements(id INTEGER PRIMARY KEY AUTOINCREMENT, type TEXT NOT NULL,
        amount_cents INTEGER NOT NULL,
        category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
        label TEXT NOT NULL DEFAULT '', note TEXT NOT NULL DEFAULT '', date INTEGER NOT NULL,
        created_at INTEGER NOT NULL, repeat TEXT NOT NULL DEFAULT 'never', repeat_end INTEGER,
        parent_id INTEGER REFERENCES movements(id) ON DELETE SET NULL, last_generated INTEGER)''');
    await old.insert('categories', {'name': 'Otro', 'type': 'ingreso', 'icon': 'otro', 'color': 0xFFACACAC});
    await old.insert('categories', {'name': 'Freelance', 'type': 'ingreso', 'icon': 'freelance', 'color': 0xFF6A6E74});
    await old.insert('movements', {
      'type': 'gasto', 'amount_cents': 500, 'label': 'viejo', 'date': 0, 'created_at': 0,
    });
    await old.insert('movements', {
      'type': 'ingreso', 'amount_cents': 2000, 'label': 'viejo 2', 'date': 0, 'created_at': 0,
    });
    await old.execute('PRAGMA user_version = 2');
    await old.close();

    final app = await AppDatabase.open(path: path, factory: f);
    final cats = {for (final c in await app.categories()) c.name: c.color};
    expect(cats['Otro'], 0xFF6A6E74); // gris claro → pizarra (y no sigue a morado)
    expect(cats['Freelance'], 0xFF603F8B); // pizarra → morado

    final movs = await app.movements();
    expect(movs.map((m) => m.currency).toSet(), {Currency.cup});
    final accounts = await app.accounts();
    expect(accounts.single.name, 'Mi dinero CUP');
    expect(movs.every((m) => m.accountId == accounts.single.id), isTrue);
    expect(await app.cards(), isEmpty);
    expect(await app.transfers(), isEmpty);

    await app.db.close();
    await dir.delete(recursive: true);
  });
}
