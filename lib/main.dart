import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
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
  await state.load();

  runApp(ChangeNotifierProvider.value(value: state, child: const MisBalasApp()));
}

class MisBalasApp extends StatelessWidget {
  const MisBalasApp({super.key});

  @override
  Widget build(BuildContext context) {
    final onboarded = context.select<AppState, bool>((s) => s.onboarded);
    return MaterialApp(
      title: 'Mis Balas',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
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
