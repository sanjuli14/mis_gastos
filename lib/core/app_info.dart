/// Datos públicos de la app, usados en la tarjeta para compartir.
class AppInfo {
  AppInfo._();

  static const name = 'Mis Balas';
  static const version = '1.1.2';
  static const tagline = 'Tu dinero claro, sin internet';

  /// Repositorio del proyecto ("usuario/repo"): de aquí salen las
  /// releases que consulta la sección Actualizaciones.
  static const repoSlug = 'sanjuli14/mis_gastos';
  static const repoUrl = 'https://github.com/$repoSlug';

  /// Página de la última versión publicada (la crea el workflow de deploy),
  /// con los APK para descargar. Es el enlace que se comparte.
  static const downloadUrl = '$repoUrl/releases/latest';

  /// Descarga directa del APK de 64 bits de la última versión.
  static const directApkUrl = '$repoUrl/releases/latest/download/mis-balas.apk';

  static bool get hasRepoUrl => repoUrl.isNotEmpty;

  /// Funciones que se destacan en la tarjeta y en el texto compartido.
  static const features = <(String, String)>[
    ('Ingresos y gastos al instante', 'Anota en segundos con teclado propio y categorías.'),
    ('Gráficos claros', 'Comparación mensual, desglose por categoría y balance.'),
    ('Pagos que se repiten solos', 'Sueldo, alquiler o servicios se registran cada mes.'),
    ('Banca móvil y ETECSA', 'BANMET por USSD y tu saldo de Cubacel desde la app.'),
    ('100 % local y privada', 'Sin internet ni cuentas: tus datos quedan en tu teléfono.'),
  ];

  static String get shareText {
    final b = StringBuffer()
      ..writeln('$name — $tagline.')
      ..writeln()
      ..writeln('Controla tus ingresos y gastos desde el teléfono:');
    for (final (t, _) in features) {
      b.writeln('• $t');
    }
    if (hasRepoUrl) {
      b
        ..writeln()
        ..writeln('Descárgala gratis: $downloadUrl')
        ..writeln('Descarga directa (APK): $directApkUrl');
    }
    return b.toString().trim();
  }
}
