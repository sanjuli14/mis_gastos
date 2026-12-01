import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/format.dart';
import '../../core/theme.dart';
import '../../state/app_state.dart';
import 'common.dart';

const _ussd = MethodChannel('mis_balas/ussd');

/// Consultas de un solo paso que se leen solas (sin abrir la ventana del USSD).
const _queries = <(String, String, IconData)>[
  ('Saldo', '*222#', Icons.account_balance_wallet_outlined),
  ('Paquete de datos', '*222*328#', Icons.data_usage_rounded),
  ('Bonos', '*222*266#', Icons.card_giftcard_rounded),
];

/// Si la última lectura tiene más de esto, se vuelve a leer al abrir la pantalla.
const _maxAge = Duration(minutes: 30);

/// Una sola lectura a la vez, aunque la pestaña se cierre y se cree de nuevo
/// mientras lee: la red no atiende dos USSD a la vez.
bool _queryRunning = false;

/// Tarjeta que lee el saldo, los datos y los bonos de Cubacel con
/// `sendUssdRequest` (Android 8+) y guarda la última respuesta. Fuera de
/// Android muestra un aviso, porque la lectura necesita la SIM.
class EtecsaBalanceCard extends StatefulWidget {
  const EtecsaBalanceCard({super.key});

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  State<EtecsaBalanceCard> createState() => _EtecsaBalanceCardState();
}

class _EtecsaBalanceCardState extends State<EtecsaBalanceCard> {
  final _texts = <String, String>{};
  DateTime? _at;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (EtecsaBalanceCard.supported) _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    for (final q in _queries) {
      final t = prefs.getString('etecsa_${q.$2}');
      if (t != null) _texts[q.$2] = t;
    }
    final ms = prefs.getInt('etecsa_at');
    _at = ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
    if (!mounted) return;
    setState(() {});
    // Solo se lee sola si ya se dio el permiso: el diálogo no aparece sin tocar nada.
    final stale = _at == null || DateTime.now().difference(_at!) > _maxAge;
    if (stale && await _hasPermission() && mounted) _refresh();
  }

  Future<bool> _hasPermission() async {
    try {
      return await _ussd.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _refresh() async {
    if (_queryRunning) return;
    _queryRunning = true;
    setState(() {
      _loading = true;
      _error = null;
    });
    var anyOk = false;
    String? error;
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final q in _queries) {
        Map<dynamic, dynamic>? r;
        try {
          r = await _ussd.invokeMethod<Map<dynamic, dynamic>>('query', {'code': q.$2});
        } catch (_) {
          r = {'status': 'error'};
        }
        final status = r?['status'] as String? ?? 'error';
        if (status == 'ok') {
          final text = _clean(r?['text'] as String? ?? '');
          _texts[q.$2] = text;
          await prefs.setString('etecsa_${q.$2}', text);
          anyOk = true;
        } else {
          error ??= _message(status);
          // Sin permiso o sin soporte no tiene sentido seguir con las demás.
          if (status == 'denied' || status == 'unsupported') break;
        }
        if (mounted) setState(() {});
      }
      if (anyOk) {
        _at = DateTime.now();
        await prefs.setInt('etecsa_at', _at!.millisecondsSinceEpoch);
      }
    } finally {
      _queryRunning = false;
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      // Si solo fallaron algunas, se avisa: esas siguen con la lectura anterior.
      _error = error == null ? null : (anyOk ? 'Algunos datos no se actualizaron. $error' : error);
    });
  }

  static String _message(String status) => switch (status) {
    'denied' => 'Hace falta el permiso de llamadas para leer el saldo.',
    'unsupported' => 'Tu versión de Android no permite leer el USSD (hace falta Android 8 o más).',
    'timeout' => 'La red no respondió. Prueba de nuevo en un momento.',
    'failed' => 'La red rechazó la consulta. Revisa que haya cobertura y la SIM de Cubacel.',
    _ => 'No se pudo leer el saldo en este teléfono.',
  };

  static String _clean(String t) => t.replaceAll(RegExp(r'[ \t]+'), ' ').replaceAll(RegExp(r'\n\s*\n+'), '\n').trim();

  /// Saca el saldo principal de la respuesta de *222#, p. ej. "Saldo: 125.50 CUP".
  static String? _mainBalance(String? t) {
    if (t == null) return null;
    final m = RegExp(r'[Ss]aldo[^\d]{0,20}(\d+(?:[.,]\d+)?)\s*(CUP|CUC|\$)?').firstMatch(t);
    if (m == null) return null;
    return '${m.group(1)} ${m.group(2) ?? 'CUP'}'.trim();
  }

  String _ago() {
    final d = DateTime.now().difference(_at!);
    if (d.inMinutes < 1) return 'ahora mismo';
    if (d.inMinutes < 60) return 'hace ${d.inMinutes} min';
    if (d.inHours < 24) return 'hace ${d.inHours} h';
    return 'hace ${d.inDays} d';
  }

  @override
  Widget build(BuildContext context) {
    if (!EtecsaBalanceCard.supported) {
      return ChartCard(
        title: 'Mi saldo Cubacel',
        subtitle: 'Solo en la app de Android',
        child: Text(
          'La lectura automática del saldo usa la SIM del teléfono, así que aquí no funciona. '
          'Abajo tienes los códigos para copiarlos y marcarlos desde tu móvil.',
          style: TextStyle(fontSize: 12.5, color: AppColors.tenue),
        ),
      );
    }
    final hide = context.select<AppState, bool>((s) => s.hideAmounts);
    final main = _mainBalance(_texts['*222#']);
    return ChartCard(
      title: 'Mi saldo Cubacel',
      subtitle: _loading
          ? 'Leyendo…'
          : _at == null
          ? 'Toca actualizar para leerlo'
          : 'Actualizado ${_ago()}',
      trailing: _loading
          ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))
          : IconButton(
              tooltip: 'Actualizar',
              onPressed: _refresh,
              icon: Icon(Icons.refresh_rounded, color: AppColors.accion),
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (main != null) ...[
            Text(hide ? hiddenAmount : main, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
          ],
          for (final q in _queries)
            if (_texts[q.$2] != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(q.$3, size: 18, color: AppColors.accion),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(q.$1, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          Text(
                            hide ? hiddenAmount : _texts[q.$2]!,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.35,
                              color: AppColors.carbon.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(_error!, style: TextStyle(fontSize: 12, color: AppColors.peligro)),
            ),
          if (_texts.isEmpty && _error == null && !_loading)
            Text(
              'Lee tu saldo, datos y bonos sin salir de la app. La primera vez se pide el permiso de llamadas.',
              style: TextStyle(fontSize: 12, color: AppColors.tenue),
            ),
        ],
      ),
    );
  }
}
