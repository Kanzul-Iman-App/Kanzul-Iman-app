import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/translation/translation_audio.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/features/translation/translation_reader_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'audio_controller_test.dart' show FakeVersePlayer;

void main() {
  late FakeVersePlayer fake;
  var created = 0;

  setUpAll(() {
    if (!QuranRepo.instance.loaded) {
      QuranRepo.instance
          .parse(File('assets/data/pages.json').readAsStringSync());
    }
  });

  setUp(() {
    created = 0;
    fake = FakeVersePlayer();
    createVersePlayer = () {
      created++;
      return fake;
    };
  });
  tearDown(() => createVersePlayer = JustAudioVersePlayer.new);

  Future<void> open(WidgetTester tester, Widget screen) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(AppState.instance.load);
    final store = TranslationStore.instance;
    await tester.runAsync(() => store.text(store.current));
    tester.view.physicalSize = const Size(1080, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(home: screen));
    // The text future completed outside the fake clock; let it deliver.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  }

  Finder card(int s, int a) => find.byWidgetPredicate(
      (w) => w is AyahCard && w.surah == s && w.ayah == a);

  Finder inPlayer(Finder f) => find.descendant(
      of: find.byKey(const Key('translation-mini-player')), matching: f);

  testWidgets('opens at 2:255 with the verse on screen', (tester) async {
    await open(tester, const TranslationReaderScreen(surah: 2, ayah: 255));
    expect(card(2, 255), findsOneWidget);
    final top = tester.getTopLeft(card(2, 255)).dy;
    final screenH = tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(top, greaterThanOrEqualTo(0));
    expect(top, lessThan(screenH / 2));
    expect(created, 0); // no audio on open
    expect(find.byKey(const Key('translation-mini-player')), findsNothing);
  });

  testWidgets('opens at the last verse of a long surah', (tester) async {
    await open(tester, const TranslationReaderScreen(surah: 2, ayah: 286));
    expect(card(2, 286), findsOneWidget);
    await open(tester, const TranslationReaderScreen(surah: 2, ayah: 3));
    expect(card(2, 3), findsOneWidget);
  });

  testWidgets('play from a verse shows the mini player; closing stops',
      (tester) async {
    await open(tester, const TranslationReaderScreen(surah: 2));
    await tester.scrollUntilVisible(card(2, 5), 300,
        scrollable: find.byType(Scrollable).first);
    final play = find.descendant(
        of: card(2, 5), matching: find.byTooltip('Play from here'));
    await tester.ensureVisible(play);
    await tester.pumpAndSettle();
    await tester.tap(play);
    await tester.pumpAndSettle();
    expect(created, 1);
    expect(fake.playing, isTrue);
    expect(fake.urls.first, endsWith('002005.mp3'));
    expect(inPlayer(find.text('2:5')), findsOneWidget);
    expect(tester.widget<AyahCard>(card(2, 5)).highlight, isNotNull);

    await tester.tap(inPlayer(find.byTooltip('Next verse')));
    await tester.pumpAndSettle();
    expect(inPlayer(find.text('2:6')), findsOneWidget);

    await tester.tap(inPlayer(find.byTooltip('Pause')));
    await tester.pumpAndSettle();
    expect(fake.playing, isFalse);
    expect(inPlayer(find.byTooltip('Play')), findsOneWidget);

    await tester.tap(inPlayer(find.byTooltip('Close player')));
    await tester.pumpAndSettle();
    expect(fake.stopped, isTrue);
    expect(find.byKey(const Key('translation-mini-player')), findsNothing);
  });

  testWidgets('repeat and speed menu', (tester) async {
    await open(tester, const TranslationReaderScreen(surah: 1));
    await tester.tap(find.descendant(
        of: card(1, 2), matching: find.byTooltip('Play from here')));
    await tester.pumpAndSettle();
    await tester.tap(inPlayer(find.byTooltip('Repeat and speed')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(CheckedPopupMenuItem<String>, '×3'));
    await tester.pumpAndSettle();
    await tester.tap(inPlayer(find.byTooltip('Repeat and speed')));
    await tester.pumpAndSettle();
    await tester.tap(
        find.widgetWithText(CheckedPopupMenuItem<String>, '1.25x'));
    await tester.pumpAndSettle();
    expect(fake.speed, 1.25);
    expect(inPlayer(find.text('Repeat ×3 · 1.25x')), findsOneWidget);
  });

  testWidgets('no internet shows a snackbar', (tester) async {
    fake.loadError = Exception('SocketException');
    await open(tester, const TranslationReaderScreen(surah: 1));
    await tester.tap(find.descendant(
        of: card(1, 1), matching: find.byTooltip('Play from here')));
    await tester.pump();
    await tester.pump();
    expect(find.text(kRecitationOfflineMessage), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('leaving the screen releases the player', (tester) async {
    await open(tester, const TranslationReaderScreen(surah: 1));
    await tester.tap(find.descendant(
        of: card(1, 1), matching: find.byTooltip('Play from here')));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    expect(fake.stopped, isTrue);
  });
}
