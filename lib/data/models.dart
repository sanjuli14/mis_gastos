import 'dart:typed_data';

import 'package:flutter/material.dart';

enum TxType {
  ingreso,
  gasto;

  String get label => this == TxType.ingreso ? 'Ingreso' : 'Gasto';
  String get plural => this == TxType.ingreso ? 'Ingresos' : 'Gastos';
}

/// Monedas de la app (sin símbolos, solo su nombre).
enum Currency {
  cup('CUP', 'CUP'),
  usd('USD', 'USD'),
  eur('EURO', 'EURO'),
  transf('TRANSFERENCIA', 'TRANSF.');

  const Currency(this.label, this.short);

  /// Nombre completo para selectores ("TRANSFERENCIA").
  final String label;

  /// Nombre corto para mostrar junto a los montos ("TRANSF.").
  final String short;

  static Currency fromName(String? n) =>
      Currency.values.firstWhere((c) => c.name == n, orElse: () => Currency.cup);
}

enum Repeat {
  never('Nunca'),
  daily('Cada día'),
  weekly('Cada semana'),
  biweekly('Cada 2 semanas'),
  monthly('Cada mes'),
  yearly('Cada año');

  const Repeat(this.label);
  final String label;

  /// Siguiente fecha de la serie a partir de [from].
  DateTime next(DateTime from, DateTime anchor) {
    switch (this) {
      case Repeat.never:
        return from;
      case Repeat.daily:
        return DateTime(from.year, from.month, from.day + 1);
      case Repeat.weekly:
        return DateTime(from.year, from.month, from.day + 7);
      case Repeat.biweekly:
        return DateTime(from.year, from.month, from.day + 14);
      case Repeat.monthly:
        return _addMonths(from, 1, anchor.day);
      case Repeat.yearly:
        return _addMonths(from, 12, anchor.day);
    }
  }

  static DateTime _addMonths(DateTime d, int months, int day) {
    final y = d.year + (d.month - 1 + months) ~/ 12;
    final m = (d.month - 1 + months) % 12 + 1;
    final lastDay = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, day > lastDay ? lastDay : day);
  }
}

/// Iconos disponibles para categorías. Se guardan por clave para que
/// el árbol de iconos se pueda optimizar en compilación.
const Map<String, IconData> categoryIcons = {
  'trabajo': Icons.work_outline,
  'freelance': Icons.laptop_mac,
  'ventas': Icons.storefront_outlined,
  'regalo': Icons.card_giftcard,
  'inversion': Icons.trending_up,
  'ahorro': Icons.savings_outlined,
  'comida': Icons.restaurant_outlined,
  'mercado': Icons.shopping_cart_outlined,
  'transporte': Icons.directions_bus_outlined,
  'gasolina': Icons.local_gas_station_outlined,
  'casa': Icons.home_outlined,
  'servicios': Icons.bolt_outlined,
  'internet': Icons.wifi,
  'telefono': Icons.smartphone,
  'salud': Icons.local_hospital_outlined,
  'educacion': Icons.school_outlined,
  'ocio': Icons.sports_esports_outlined,
  'ropa': Icons.checkroom_outlined,
  'viaje': Icons.flight_outlined,
  'mascota': Icons.pets_outlined,
  'deporte': Icons.fitness_center,
  'belleza': Icons.spa_outlined,
  'deuda': Icons.credit_card,
  'familia': Icons.family_restroom,
  'otro': Icons.category_outlined,
};

IconData iconFor(String key) => categoryIcons[key] ?? Icons.category_outlined;

class Category {
  final int? id;
  final String name;
  final TxType type;
  final String icon;
  final int color;

  const Category({
    this.id,
    required this.name,
    required this.type,
    required this.icon,
    required this.color,
  });

  Color get colorValue => Color(color);
  IconData get iconData => iconFor(icon);

  Category copyWith({String? name, String? icon, int? color}) => Category(
        id: id,
        name: name ?? this.name,
        type: type,
        icon: icon ?? this.icon,
        color: color ?? this.color,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'type': type.name,
        'icon': icon,
        'color': color,
      };

  factory Category.fromMap(Map<String, Object?> m) => Category(
        id: m['id'] as int,
        name: m['name'] as String,
        type: TxType.values.byName(m['type'] as String),
        icon: m['icon'] as String,
        color: m['color'] as int,
      );
}

