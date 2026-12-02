import 'package:flutter/foundation.dart' show kIsWeb;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'core/format.dart';
import 'core/theme.dart';
import 'data/database.dart';
import 'state/app_state.dart';
import 'state/home_widget_sync.dart';
import 'ui/pages/movement_form_page.dart';
import 'ui/pages/onboarding_page.dart';
import 'ui/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = appLocale;
  await initializeDateFormatting(appLocale);
  if (kIsWeb) {
    // En web SQLite corre en WebAssembly y guarda en el navegador (IndexedDB).
    databaseFactory = databaseFactoryFfiWeb;
  } else {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }

  final db = await AppDatabase.open();
  final prefs = await SharedPreferences.getInstance();
  final state = AppState(db, prefs);
  state.applyAppearance();
  await state.load();
  HomeWidgetSync.attach(state);

  runApp(ChangeNotifierProvider.value(value: state, child: const MisBalasApp()));
}

/// Navegador global: lo usan los botones del widget de la pantalla de inicio.
final navigatorKey = GlobalKey<NavigatorState>();

class MisBalasApp extends StatefulWidget {
  const MisBalasApp({super.key});

  @override
  State<MisBalasApp> createState() => _MisBalasAppState();
}

class _MisBalasAppState extends State<MisBalasApp> with WidgetsBindingObserver {
  StreamSubscription<Uri?>? _widgetClicks;
  Object? _appearance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (HomeWidgetSync.supported) {
      // App abierta desde un botón del widget, o tocado con la app ya abierta.
      // Un fallo del widget nunca debe impedir usar la app.
      HomeWidget.initiallyLaunchedFromHomeWidget().then(_openFromWidget, onError: (_) {});
      _widgetClicks = HomeWidget.widgetClicked.listen(_openFromWidget, onError: (_) {});
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _widgetClicks?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Al volver otro día se registran los gastos fijos que tocaban (y el widget se actualiza).
    if (s == AppLifecycleState.resumed) {
      context.read<AppState>().refreshIfNewDay().whenComplete(HomeWidgetSync.flush);
    }
    // Al salir se envía lo pendiente: así el widget queda al día aunque Android congele la app.
    if (s == AppLifecycleState.paused) HomeWidgetSync.flush();
  }

  void _openFromWidget(Uri? uri) {
    final type = widgetAddType(uri);
    if (type == null || !context.read<AppState>().onboarded) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final nav = navigatorKey.currentState;
      if (nav == null) return;
      // Se abre encima: no se cierra nada que el usuario tenga a medias.
      nav.push(MaterialPageRoute(builder: (_) => MovementFormPage(type: type, currency: widgetCurrency(uri))));
    });
  }

  @override
  Widget build(BuildContext context) {
    final onboarded = context.select<AppState, bool>((s) => s.onboarded);
    final appearance = context.select<AppState, (AppTheme, bool)>((s) => (s.appTheme, s.apagon));
    if (_appearance != null && _appearance != appearance) {
      // Los colores son estáticos: al cambiar el tema se redibuja todo el árbol.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _rebuildAll(context as Element);
      });
    }
    _appearance = appearance;
    if (!kIsWeb) {
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
        systemNavigationBarColor: AppColors.superficie,
        systemNavigationBarIconBrightness: AppColors.apagon ? Brightness.light : Brightness.dark,
      ));
    }
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Porket',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      themeAnimationDuration: AppColors.apagon ? Duration.zero : kThemeAnimationDuration,
      locale: const Locale('es'),
      supportedLocales: const [Locale('es')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: onboarded ? const AppShell() : const OnboardingPage(),
    );
  }
}

void _rebuildAll(Element e) {
  e.markNeedsBuild();
  e.visitChildren(_rebuildAll);
}
