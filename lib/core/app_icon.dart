import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';

/// Íconos alternativos de la app (solo Android): cada uno es un alias del
/// lanzador declarado en el manifiesto.
enum AppIcon {
  clasico('Clasico', 'Original', Color(0xFF000000)),
  crema('Crema', 'Crema', Color(0xFFF8F6EB)),
  cafe('Cafe', 'Café', Color(0xFF755B3C)),
  menta('Menta', 'Menta', Color(0xFFB0E8CA)),
  verde('Verde', 'Verde', Color(0xFF62AE83));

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
