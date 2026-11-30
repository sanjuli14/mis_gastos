import 'package:flutter/material.dart';

/// Fuente incluida en la app (Outfit, OFL). No se descarga de internet.
const appFont = 'Outfit';

/// Logo de la app (bolsa de dinero, sobre negro) y la versión recortada sin fondo.
const appLogo = 'assets/logo.png';
const appLogoClear = 'assets/logo_recortado.png';

/// Temas de color: cada uno cambia el color de las cabeceras, la selección y
/// los botones. "Balas" es el principal: café tostado con botones negros.
enum AppTheme {
  balas('Balas', Color(0xFF755B3C)),
  anil('Añil', Color(0xFF463AF9)),
  morado('Morado', Color(0xFF603F8B)),
  verde('Verde', Color(0xFF2E7D5B)),
  turquesa('Turquesa', Color(0xFF00838F));

  const AppTheme(this.label, this.color);
  final String label;

  /// Color de las cabeceras (y de la muestra en Apariencia).
  final Color color;

  static AppTheme fromName(String? v) => values.firstWhere((t) => t.name == v, orElse: () => balas);
}

/// Paleta de Mis Balas: base neutra (blancos, beige y grises) para fondos,
/// cabeceras y texto, más una paleta de acento para gráficos, categorías y botones.
///
/// Los roles no son constantes: cambian con el tema y el modo apagón
/// ([apply]). Tras cambiarlos se redibuja toda la app.
class AppColors {
  AppColors._();

  // Base neutra
  static const blanco = Color(0xFFFFFFFF);
  static const beige = Color(0xFFDBD8CD);
  static const piedra = Color(0xFFA09F98);
  static const arena = Color(0xFFBFBFB6);
  static const niebla = Color(0xFFACACAC);
  static const pizarra = Color(0xFF6A6E74);

  // Paleta principal (la del logo)
  static const negro = Color(0xFF000000); // --color-1
  static const tostado = Color(0xFF755B3C); // café tostado (cabeceras)
  static const cuero = Color(0xFFA07C5D); // --color-3
  static const menta = Color(0xFFB0E8CA); // --color-4
  static const crudo = Color(0xFFF8F6EB); // --color-5
  static const canela = Color(0xFFDCA96B); // --color-6
  static const billete = Color(0xFF62AE83); // --color-7

  // Acentos
  static const naranja = Color(0xFFDF8D4B); // --color-1
  static const morado = Color(0xFF603F8B); // --color-2
  static const rojo = Color(0xFFC9323C); // --color-3
  static const mostaza = Color(0xFFDA890F); // --color-4
  static const crema = Color(0xFFD4C1B1); // --color-5
  static const lavanda = Color(0xFF524C78); // --color-6
  static const granate = Color(0xFFB30C11); // --color-7
  static const anil = Color(0xFF463AF9); // --color-8

  /// Tema y modo actuales.
  static AppTheme theme = AppTheme.balas;
  static bool apagon = false;

  // Texto (en modo apagón son claros)
  static Color grafito = const Color(0xFF575757);
  static Color carbon = const Color(0xFF3F3F3F);

  // Roles
  static Color primario = tostado; // cabeceras, hoja de añadir, éxito
  static Color sobrePrimario = crudo; // texto sobre el primario
  static Color accion = negro; // botones principales, botón "+", selección fuerte
  static Color sobreAccion = blanco;
  static Color seleccion = const Color(0xFFE6E4FE); // fondo suave de lo elegido

  static Color ingreso = billete;
  static Color ingresoClaro = const Color(0xFFC4C0FD);
  static Color ingresoTexto = const Color(0xFF3B8A5E);
  static Color gasto = canela;
  static Color gastoClaro = const Color(0xFFF3D3B8);
  static Color gastoTexto = rojo;

  static Color fondo = crudo;
  static Color superficie = blanco;
  static Color gris = const Color(0xFFEFEDE7);
  static Color tenue = pizarra;
  static Color borde = const Color(0xFFE4E2DA);
  static Color peligro = granate;

  /// Color de lo ahorrado (morado; más claro en modo apagón).
  static Color ahorro = morado;

  /// Relleno neutro fuerte (chips elegidos, globos de los gráficos) y su texto.
  static Color relleno = const Color(0xFF3F3F3F);
  static Color sobreRelleno = blanco;

  /// Brillo semitransparente sobre la cabecera (píldoras, botones).
  static Color realce(double alpha) =>
      apagon ? Colors.white.withValues(alpha: alpha * 0.16) : Colors.white.withValues(alpha: alpha);

  /// Fondo de los avisos (snackbar).
  static Color aviso = const Color(0xFF3F3F3F);

  /// Colores para gráficos y categorías (alternando cálidos y fríos).
  static const serie = <Color>[
    billete,
    tostado,
    cuero,
    Color(0xFF2F6B4C), // verde billete oscuro
    canela,
    Color(0xFF3F3F3F),
    menta,
    anil,
    rojo,
    morado,
  ];

  /// Si sobre [c] el texto debe ser blanco.
  static bool isDark(Color c) => c.computeLuminance() < 0.3;

