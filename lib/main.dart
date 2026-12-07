import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data/app_state.dart';
import 'data/quran_repo.dart';
import 'features/registry.dart';
import 'reader/reader_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/splash_screen.dart';
import 'ui/theme.dart';
import 'ui/widgets.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // The font's licence must travel with it: show it under About → licenses.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(['DigitalKhatt IndoPak font'],
        await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(kBlueStatusBar);
  // Loading runs while the splash screen animates.
  final ready = startupReady([
    ('app state', AppState.instance.load),
    ('Quran data', QuranRepo.instance.load),
    for (final f in kFeatures)
      if (f.init != null) (f.id, f.init!),
  ]);
  openReader = (context, page) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => ReaderScreen(initialPage: page)));
  runApp(HolyQuranApp(ready: ready));
}

/// Runs the start-up loaders together and completes when all have finished.
///
/// A loader that throws (synchronously or not) is logged and skipped, so one
/// broken module cannot keep the app on the splash screen. [timeout] caps the
/// whole wait for the same reason: a loader that never finishes is logged and
/// the app moves on. The returned future never completes with an error.
Future<void> startupReady(
  Iterable<(String, Future<void> Function())> loaders, {
  Duration timeout = const Duration(seconds: 10),
}) {
  final all = Future.wait([
    for (final (name, load) in loaders)
      Future.sync(load).catchError((Object e, StackTrace s) {
        debugPrint('Start-up: $name failed to load: $e\n$s');
      }),
  ]);
  return all.then<void>((_) {}).timeout(timeout, onTimeout: () {
    debugPrint('Start-up: loading took over ${timeout.inSeconds} s; '
        'continuing without waiting.');
  });
}

class HolyQuranApp extends StatelessWidget {
  final Future<void> ready;
  const HolyQuranApp({super.key, required this.ready});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kanzul Iman',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: SplashScreen(
          ready: ready, next: (_) => const DashboardScreen()),
    );
  }
}
