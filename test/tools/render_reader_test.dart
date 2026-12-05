// Renders the Mushaf reader to build/preview/: the reader with its toolbar,
// a page caught mid-turn by the page curl, the next page after the turn, and
// night mode. Run: flutter test test/tools/render_reader_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/reader/reader_screen.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'render_util.dart';

const _dpr = 1.84;

void main() {
  testWidgets('render reader', (tester) async {
    await tester.runAsync(loadPreviewFonts);
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(AppState.instance.load);
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = _dpr;
    tester.view.padding = const FakeViewPadding(top: 62, bottom: 88);
    tester.view.viewPadding = const FakeViewPadding(top: 62, bottom: 88);
    addTearDown(tester.view.reset);
    debugDisableShadows = false;
    addTearDown(() => debugDisableShadows = true);

    // On a phone, Arabic digits fall back to the system's Arabic font.
    final base = buildTheme();
    final theme = base.copyWith(
      textTheme: base.textTheme.apply(fontFamilyFallback: [kPreviewArabicFamily]),
    );
    final page = QuranRepo.instance.juzStartPage(17);
    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        home: ReaderScreen(initialPage: page),
      ),
    ));
    await tester.pump();
    await snapshot(tester, key, 'build/preview/screen_reader.png', pixelRatio: _dpr);

    // Hold the left edge and drag it to the right, as when turning a page.
    final g = await tester.startGesture(const Offset(20, 430));
    await g.moveBy(const Offset(12, 0));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await g.moveBy(const Offset(30, 0));
      await tester.pump();
    }
    await snapshot(tester, key, 'build/preview/screen_curl.png', pixelRatio: _dpr);
    await g.up();
    await tester.pumpAndSettle();
    await snapshot(tester, key, 'build/preview/screen_reader_next.png',
        pixelRatio: _dpr);

    AppState.instance.setNightMode(true);
    await tester.pumpAndSettle();
    await snapshot(tester, key, 'build/preview/screen_reader_night.png',
        pixelRatio: _dpr);
    AppState.instance.setNightMode(false);

    await tester.pumpWidget(const SizedBox());
    debugDisableShadows = true;
  });
}
