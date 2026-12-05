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
  final ready = Future.wait([
    AppState.instance.load(),
    QuranRepo.instance.load(),
    for (final f in kFeatures)
      if (f.init != null) f.init!(),
  ]);
  openReader = (context, page) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => ReaderScreen(initialPage: page)));
  runApp(HolyQuranApp(ready: ready));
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
