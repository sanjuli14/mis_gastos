import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';

/// Íconos alternativos de la app (solo Android): cada uno es un alias del
/// lanzador declarado en el manifiesto.
enum AppIcon {
  // Los alias (nombres en el manifiesto) se conservan para no perder el ícono
  // elegido al actualizar; solo cambian el nombre visible y el color.
  clasico('Clasico', 'Original', Color(0xFFFFFFFF)),
  crema('Crema', 'Durazno', Color(0xFFFAC7B0)),
  cafe('Cafe', 'Sandía', Color(0xFFE46756)),
  menta('Menta', 'Melocotón', Color(0xFFF0AF9A)),
  verde('Verde', 'Cacao', Color(0xFF582622));

  const AppIcon(this.alias, this.label, this.background);
  final String alias;
  final String label;
  final Color background;

  static const _channel = MethodChannel('mis_balas/icon');

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<AppIcon> current() async {
    if (!supported) return clasico;
    try {
      final name = await _channel.invokeMethod<String>('current');
      return values.firstWhere((i) => i.alias == name, orElse: () => clasico);
    } catch (_) {
      return clasico;
    }
  }

  Future<bool> apply() async {
    if (!supported) return false;
    try {
      return await _channel.invokeMethod<bool>('set', {'name': alias}) ?? false;
    } catch (_) {
      return false;
    }
  }
}
