import 'package:flutter/material.dart';

/// Fuente incluida en la app (Outfit, OFL). No se descarga de internet.
const appFont = 'Outfit';

/// Paleta de Mis Balas: base neutra (blancos, beige y grises) para fondos,
/// cabeceras y texto, más una paleta de acento para gráficos, categorías y botones.
class AppColors {
  AppColors._();

  // Base neutra
  static const blanco = Color(0xFFFFFFFF);
  static const beige = Color(0xFFDBD8CD);
  static const piedra = Color(0xFFA09F98);
  static const arena = Color(0xFFBFBFB6);
  static const niebla = Color(0xFFACACAC);
  static const pizarra = Color(0xFF6A6E74);
  static const grafito = Color(0xFF575757);
  static const carbon = Color(0xFF3F3F3F);

  // Acentos
  static const naranja = Color(0xFFDF8D4B); // --color-1
  static const morado = Color(0xFF603F8B); // --color-2
  static const rojo = Color(0xFFC9323C); // --color-3
  static const mostaza = Color(0xFFDA890F); // --color-4
  static const crema = Color(0xFFD4C1B1); // --color-5
  static const lavanda = Color(0xFF524C78); // --color-6
  static const granate = Color(0xFFB30C11); // --color-7
  static const anil = Color(0xFF463AF9); // --color-8

  // Roles
  static const primario = beige; // cabeceras, hoja de añadir, éxito
  static const sobrePrimario = carbon; // texto sobre el primario
  static const accion = anil; // botones principales, botón "+", selección fuerte
  static const sobreAccion = blanco;
  static const seleccion = Color(0xFFE6E4FE); // fondo suave de lo elegido (añil claro)

  static const ingreso = anil;
  static const ingresoClaro = Color(0xFFC4C0FD);
  static const ingresoTexto = anil;
  static const gasto = naranja;
  static const gastoClaro = Color(0xFFF3D3B8);
  static const gastoTexto = rojo;

  static const fondo = Color(0xFFF6F5F1);
  static const superficie = blanco;
  static const gris = Color(0xFFEFEDE7);
  static const tenue = pizarra;
  static const borde = Color(0xFFE4E2DA);
  static const peligro = granate;

  /// Colores para gráficos y categorías (alternando cálidos y fríos).
  static const serie = <Color>[
    anil,
    naranja,
    morado,
    rojo,
    mostaza,
    lavanda,
    granate,
    crema,
    pizarra,
    piedra,
  ];

  /// Si sobre [c] el texto debe ser blanco.
  static bool isDark(Color c) => c.computeLuminance() < 0.3;
}

const _r = 10.0;

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.anil,
    primary: AppColors.anil,
    onPrimary: Colors.white,
    secondary: AppColors.beige,
    onSecondary: AppColors.carbon,
    surface: AppColors.superficie,
    onSurface: AppColors.carbon,
    error: AppColors.peligro,
  );

  final base = ThemeData(
    useMaterial3: true,
    fontFamily: appFont,
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.fondo,
  );

  const label = TextStyle(fontFamily: appFont, fontWeight: FontWeight.w700, fontSize: 15);

  return base.copyWith(
    textTheme: base.textTheme.apply(
      fontFamily: appFont,
      bodyColor: AppColors.carbon,
      displayColor: AppColors.carbon,
    ),
    appBarTheme: const AppBarTheme(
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
        side: const BorderSide(color: AppColors.borde),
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
      hintStyle: const TextStyle(color: AppColors.tenue),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(_r),
        borderSide: BorderSide.none,
      ),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: AppColors.gris,
      selectedColor: AppColors.seleccion,
      side: BorderSide.none,
      labelStyle: TextStyle(fontFamily: appFont, fontWeight: FontWeight.w600, color: AppColors.carbon),
      shape: StadiumBorder(),
      showCheckmark: false,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      dragHandleColor: AppColors.borde,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      titleTextStyle: label.copyWith(fontSize: 18, color: AppColors.carbon),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColors.carbon,
      contentTextStyle: const TextStyle(fontFamily: appFont, color: Colors.white),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(_r)),
    ),
    datePickerTheme: const DatePickerThemeData(
      backgroundColor: Colors.white,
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
    dividerTheme: const DividerThemeData(color: AppColors.borde, space: 1),
  );
}