/// Un movimiento (ingreso o gasto). Si [repeat] != never es la plantilla
/// de una serie; sus ocurrencias generadas llevan [parentId].
class Movement {
  final int? id;
  final TxType type;
  final int amountCents;
  final Currency currency;

  /// Cuenta de la que sale (gasto) o a la que entra (ingreso).
  final int? accountId;
  final int? categoryId;
  final String label;
  final String note;
  final DateTime date;
  final DateTime createdAt;
  final Repeat repeat;
  final DateTime? repeatEnd;
  final int? parentId;
  final DateTime? lastGenerated;

  const Movement({
    this.id,
    required this.type,
    required this.amountCents,
    this.currency = Currency.cup,
    this.accountId,
    required this.categoryId,
    required this.label,
    this.note = '',
    required this.date,
    required this.createdAt,
    this.repeat = Repeat.never,
    this.repeatEnd,
    this.parentId,
    this.lastGenerated,
  });

  bool get isRecurring => repeat != Repeat.never;
  int get signedCents => type == TxType.ingreso ? amountCents : -amountCents;

  Movement copyWith({
    int? id,
    TxType? type,
    int? amountCents,
    Currency? currency,
    int? accountId,
    int? categoryId,
    String? label,
    String? note,
    DateTime? date,
    Repeat? repeat,
    DateTime? repeatEnd,
    bool clearRepeatEnd = false,
    int? parentId,
    DateTime? lastGenerated,
  }) =>
      Movement(
        id: id ?? this.id,
        type: type ?? this.type,
        amountCents: amountCents ?? this.amountCents,
        currency: currency ?? this.currency,
        accountId: accountId ?? this.accountId,
        categoryId: categoryId ?? this.categoryId,
        label: label ?? this.label,
        note: note ?? this.note,
        date: date ?? this.date,
        createdAt: createdAt,
        repeat: repeat ?? this.repeat,
        repeatEnd: clearRepeatEnd ? null : (repeatEnd ?? this.repeatEnd),
        parentId: parentId ?? this.parentId,
        lastGenerated: lastGenerated ?? this.lastGenerated,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'type': type.name,
        'amount_cents': amountCents,
        'currency': currency.name,
        'account_id': accountId,
        'category_id': categoryId,
        'label': label,
        'note': note,
        'date': date.millisecondsSinceEpoch,
        'created_at': createdAt.millisecondsSinceEpoch,
        'repeat': repeat.name,
        'repeat_end': repeatEnd?.millisecondsSinceEpoch,
        'parent_id': parentId,
        'last_generated': lastGenerated?.millisecondsSinceEpoch,
      };

  static DateTime? _d(Object? v) => v == null ? null : DateTime.fromMillisecondsSinceEpoch(v as int);

  factory Movement.fromMap(Map<String, Object?> m) => Movement(
        id: m['id'] as int,
        type: TxType.values.byName(m['type'] as String),
        amountCents: m['amount_cents'] as int,
        currency: Currency.fromName(m['currency'] as String?),
        accountId: m['account_id'] as int?,
        categoryId: m['category_id'] as int?,
        label: (m['label'] as String?) ?? '',
        note: (m['note'] as String?) ?? '',
        date: _d(m['date'])!,
        createdAt: _d(m['created_at'])!,
        repeat: Repeat.values.byName((m['repeat'] as String?) ?? 'never'),
        repeatEnd: _d(m['repeat_end']),
        parentId: m['parent_id'] as int?,
        lastGenerated: _d(m['last_generated']),
      );
}

/// Bancos con los que se puede guardar una tarjeta.
const cardBanks = ['BANMET', 'BPA', 'BANDEC', 'Otro'];

/// Tarjeta bancaria guardada: número, datos y QR (todo local).
class BankCard {
  final int? id;
  final String alias;
  final String bank;
  final String number;
  final String phone;
  final int color;

  /// Imagen del QR (p. ej. captura del QR de Transfermóvil), o null.
  final Uint8List? qr;
  final DateTime createdAt;

  const BankCard({
    this.id,
    required this.alias,
    required this.bank,
    required this.number,
    this.phone = '',
    required this.color,
    this.qr,
    required this.createdAt,
  });

  Color get colorValue => Color(color);

  /// "9200 1234 5678 9012"
  String get formattedNumber => number.replaceAllMapped(RegExp(r'.{1,4}'), (m) => '${m[0]} ').trim();

