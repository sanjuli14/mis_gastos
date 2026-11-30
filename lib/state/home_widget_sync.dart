import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

import '../core/format.dart';
import '../data/models.dart';
import 'app_state.dart';

/// Datos que la app deja para el widget de la pantalla de inicio (Android).
/// El widget nativo (MisBalasWidgetProvider) los lee y los dibuja.
class WidgetSummary {
  const WidgetSummary({
    required this.monthKey,
    required this.monthLabel,
    required this.currency,
    required this.ingresos,
    required this.gastos,
    required this.balance,
    required this.balanceNegative,
    required this.fixedText,
  });

  /// "2026-11": el widget lo compara con el mes actual para no mostrar datos viejos.
  final String monthKey;
  final String monthLabel;
  final String currency;
  final String ingresos;
  final String gastos;
  final String balance;
  final bool balanceNegative;

  /// "2 gastos fijos pendientes", "Gastos fijos al día" o "" si no hay.
  final String fixedText;

  /// Resumen del mes actual en la moneda principal.
  factory WidgetSummary.from(AppState s) {
    final n = s.now;
    final c = s.currency;
    final t = s.monthTotalsIn(c, n.year, n.month);
    final fixed = s.fixedExpensesIn(c);
    final pending = fixed.where((f) => !s.registeredThisMonth(f)).length;
    final fixedText = switch ((fixed.length, pending)) {
      (0, _) => '',
      (_, 0) => 'Gastos fijos al día',
      (_, 1) => '1 gasto fijo pendiente',
      (_, final p) => '$p gastos fijos pendientes',
    };
    final month = monthLong(n.year, n.month).split(' ').first;
    return WidgetSummary(
      monthKey: '${n.year}-${n.month.toString().padLeft(2, '0')}',
      monthLabel: month,
      currency: c.label,
      ingresos: s.hideAmounts ? hiddenAmount : formatAmount(t.ingresos),
      gastos: s.hideAmounts ? hiddenAmount : formatAmount(t.gastos),
      balance: s.hideAmounts ? hiddenAmount : '${t.balance > 0 ? '+' : ''}${formatAmount(t.balance)}',
      balanceNegative: t.balance < 0,
      fixedText: fixedText,
    );
  }

  Map<String, Object> toMap() => {
        'w_month_key': monthKey,
        'w_month': monthLabel,
        'w_currency': currency,
        'w_ingresos': ingresos,
        'w_gastos': gastos,
        'w_balance': balance,
        'w_balance_neg': balanceNegative,
        'w_fijos': fixedText,
      };
}

/// Mantiene el widget al día: cada cambio de datos se envía (agrupado) al widget.
class HomeWidgetSync {
  HomeWidgetSync._();

  static const _provider = 'com.example.mis_balas.MisBalasWidgetProvider';

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Timer? _debounce;
  static Map<String, Object>? _lastSent;

  /// Escucha los cambios del estado y actualiza el widget.
  static void attach(AppState state) {
    if (!supported) return;
    state.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 400), () => push(state));
    });
    push(state);
  }

  static Future<void> push(AppState state) async {
    if (!supported || !state.loaded) return;
    final data = WidgetSummary.from(state).toMap();
    // Cambiar la moneda que se ve no altera el widget: no hace falta redibujarlo.
    if (mapEquals(data, _lastSent)) return;
    try {
      for (final e in data.entries) {
        await HomeWidget.saveWidgetData<Object>(e.key, e.value);
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
      _lastSent = data;
    } catch (e) {
      debugPrint('No se pudo actualizar el widget: $e');
    }
  }
}

/// Acción pedida desde el widget (o null si el enlace no es del widget).
TxType? widgetAddType(Uri? uri) {
  if (uri == null || uri.scheme != 'misbalas' || uri.host != 'nuevo') return null;
  return switch (uri.queryParameters['tipo']) {
    'ingreso' => TxType.ingreso,
    'gasto' => TxType.gasto,
    _ => null,
  };
}
