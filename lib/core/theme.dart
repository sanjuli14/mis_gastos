import 'package:flutter/material.dart';

/// Fuente incluida en la app (Outfit, OFL). No se descarga de internet.
const appFont = 'Outfit';

/// Logo de la app (el cerdito de Porket, sobre blanco) y la versión recortada sin fondo.
const appLogo = 'assets/logo.png';
const appLogoClear = 'assets/logo_recortado.png';

/// Temas de color: cada uno cambia el color de las cabeceras, la selección y
/// los botones. "Porket" es el principal: rosa sandía con botones cacao.
/// (El valor guardado sigue siendo `balas` para no perder la elección.)
enum AppTheme {
  balas('Porket', Color(0xFFE46756)),
  anil('Añil', Color(0xFF463AF9)),
  morado('Morado', Color(0xFF603F8B)),
  verde('Verde', Color(0xFF2E7D5B)),
  turquesa('Turquesa', Color(0xFF00838F));

  const AppTheme(this.label, this.color);
  final String label;

  /// Color de las cabeceras (y de la muestra en Apariencia).
  final Color color;

  /// El tema principal, Porket (guardado como `balas`).
  bool get isPorket => this == balas;

  static AppTheme fromName(String? v) => values.firstWhere((t) => t.name == v, orElse: () => balas);
}

/// Paleta de Porket: la del logo (rosas, salmón y cacao) sobre una base
/// blanca cálida, más una paleta de acento para gráficos y categorías.
///
/// Los roles no son constantes: cambian con el tema y el modo apagón
/// ([apply]). Tras cambiarlos se redibuja toda la app.
class AppColors {
  AppColors._();

  // Paleta principal (la del logo)
  static const blanco = Color(0xFFFFFFFF); // --color-1
  static const rosa = Color(0xFFE99881); // --color-2
  static const melocoton = Color(0xFFF0AF9A); // --color-3
  static const coral = Color(0xFFF5937B); // --color-4
  static const terracota = Color(0xFFCB7661); // --color-5
  static const durazno = Color(0xFFFAC7B0); // --color-6
  static const salmon = Color(0xFFEC7B68); // --color-7
  static const sandia = Color(0xFFE46756); // --color-8 (cabeceras)
  static const oxido = Color(0xFFA44631); // --color-9
  static const cacao = Color(0xFF582622); // --color-10 (botones)

  // Base
  static const negro = Color(0xFF000000);
  static const nube = Color(0xFFFFF6F2); // fondo: blanco con un toque durazno
  static const pizarra = Color(0xFF6A6E74);

  // Ingresos (verde: se distingue de los gastos rosados)
  static const billete = Color(0xFF62AE83);
  static const menta = Color(0xFFB0E8CA);

  // Acentos
  static const naranja = Color(0xFFDF8D4B);
  static const morado = Color(0xFF603F8B);
  static const rojo = Color(0xFFC9323C);
  static const mostaza = Color(0xFFDA890F);
  static const lavanda = Color(0xFF524C78);
  static const granate = Color(0xFFB30C11);
  static const anil = Color(0xFF463AF9);

  /// Tema y modo actuales.
  static AppTheme theme = AppTheme.balas;
  static bool apagon = false;

  // Texto (en modo apagón son claros)
  static Color grafito = const Color(0xFF575757);
  static Color carbon = const Color(0xFF3F3F3F);

  // Roles
  static Color primario = sandia; // cabeceras, hoja de añadir, éxito
  static Color sobrePrimario = blanco; // texto sobre el primario
  static Color accion = cacao; // botones principales, botón "+", selección fuerte
  static Color sobreAccion = blanco;
  static Color seleccion = const Color(0xFFE6E4FE); // fondo suave de lo elegido

  static Color ingreso = billete;
  static Color ingresoClaro = const Color(0xFFC4C0FD);
  static Color ingresoTexto = const Color(0xFF3B8A5E);
  static Color gasto = salmon;
  static Color gastoClaro = const Color(0xFFF3D3B8);
  static Color gastoTexto = rojo;

  static Color fondo = nube;
  static Color superficie = blanco;
  static Color gris = const Color(0xFFEFEDE7);
  static Color tenue = pizarra;
  static Color borde = const Color(0xFFE4E2DA);
  static Color peligro = granate;

  /// Color de lo ahorrado (cacao; más claro en modo apagón).
  static Color ahorro = cacao;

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
    sandia,
    billete,
    cacao,
    melocoton,
    Color(0xFF2F6B4C), // verde billete oscuro
    oxido,
    anil,
    durazno,
    morado,
    terracota,
  ];

  /// Si sobre [c] el texto debe ser blanco.
  static bool isDark(Color c) => c.computeLuminance() < 0.3;

  /// Aplica un tema de color y el modo apagón (oscuro, negro puro).
  static void apply(AppTheme t, {required bool dark}) {
    theme = t;
    apagon = dark;
    final porket = t.isPorket;
    if (!dark) {
      // Botones: cacao en Porket; en los demás temas, su color algo más oscuro.
      final a = porket ? cacao : Color.lerp(t.color, negro, 0.3)!;
      grafito = porket ? const Color(0xFF5A4440) : const Color(0xFF4A4740);
      carbon = porket ? const Color(0xFF2E1A18) : const Color(0xFF1E1E1E);
      primario = t.color;
      sobrePrimario = blanco;
      accion = a;
      sobreAccion = blanco;
      seleccion = Color.alphaBlend(t.color.withValues(alpha: 0.16), blanco);
      ingreso = billete;
      ingresoClaro = menta;
      ingresoTexto = const Color(0xFF3B8A5E);
      gasto = salmon;
      gastoClaro = const Color(0xFFFCDCCF);
      gastoTexto = oxido;
      fondo = porket ? nube : const Color(0xFFF8F6EB);
      superficie = blanco;
      gris = porket ? const Color(0xFFFCEBE3) : const Color(0xFFEFECDF);
      tenue = porket ? const Color(0xFF8A6A63) : const Color(0xFF6E6A60);
      borde = porket ? const Color(0xFFF5DDD2) : const Color(0xFFE6E1CF);
      peligro = granate;
      aviso = porket ? const Color(0xFF3A1D1A) : const Color(0xFF1E1E1E);
      relleno = aviso;
      sobreRelleno = blanco;
      ahorro = a;
    } else {
      // Negro puro: en pantallas OLED los píxeles negros no gastan batería.
      final claro = Color.lerp(t.color, blanco, porket ? 0.25 : 0.35)!;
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
      gasto = salmon;
      gastoClaro = const Color(0xFF4A2620);
      gastoTexto = durazno;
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
