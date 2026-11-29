import 'package:flutter/material.dart';

enum TxType {
  ingreso,
  gasto;

  String get label => this == TxType.ingreso ? 'Ingreso' : 'Gasto';
  String get plural => this == TxType.ingreso ? 'Ingresos' : 'Gastos';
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