  /// "•••• 9012"
  String get maskedNumber => number.length < 4 ? number : '•••• ${number.substring(number.length - 4)}';

  BankCard copyWith({String? alias, String? bank, String? number, String? phone, int? color, Uint8List? qr, bool clearQr = false}) =>
      BankCard(
        id: id,
        alias: alias ?? this.alias,
        bank: bank ?? this.bank,
        number: number ?? this.number,
        phone: phone ?? this.phone,
        color: color ?? this.color,
        qr: clearQr ? null : (qr ?? this.qr),
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'alias': alias,
        'bank': bank,
        'number': number,
        'phone': phone,
        'color': color,
        'qr': qr,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory BankCard.fromMap(Map<String, Object?> m) => BankCard(
        id: m['id'] as int,
        alias: m['alias'] as String,
        bank: m['bank'] as String,
        number: m['number'] as String,
        phone: (m['phone'] as String?) ?? '',
        color: m['color'] as int,
        qr: m['qr'] as Uint8List?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}

/// Iconos para las cuentas (se guardan por clave).
const accountIcons = <String, IconData>{
  'efectivo': Icons.payments_outlined,
  'banco': Icons.account_balance_outlined,
  'online': Icons.language_rounded,
  'ahorro': Icons.savings_outlined,
  'tarjeta': Icons.credit_card_rounded,
  'billetera': Icons.account_balance_wallet_outlined,
};

/// Cuenta donde se guarda dinero (efectivo en USD, PayPal, tarjeta…).
/// Su saldo = saldo inicial + ingresos − gastos ± transferencias.
class Account {
  final int? id;
  final String name;
  final Currency currency;

  /// Lo que había en la cuenta al empezar a usarla en la app.
  final int initialCents;
  final String icon;
  final int color;
  final DateTime createdAt;

  const Account({
    this.id,
    required this.name,
    required this.currency,
    this.initialCents = 0,
    this.icon = 'efectivo',
    required this.color,
    required this.createdAt,
  });

  Color get colorValue => Color(color);
  IconData get iconData => accountIcons[icon] ?? Icons.account_balance_wallet_outlined;

  Account copyWith({String? name, Currency? currency, int? initialCents, String? icon, int? color}) => Account(
        id: id,
        name: name ?? this.name,
        currency: currency ?? this.currency,
        initialCents: initialCents ?? this.initialCents,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'currency': currency.name,
        'initial_cents': initialCents,
        'icon': icon,
        'color': color,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory Account.fromMap(Map<String, Object?> m) => Account(
        id: m['id'] as int,
        name: m['name'] as String,
        currency: Currency.fromName(m['currency'] as String?),
        initialCents: m['initial_cents'] as int,
        icon: (m['icon'] as String?) ?? 'efectivo',
        color: m['color'] as int,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}

/// Dinero que se pasa de una cuenta a otra. No es ingreso ni gasto.
/// Si las monedas son distintas (USD → CUP), sale [amountFrom] y llega [amountTo].
class Transfer {
  final int? id;
  final int fromAccountId;
  final int toAccountId;
  final int amountFrom;
  final int amountTo;
  final DateTime date;
  final String note;
  final DateTime createdAt;

  const Transfer({
    this.id,
    required this.fromAccountId,
    required this.toAccountId,
    required this.amountFrom,
    required this.amountTo,
    required this.date,
    this.note = '',
    required this.createdAt,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'from_account': fromAccountId,
        'to_account': toAccountId,
        'amount_from': amountFrom,
        'amount_to': amountTo,
        'date': date.millisecondsSinceEpoch,
        'note': note,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory Transfer.fromMap(Map<String, Object?> m) => Transfer(
        id: m['id'] as int,
        fromAccountId: m['from_account'] as int,
        toAccountId: m['to_account'] as int,
        amountFrom: m['amount_from'] as int,
        amountTo: m['amount_to'] as int,
        date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
        note: (m['note'] as String?) ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}

/// Préstamos y fiados: lo que me deben o lo que debo yo.
enum LoanKind {
  meDeben,
  debo;

  static LoanKind fromName(String? v) => v == 'debo' ? debo : meDeben;
}

class Loan {
  final int? id;
  final LoanKind kind;
  final String person;

  /// Teléfono para el recordatorio por WhatsApp (puede ir vacío).
  final String phone;
  final int amountCents;

  /// Lo que ya se ha devuelto (abonos).
  final int paidCents;
  final Currency currency;
  final DateTime date;
  final DateTime? dueDate;
  final String note;
  final DateTime createdAt;

  const Loan({
    this.id,
    required this.kind,
    required this.person,
    this.phone = '',
    required this.amountCents,
    this.paidCents = 0,
    required this.currency,
    required this.date,
    this.dueDate,
    this.note = '',
    required this.createdAt,
  });

  int get pendingCents => (amountCents - paidCents).clamp(0, amountCents);
  bool get settled => paidCents >= amountCents;

  Loan copyWith({int? id, int? paidCents}) => Loan(
        id: id ?? this.id,
        kind: kind,
        person: person,
        phone: phone,
        amountCents: amountCents,
        paidCents: paidCents ?? this.paidCents,
        currency: currency,
        date: date,
        dueDate: dueDate,
        note: note,
        createdAt: createdAt,
      );

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'kind': kind.name,
        'person': person,
        'phone': phone,
        'amount_cents': amountCents,
        'paid_cents': paidCents,
        'currency': currency.name,
        'date': date.millisecondsSinceEpoch,
        'due_date': dueDate?.millisecondsSinceEpoch,
        'note': note,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory Loan.fromMap(Map<String, Object?> m) => Loan(
        id: m['id'] as int,
        kind: LoanKind.fromName(m['kind'] as String?),
        person: m['person'] as String,
        phone: (m['phone'] as String?) ?? '',
        amountCents: m['amount_cents'] as int,
        paidCents: (m['paid_cents'] as int?) ?? 0,
        currency: Currency.fromName(m['currency'] as String?),
        date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
        dueDate: m['due_date'] == null ? null : DateTime.fromMillisecondsSinceEpoch(m['due_date'] as int),
        note: (m['note'] as String?) ?? '',
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
      );
}

/// Producto de una lista de compras. Está comprado cuando tiene precio.
class ShoppingItem {
  final int? id;
  final int listId;
  final String name;

  /// Lo que costó; null mientras no se ha comprado.
  final int? priceCents;

  /// Último precio conocido, solo como referencia.
  final int? lastPriceCents;

  const ShoppingItem({this.id, required this.listId, required this.name, this.priceCents, this.lastPriceCents});

  bool get bought => priceCents != null;

  /// Marca como comprado, o como pendiente con null (recuerda el precio que tenía).
  ShoppingItem withPrice(int? cents) => ShoppingItem(
        id: id,
        listId: listId,
        name: name,
        priceCents: cents,
        lastPriceCents: cents == null ? (priceCents ?? lastPriceCents) : lastPriceCents,
      );

  ShoppingItem renamed(String name) => ShoppingItem(
      id: id, listId: listId, name: name, priceCents: priceCents, lastPriceCents: lastPriceCents);

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'list_id': listId,
        'name': name,
        'price_cents': priceCents,
        'last_price_cents': lastPriceCents,
      };

  factory ShoppingItem.fromMap(Map<String, Object?> m) => ShoppingItem(
        id: m['id'] as int,
        listId: m['list_id'] as int,
        name: m['name'] as String,
        priceCents: m['price_cents'] as int?,
        lastPriceCents: m['last_price_cents'] as int?,
      );
}

/// Lista de compras pagada desde una cuenta. Lo comprado se registra como
/// un solo gasto ([movementId]) cuyo monto es la suma de los precios.
class ShoppingList {
  final int? id;
  final String name;
  final int accountId;
  final int? movementId;
  final DateTime createdAt;
  final List<ShoppingItem> items;

  const ShoppingList({
    this.id,
    required this.name,
    required this.accountId,
    this.movementId,
    required this.createdAt,
    this.items = const [],
  });

  int get spentCents => items.fold(0, (sum, i) => sum + (i.priceCents ?? 0));
  int get boughtCount => items.where((i) => i.bought).length;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'name': name,
        'account_id': accountId,
        'movement_id': movementId,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory ShoppingList.fromMap(Map<String, Object?> m, List<ShoppingItem> items) => ShoppingList(
        id: m['id'] as int,
        name: m['name'] as String,
        accountId: m['account_id'] as int,
        movementId: m['movement_id'] as int?,
        createdAt: DateTime.fromMillisecondsSinceEpoch(m['created_at'] as int),
        items: items,
      );
}
