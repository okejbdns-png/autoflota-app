import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'alerts.dart';
import 'app_config.dart';
import 'data.dart';
import 'firebase_setup.dart';
import 'notifications.dart';
import 'ui/connect.dart';
import 'ui/shell.dart';
import 'updater.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('pl_PL');

  Object? initError;
  try {
    if (kFbProjectId == 'PLACEHOLDER') {
      throw 'Aplikacja nie została skonfigurowana. Zbuduj ją przez GitHub '
          'Actions zgodnie z plikiem INSTRUKCJA.md (potrzebny sekret '
          'GOOGLE_SERVICES_JSON).';
    }
    await ensureFirebase();
    await app.init();
  } catch (e) {
    initError = e;
  }

  if (initError == null) {
    try {
      await Notifier.init();
    } catch (e) {
      debugPrint('Powiadomienia: $e');
    }
  }

  runApp(AutoFlotaApp(initError: initError));

  if (initError == null) {
    try {
      await Notifier.requestPermissions();
      await registerBackgroundSync();
    } catch (e) {
      debugPrint('Start usług w tle: $e');
    }
    Updater.checkAndNotify();
  }
}

class AutoFlotaApp extends StatelessWidget {
  final Object? initError;
  const AutoFlotaApp({super.key, this.initError});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: app,
      builder: (context, _) => MaterialApp(
        title: 'AutoFlota',
        navigatorKey: navKey,
        debugShowCheckedModeBanner: false,
        locale: const Locale('pl', 'PL'),
        supportedLocales: const [Locale('pl', 'PL')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        theme: buildTheme(Brightness.light, kSeedColors[app.seedIndex]),
        darkTheme: buildTheme(Brightness.dark, kSeedColors[app.seedIndex]),
        themeMode: app.themeMode,
        home: initError != null
            ? _ErrorScreen(message: initError.toString())
            : (app.connected ? const AppShell() : const ConnectPage()),
      ),
    );
  }
}

class _ErrorScreen extends StatelessWidget {
  final String message;
  const _ErrorScreen({required this.message});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 64),
                const SizedBox(height: 16),
                Text('Nie udało się uruchomić aplikacji',
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center),
                const SizedBox(height: 12),
                Text(message, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
