import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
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
    required this.code,
    required this.currency,
    required this.ingresos,
    required this.gastos,
    required this.balance,
    required this.balanceNegative,
    required this.spentPercent,
    required this.hidden,
    required this.fixedText,
  });

  /// "2026-11": el widget lo compara con el mes actual para no mostrar datos viejos.
  final String monthKey;
  final String monthLabel;

  /// Nombre interno de la moneda ("cup"): con él el widget recuerda la elegida.
  final String code;

  /// Nombre corto para mostrar ("CUP", "TRANSF.").
  final String currency;
  final String ingresos;
  final String gastos;
  final String balance;
  final bool balanceNegative;

  /// Parte de lo ingresado que ya se gastó (0–100 o más), o -1 si no hubo ingresos.
  final int spentPercent;

  /// Modo privado: el widget no muestra montos ni la barra de progreso.
  final bool hidden;

  /// "2 gastos fijos pendientes", "Gastos fijos al día" o "" si no hay.
  final String fixedText;

  /// Resumen del mes actual en la moneda principal.
  factory WidgetSummary.from(AppState s) => WidgetSummary.of(s, s.currency);

  /// Monedas que el widget deja elegir: la principal primero y luego las que tienen datos.
  static List<Currency> currenciesOf(AppState s) => [
        s.currency,
        ...Currency.values.where((c) => c != s.currency && s.usedCurrencies.contains(c)),
      ];

  /// Resumen del mes actual en la moneda [c].
  factory WidgetSummary.of(AppState s, Currency c) {
    final n = s.now;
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
      code: c.name,
      currency: c.short,
      ingresos: s.hideAmounts ? hiddenAmount : formatAmount(t.ingresos),
      gastos: s.hideAmounts ? hiddenAmount : formatAmount(t.gastos),
      balance: s.hideAmounts ? hiddenAmount : '${t.balance > 0 ? '+' : ''}${formatAmount(t.balance)}',
      balanceNegative: t.balance < 0,
      spentPercent: t.ingresos > 0 ? (t.gastos * 100 / t.ingresos).round() : -1,
      hidden: s.hideAmounts,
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
        'w_spent_pct': spentPercent,
        'w_hidden': hidden,
        'w_fijos': fixedText,
      };

  /// Lo que cambia de una moneda a otra (va en la lista "w_currencies").
  Map<String, Object> toCurrencyMap() => {
        'code': code,
        'label': currency,
        'ingresos': ingresos,
        'gastos': gastos,
        'balance': balance,
        'neg': balanceNegative,
        'pct': spentPercent,
        'fijos': fixedText,
      };

  /// Todo lo que se guarda para el widget: la moneda principal en claves
  /// sueltas (por compatibilidad) y todas las monedas en "w_currencies" (JSON),
  /// para que el widget cambie de moneda sin abrir la app.
  static Map<String, Object> widgetData(AppState s) => {
        ...WidgetSummary.from(s).toMap(),
        'w_currencies': jsonEncode([for (final c in currenciesOf(s)) WidgetSummary.of(s, c).toCurrencyMap()]),
      };
}

/// Mantiene el widget al día: cada cambio de datos se envía (agrupado) al widget.
class HomeWidgetSync {
  HomeWidgetSync._();

  static const _provider = 'com.example.mis_balas.MisBalasWidgetProvider';

  /// Canal nativo que redibuja el widget al momento (MainActivity).
  static const _channel = MethodChannel('mis_balas/widget');

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Timer? _debounce;
  static Map<String, Object>? _lastSent;
  static AppState? _state;

  /// Escucha los cambios del estado y actualiza el widget.
  static void attach(AppState state) {
    if (!supported) return;
    _state = state;
    state.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 400), () => push(state));
    });
    push(state, force: true);
  }

  /// Envía ya lo pendiente, aunque no haya cambiado nada. Se llama al salir de
  /// la app (para que el widget quede al día antes de que Android la congele)
  /// y al volver a ella.
  static Future<void> flush() async {
    final state = _state;
    if (state == null) return;
    _debounce?.cancel();
    await push(state, force: true);
  }

  static Future<void> push(AppState state, {bool force = false}) async {
    if (!supported || !state.loaded) return;
    try {
      final data = WidgetSummary.widgetData(state);
      // Cambiar la moneda que se ve no altera el widget: no hace falta redibujarlo.
      if (!force && mapEquals(data, _lastSent)) return;
      for (final e in {...data, 'w_updated_ms': state.now.millisecondsSinceEpoch}.entries) {
        await HomeWidget.saveWidgetData<Object>(e.key, e.value);
      }
      await _redraw();
      _lastSent = data;
    } catch (e, st) {
      debugPrint('No se pudo actualizar el widget: $e\n$st');
    }
  }

  /// Redibuja directamente; si el canal nativo falla, usa el broadcast del plugin.
  static Future<void> _redraw() async {
    try {
      await _channel.invokeMethod<int>('refresh');
    } catch (e) {
      debugPrint('Widget: redibujo directo falló ($e), se usa el broadcast');
      await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
    }
  }
}

/// Moneda que se veía en el widget al tocar un botón (o null).
Currency? widgetCurrency(Uri? uri) {
  final name = uri?.queryParameters['moneda'];
  if (name == null || !Currency.values.any((c) => c.name == name)) return null;
  return Currency.fromName(name);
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
