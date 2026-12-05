// Renders the app's blue screens to build/preview/screen_*.png at the size of
// the reference screenshots (720x1600) for side-by-side checks.
// Run: flutter test test/tools/render_screens_test.dart
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/screens/bookmarks_screen.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/features/translation/translation_home_screen.dart';
import 'package:holy_quran/features/translation/translation_reader_screen.dart';
import 'package:holy_quran/features/namaz/namaz_history_screen.dart';
import 'package:holy_quran/features/namaz/namaz_store.dart';
import 'package:holy_quran/features/namaz/namaz_tracker_screen.dart';
import 'package:holy_quran/screens/dashboard_screen.dart';
import 'package:holy_quran/screens/quran_home_screen.dart';
import 'package:holy_quran/screens/juz_index_screen.dart';
import 'package:holy_quran/screens/settings_screen.dart';
import 'package:holy_quran/screens/splash_screen.dart';
import 'package:holy_quran/screens/surah_index_screen.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'render_util.dart';

/// Pixel density of the phone the reference screenshots were taken on.
const _dpr = 1.84;

void main() {
  testWidgets('render screens', (tester) async {
    await tester.runAsync(loadPreviewFonts);
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(AppState.instance.load);
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = _dpr;
    tester.view.padding = const FakeViewPadding(top: 62, bottom: 88);
    tester.view.viewPadding = const FakeViewPadding(top: 62, bottom: 88);
    addTearDown(tester.view.reset);
    // The reference phone uses a font scale of about 0.85.
    tester.platformDispatcher.textScaleFactorTestValue = 0.85;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // Real shadows instead of flutter_test's solid outlines.
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);

    // On a phone, Arabic text falls back to the system's Noto Naskh Arabic.
    final base = buildTheme();
    final theme = base.copyWith(
      textTheme: base.textTheme.apply(fontFamilyFallback: [kPreviewArabicFamily, kPreviewDevanagariFamily]),
    );

    Future<void> shot(String name, Widget screen,
        {Future<void> Function()? before}) async {
      final key = GlobalKey();
      await tester.pumpWidget(RepaintBoundary(
        key: key,
        child: MaterialApp(
            debugShowCheckedModeBanner: false, theme: theme, home: screen),
      ));
      await tester.runAsync(() => precacheImage(
          const AssetImage('assets/images/icon.png'), key.currentContext!));
      await tester.pump();
      if (before != null) await before();
      await snapshot(tester, key, 'build/preview/screen_$name.png',
          pixelRatio: _dpr);
    }

    await shot('dashboard', const DashboardScreen());
    // Splash: mid-animation (light sweeping) and at rest. Loading never
    // finishes here, so it stays on screen.
    final never = Completer<void>().future;
    for (final (name, ms) in [('splash_sweep', 1400), ('splash', 2400)]) {
      await shot(name, SplashScreen(ready: never, next: (_) => const SizedBox()),
          before: () async {
        await tester.runAsync(() => precacheImage(
            const AssetImage('assets/images/logo.png'),
            tester.element(find.byType(SplashScreen))));
        await tester.pump(Duration(milliseconds: ms));
      });
    }
    await shot('home', const QuranHomeScreen());
    // Namaz tracker with a few days of sample entries.
    final namaz = NamazStore.instance..now = () => DateTime(2026, 12, 5);
    for (var d = 1; d <= 5; d++) {
      for (final p in Prayer.values) {
        final day = DateTime(2026, 12, d);
        if (d == 5 && p.index > 2) continue;
        namaz.set(day, p, (d + p.index) % 7 == 0
            ? PrayerStatus.missed
            : (d + p.index) % 5 == 0 ? PrayerStatus.qaza : PrayerStatus.onTime);
      }
    }
    await shot('namaz', const NamazTrackerScreen());
    await shot('namaz_history', NamazHistoryScreen(month: DateTime(2026, 12)));
    namaz
      ..clear()
      ..now = DateTime.now;
    await shot('translation_home', const TranslationHomeScreen());
    await shot('translation_reader', const TranslationReaderScreen(surah: 2));
    TranslationStore.instance.setLanguage('hi');
    await shot('translation_reader_hi_fatihah', const TranslationReaderScreen(surah: 1));
    await shot('translation_reader_hi', const TranslationReaderScreen(surah: 2));
    TranslationStore.instance.setLanguage('en');
    await shot('home_menu', const QuranHomeScreen(), before: () async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
    });
    await shot('surah', const SurahIndexScreen());
    await shot('juz', const JuzIndexScreen());
    await shot('bookmarks_empty', const BookmarksScreen());

    final repo = QuranRepo.instance;
    for (final (surah, title) in <(int, String?)>[
      (2, 'Surah Al Baqarah'),
      (18, 'Surah Al Kahf'),
      (19, null),
      (17, 'Surah Bani-Israel'),
      (68, null),
      (73, null),
      (18, null),
      (56, null),
      (55, null),
      (36, null),
    ]) {
      AppState.instance.addBookmark(repo.surahStartPage(surah), title: title);
    }
    await shot('bookmarks', const BookmarksScreen());
    await shot('bookmark_add', const BookmarksScreen(), before: () async {
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();
    });
    await shot('settings', const SettingsScreen());
    debugDisableShadows = true;
  });
}
