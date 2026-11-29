import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mis_balas/data/database.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  test('v2 → v3: colores grises pasan a la paleta de color sin pisarse', () async {
    final dir = await Directory.systemTemp.createTemp('mis_balas_mig');
    final path = '${dir.path}/db.sqlite';
    final f = databaseFactoryFfiNoIsolate;

    // Base de datos tal como la dejaba la versión anterior (v2, gris).
    var app = await AppDatabase.open(path: path, factory: f);
    await app.db.execute("UPDATE categories SET color = ${0xFFACACAC} WHERE name = 'Otro'");
    await app.db.execute("UPDATE categories SET color = ${0xFF6A6E74} WHERE name = 'Freelance'");
    // Simula el esquema v2: sin moneda en movimientos ni tabla de tarjetas.
    await app.db.execute('ALTER TABLE movements DROP COLUMN currency');
    await app.db.execute('DROP TABLE cards');
    await app.db.insert('movements', {
      'type': 'gasto', 'amount_cents': 500, 'label': 'viejo', 'note': '',
      'date': 0, 'created_at': 0, 'repeat': 'never',
    });
    await app.db.execute('PRAGMA user_version = 2');
    await app.db.close();

    app = await AppDatabase.open(path: path, factory: f);
    final cats = {for (final c in await app.categories()) '${c.type.name}-${c.name}': c.color};
    expect(cats['ingreso-Otro'], 0xFF6A6E74); // gris claro → pizarra (y no sigue a morado)
    expect(cats['ingreso-Freelance'], 0xFF603F8B); // pizarra → morado
    // v4: los movimientos anteriores quedan en CUP y existe la tabla de tarjetas.
    expect((await app.movements()).single.currency.name, 'cup');
    expect(await app.cards(), isEmpty);
    await app.db.close();
    await dir.delete(recursive: true);
  });
}
