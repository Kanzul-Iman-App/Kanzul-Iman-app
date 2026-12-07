import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/progress/progress_screen.dart';
import 'package:holy_quran/features/progress/progress_store.dart';
import 'package:holy_quran/features/progress/verse_bookmark_ui.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/features/translation/translation_reader_screen.dart';
import 'package:holy_quran/screens/bookmarks_screen.dart';
import 'package:holy_quran/screens/quran_home_screen.dart';
import 'package:holy_quran/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final progress = ReadingProgressStore.instance;
  var clock = DateTime(2026, 12, 7, 10);

  setUpAll(() {
    if (!QuranRepo.instance.loaded) {
      QuranRepo.instance.parse(
        File('assets/data/pages.json').readAsStringSync(),
      );
    }
  });

  Future<void> setUpStores(
    WidgetTester tester, [
    Map<String, Object> prefs = const {},
  ]) async {
    SharedPreferences.setMockInitialValues(prefs);
    progress.resetForTest();
    clock = DateTime(2026, 12, 7, 10);
    progress.now = () => clock;
    await tester.runAsync(AppState.instance.load);
    await tester.runAsync(progress.load);
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
  }

  Finder card(int s, int a) => find.byWidgetPredicate(
    (w) => w is AyahCard && w.surah == s && w.ayah == a,
  );

  testWidgets('translation reader: bookmark toggle and note', (tester) async {
    await setUpStores(tester);
    final store = TranslationStore.instance;
    await tester.runAsync(() => store.text(store.current));
    await tester.pumpWidget(
      const MaterialApp(home: TranslationReaderScreen(surah: 1)),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    final add = find.descendant(
      of: card(1, 2),
      matching: find.byTooltip('Bookmark verse'),
    );
    expect(add, findsOneWidget);
    await tester.tap(add);
    await tester.pump();
    expect(progress.isBookmarked(1, 2), isTrue);
    expect(
      find.descendant(of: card(1, 2), matching: find.byIcon(Icons.bookmark)),
      findsOneWidget,
    );
    expect(find.text('Bookmarked Al-Fatihah 1:2'), findsOneWidget);

    // Long-press adds a note.
    await tester.scrollUntilVisible(
      card(1, 3),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.longPress(
      find.descendant(
        of: card(1, 3),
        matching: find.byTooltip('Bookmark verse'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('verse-note-field')), 'Mercy');
    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();
    expect(progress.bookmarkOf(1, 3)?.note, 'Mercy');

    // Tap again removes.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
        const MaterialApp(home: TranslationReaderScreen(surah: 1)));
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    final remove = find.descendant(
        of: card(1, 2), matching: find.byTooltip('Remove bookmark'));
    await tester.ensureVisible(remove);
    await tester.pumpAndSettle();
    await tester.tap(remove);
    await tester.pump();
    expect(progress.isBookmarked(1, 2), isFalse);

    // Bookmarking counts as reading here: leaving saves the position.
    await tester.pumpWidget(const SizedBox());
    expect(progress.lastRead?.surah, 1);
    expect(progress.translationIsMostRecent, isTrue);
  });

  testWidgets('translation reader: opening without reading saves nothing', (
    tester,
  ) async {
    await setUpStores(tester);
    final store = TranslationStore.instance;
    await tester.runAsync(() => store.text(store.current));
    await tester.pumpWidget(
      const MaterialApp(home: TranslationReaderScreen(surah: 2)),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    expect(progress.lastRead, isNull);
  });

  testWidgets('translation reader: scrolling saves the top verse', (
    tester,
  ) async {
    await setUpStores(tester);
    final store = TranslationStore.instance;
    await tester.runAsync(() => store.text(store.current));
    await tester.pumpWidget(
      const MaterialApp(home: TranslationReaderScreen(surah: 2)),
    );
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -2500));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    final lr = progress.lastRead;
    expect(lr, isNotNull);
    expect(lr!.surah, 2);
    expect(lr.ayah, greaterThan(1));
    // The saved verse is the one at the top of the list.
    final top = tester.getTopLeft(card(2, lr.ayah)).dy;
    expect(top, lessThan(200));
    await tester.pumpWidget(const SizedBox());
  });

  Future<void> pumpBanner(WidgetTester tester) async {
    // Wide enough for the test font, which is wider than Roboto.
    tester.view.physicalSize = const Size(2000, 2340);
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(bottomNavigationBar: ResumeBanner())),
    );
    await tester.pump();
  }

  testWidgets('continue bar: Mushaf when nothing was read', (tester) async {
    await setUpStores(tester);
    await pumpBanner(tester);
    expect(find.text('Start Reading'), findsOneWidget);
    expect(find.textContaining('Page 1'), findsOneWidget);
    expect(find.text('READ'), findsOneWidget);
  });

  testWidgets('continue bar: Translation when it is the most recent', (
    tester,
  ) async {
    await setUpStores(tester, {'lastPage': 50});
    progress.noteMushafActivity();
    clock = clock.add(const Duration(minutes: 5));
    progress.setLastRead(2, 255, 'en');
    await pumpBanner(tester);
    expect(find.text('Continue Translation'), findsOneWidget);
    expect(find.text('Al-Baqarah 2:255'), findsOneWidget);
    expect(find.text('RESUME'), findsOneWidget);

    // Long press offers both.
    await tester.longPress(find.text('Continue Translation'));
    await tester.pumpAndSettle();
    expect(find.text('Continue Mushaf'), findsOneWidget);
    expect(find.textContaining('Page 50'), findsWidgets);
    await tester.tap(find.text('Continue Translation').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TranslationReaderScreen), findsOneWidget);
    expect(
      tester
          .widget<TranslationReaderScreen>(find.byType(TranslationReaderScreen))
          .ayah,
      255,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('continue bar: Mushaf when it is the most recent', (
    tester,
  ) async {
    await setUpStores(tester, {'lastPage': 50});
    progress.setLastRead(2, 255, 'en');
    clock = clock.add(const Duration(minutes: 5));
    progress.noteMushafActivity();
    await pumpBanner(tester);
    expect(find.text('Continue Reading'), findsOneWidget);
    expect(find.textContaining('Page 50'), findsOneWidget);
    expect(find.text('Continue Translation'), findsNothing);
  });

  testWidgets('progress screen renders with data', (tester) async {
    await setUpStores(tester);
    progress.setDailyGoal(2);
    for (final (day, pages) in [
      (5, [1, 2]),
      (6, [3, 4, 5]),
      (7, [6]),
    ]) {
      clock = DateTime(2026, 12, day, 10);
      pages.forEach(progress.recordPage);
    }
    progress.addBookmark(2, 255, note: 'Ayat al-Kursi');
    await tester.pumpWidget(const MaterialApp(home: ProgressScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Reading progress'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('Streak: 2 days'), findsOneWidget);
    expect(find.text('Goal: 2 pages a day'), findsOneWidget);
    expect(find.text('6 of 846 pages read · 840 left'), findsOneWidget);
    expect(find.text('Khatams completed: 0'), findsOneWidget);
    expect(find.text('Last 7 days'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Al-Baqarah 2:255'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ayat al-Kursi'), findsOneWidget);

    // Goal picker.
    await tester.scrollUntilVisible(
      find.text('Goal: 2 pages a day'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Goal: 2 pages a day'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('28 pages a day'));
    await tester.pumpAndSettle();
    expect(progress.dailyGoal, 28);
    expect(find.text('1/28'), findsOneWidget);

    // Mark the khatam complete.
    await tester.tap(find.byTooltip('Khatam options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark khatam complete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('COMPLETE'));
    await tester.pumpAndSettle();
    expect(find.text('Khatams completed: 1'), findsOneWidget);
  });

  testWidgets('progress screen: swipe deletes a verse bookmark', (
    tester,
  ) async {
    await setUpStores(tester);
    progress.addBookmark(18, 10);
    await tester.pumpWidget(
      const MaterialApp(home: TranslationBookmarksScreen()),
    );
    await tester.pumpAndSettle();
    expect(find.text('Al-Kahf 18:10'), findsOneWidget);
    await tester.drag(find.text('Al-Kahf 18:10'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(progress.bookmarks, isEmpty);
    expect(find.text('No verse bookmarks yet'), findsOneWidget);
    await tester.tap(find.text('UNDO'));
    await tester.pumpAndSettle();
    expect(progress.isBookmarked(18, 10), isTrue);
  });

  testWidgets('entry points: Quran home menu and bookmarks screen', (
    tester,
  ) async {
    await setUpStores(tester);
    await tester.pumpWidget(const MaterialApp(home: QuranHomeScreen()));
    await tester.pump();
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reading progress'));
    await tester.pumpAndSettle();
    expect(find.byType(ProgressScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MaterialApp(home: BookmarksScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Translation bookmarks'));
    await tester.pumpAndSettle();
    expect(find.byType(TranslationBookmarksScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      const MaterialApp(home: BookmarksScreen(pickPage: true)),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Translation bookmarks'), findsNothing);
  });
}