  /// Aplica un tema de color y el modo apagón (oscuro, negro puro).
  static void apply(AppTheme t, {required bool dark}) {
    theme = t;
    apagon = dark;
    final balas = t == AppTheme.balas;
    if (!dark) {
      // Botones: negros en Balas; en los demás temas, su color algo más oscuro.
      final a = balas ? negro : Color.lerp(t.color, negro, 0.3)!;
      grafito = const Color(0xFF4A4740);
      carbon = const Color(0xFF1E1E1E);
      primario = t.color;
      sobrePrimario = crudo;
      accion = a;
      sobreAccion = blanco;
      seleccion = Color.alphaBlend(t.color.withValues(alpha: 0.16), blanco);
      ingreso = billete;
      ingresoClaro = menta;
      ingresoTexto = const Color(0xFF3B8A5E);
      gasto = canela;
      gastoClaro = const Color(0xFFF3DFC4);
      gastoTexto = const Color(0xFF8A6547);
      fondo = crudo;
      superficie = blanco;
      gris = const Color(0xFFEFECDF);
      tenue = const Color(0xFF6E6A60);
      borde = const Color(0xFFE6E1CF);
      peligro = granate;
      aviso = const Color(0xFF1E1E1E);
      relleno = const Color(0xFF1E1E1E);
      sobreRelleno = blanco;
      ahorro = balas ? negro : a;
    } else {
      // Negro puro: en pantallas OLED los píxeles negros no gastan batería.
      final claro = Color.lerp(t.color, blanco, balas ? 0.4 : 0.35)!;
      grafito = const Color(0xFFBDBDBD);
      carbon = const Color(0xFFECECEC);
      primario = const Color(0xFF111111);
      sobrePrimario = const Color(0xFFECECEC);
      accion = claro;
      sobreAccion = isDark(claro) ? blanco : negro;
      seleccion = Color.alphaBlend(claro.withValues(alpha: 0.22), negro);
      ingreso = billete;
      ingresoClaro = const Color(0xFF1F3A2B);
      ingresoTexto = const Color(0xFF8FD3AE);
      gasto = canela;
      gastoClaro = const Color(0xFF4A3322);
      gastoTexto = const Color(0xFFE8B98A);
      fondo = negro;
      superficie = const Color(0xFF111111);
      gris = const Color(0xFF1C1C1C);
      tenue = const Color(0xFF9A9A9A);
      borde = const Color(0xFF2A2A2A);
      peligro = const Color(0xFFFF6B6B);
      aviso = const Color(0xFF2A2A2A);
      relleno = const Color(0xFFE0E0E0);
      sobreRelleno = negro;
      ahorro = claro;
    }
  }
}

const _r = 10.0;

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.accion,
    brightness: AppColors.apagon ? Brightness.dark : Brightness.light,
    primary: AppColors.accion,
    onPrimary: AppColors.sobreAccion,
    secondary: AppColors.primario,
    onSecondary: AppColors.sobrePrimario,
    surface: AppColors.superficie,
    onSurface: AppColors.carbon,
    error: AppColors.peligro,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: AppColors.apagon ? Brightness.dark : Brightness.light,
    fontFamily: appFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.fondo,
  );

  const label = TextStyle(fontFamily: appFont, fontWeight: FontWeight.w700, fontSize: 15);

  return base.copyWith(
    // Transiciones suaves entre pantallas (deslizar con desvanecido).
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    textTheme: base.textTheme.apply(
      fontFamily: appFont,
      bodyColor: AppColors.carbon,
      displayColor: AppColors.carbon,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.primario,
      foregroundColor: AppColors.sobrePrimario,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: true,
      titleTextStyle: TextStyle(
        fontFamily: appFont,
        color: AppColors.sobrePrimario,
        fontSize: 16,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.superficie,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.accion,
        foregroundColor: AppColors.sobreAccion,
        disabledBackgroundColor: AppColors.gris,
        minimumSize: const Size(200, 48),
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_r)),
        textStyle: label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.carbon,
        side: BorderSide(color: AppColors.borde),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_r)),
        textStyle: label.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accion,
        textStyle: label.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.gris,
      hintStyle: TextStyle(color: AppColors.tenue),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(_r),
        borderSide: BorderSide.none,
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.gris,
      selectedColor: AppColors.seleccion,
      side: BorderSide.none,
      labelStyle: TextStyle(fontFamily: appFont, fontWeight: FontWeight.w600, color: AppColors.carbon),
      shape: StadiumBorder(),
      showCheckmark: false,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColors.superficie,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: AppColors.borde,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titleTextStyle: label.copyWith(fontSize: 18, color: AppColors.carbon),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.aviso,
      contentTextStyle: const TextStyle(fontFamily: appFont, color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_r)),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: AppColors.superficie,
      surfaceTintColor: Colors.transparent,
      headerBackgroundColor: AppColors.accion,
      headerForegroundColor: AppColors.sobreAccion,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        backgroundColor: AppColors.gris,
        foregroundColor: AppColors.tenue,
        selectedBackgroundColor: AppColors.accion,
        selectedForegroundColor: AppColors.sobreAccion,
        side: BorderSide.none,
        textStyle: const TextStyle(fontFamily: appFont, fontWeight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: AppColors.accion,
      foregroundColor: AppColors.sobreAccion,
      extendedTextStyle: label.copyWith(fontSize: 14),
    ),
    dividerTheme: DividerThemeData(color: AppColors.borde, space: 1),
  );
}
