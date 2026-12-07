import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/data/audio_focus.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/translation/translation_audio.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/features/translation/translation_reader_screen.dart';
import 'package:holy_quran/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../translation/audio_controller_test.dart' show FakeVersePlayer;

void main() {
  final focus = AudioFocus.instance;

  group('AudioFocus', () {
    test('a new owner takes the focus and the old one is told', () {
      final a = Object(), b = Object();
      var aLost = 0, bLost = 0;
      focus.claim(a, () => aLost++);
      expect(focus.owner, same(a));
      focus.claim(a, () => aLost++); // same owner again: nothing lost
      expect(aLost, 0);
      focus.claim(b, () => bLost++);
      expect(focus.owner, same(b));
      expect(aLost, 1);
      expect(bLost, 0);
      focus.release(a); // not the owner: no effect
      expect(focus.owner, same(b));
      focus.release(b);
      expect(focus.owner, isNull);
    });
  });

  group('TranslationAudioController and the focus', () {
    late FakeVersePlayer f1, f2;
    late TranslationAudioController c1, c2;

    setUp(() {
      f1 = FakeVersePlayer();
      f2 = FakeVersePlayer();
      c1 = TranslationAudioController(
          playerFactory: () => f1, reciterId: () => 'Alafasy_128kbps');
      c2 = TranslationAudioController(
          playerFactory: () => f2, reciterId: () => 'Alafasy_128kbps');
    });

    tearDown(() {
      c1.dispose();
      c2.dispose();
    });

    test('another player (the Mushaf recitation) starting pauses it',
        () async {
      await c1.playFrom(2, 5);
      expect(focus.owner, same(c1));
      final mushaf = Object();
      var mushafLost = 0;
      focus.claim(mushaf, () => mushafLost++);
      await pumpEventQueue();
      expect(c1.status, RecitationStatus.paused);
      expect(f1.playing, isFalse);
      expect(c1.isActive, isTrue); // the bar stays open

      // Resuming takes the focus back and stops the other player.
      await c1.resume();
      expect(c1.status, RecitationStatus.playing);
      expect(mushafLost, 1);
      expect(focus.owner, same(c1));
    });

    test('only one controller plays at a time', () async {
      await c1.playFrom(2, 5);
      await c2.playFrom(3, 1);
      await pumpEventQueue();
      expect(c1.status, RecitationStatus.paused);
      expect(f1.playing, isFalse);
      expect(c2.status, RecitationStatus.playing);
      expect(f2.playing, isTrue);
    });

    test('interrupt while loading cancels the load', () async {
      f1.loadError = null;
      final play = c1.playFrom(2, 5); // loading until the future runs
      expect(c1.status, RecitationStatus.loading);
      c1.interrupt();
      await play;
      await pumpEventQueue();
      expect(c1.status, RecitationStatus.idle);
      expect(f1.playing, isFalse);
      expect(c1.isActive, isTrue);
    });

    test('dispose releases the focus', () async {
      await c1.playFrom(2, 5);
      c1.dispose();
      expect(focus.owner, isNull);
      c1 = TranslationAudioController(playerFactory: () => f1);
    });
  });

  group('playback errors', () {
    test('player dropping to idle while playing is an error', () async {
      final fake = FakeVersePlayer();
      final c = TranslationAudioController(
          playerFactory: () => fake, reciterId: () => 'Alafasy_128kbps');
      await c.playFrom(2, 1);
      expect(c.status, RecitationStatus.playing);
      // The player goes idle on its own (e.g. the connection dropped).
      await fake.stop();
      await pumpEventQueue();
      expect(c.status, RecitationStatus.error);
      expect(c.error, kRecitationOfflineMessage);
      c.dispose();
    });

    test('stopping or pausing is not an error', () async {
      final fake = FakeVersePlayer();
      final c = TranslationAudioController(
          playerFactory: () => fake, reciterId: () => 'Alafasy_128kbps');
      await c.playFrom(2, 1);
      await c.pause();
      await pumpEventQueue();
      expect(c.status, RecitationStatus.paused);
      await c.resume();
      await c.stop();
      await pumpEventQueue();
      expect(c.status, RecitationStatus.idle);
      expect(c.error, isNull);
      await c.playFrom(2, 1); // reloading after stop
      await pumpEventQueue();
      expect(c.status, RecitationStatus.playing);
      c.dispose();
    });
  });

  group('translation reader', () {
    late FakeVersePlayer fake;
    final opened = <int>[];

    setUpAll(() {
      if (!QuranRepo.instance.loaded) {
        QuranRepo.instance
            .parse(File('assets/data/pages.json').readAsStringSync());
      }
    });

    setUp(() {
      fake = FakeVersePlayer();
      createVersePlayer = () => fake;
      opened.clear();
      openReader = (_, page) => opened.add(page);
    });
    tearDown(() {
      createVersePlayer = JustAudioVersePlayer.new;
      openReader = (_, _) {};
    });

    Finder card(int s, int a) => find.byWidgetPredicate(
        (w) => w is AyahCard && w.surah == s && w.ayah == a);

    Future<void> open(WidgetTester tester, Widget screen) async {
      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(AppState.instance.load);
      final store = TranslationStore.instance;
      await tester.runAsync(() => store.text(store.current));
      tester.view.physicalSize = const Size(1080, 2340);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: screen));
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
    }

    testWidgets(
        'app-bar Open in Mushaf pauses the recitation and opens the page of '
        'the top verse', (tester) async {
      await open(tester, const TranslationReaderScreen(surah: 2, ayah: 255));
      final play = find.descendant(
          of: card(2, 255), matching: find.byTooltip('Play from here'));
      await tester.ensureVisible(play);
      await tester.pumpAndSettle();
      await tester.tap(play);
      await tester.pumpAndSettle();
      expect(fake.playing, isTrue);

      await tester.tap(find.byTooltip('Open in Mushaf'));
      await tester.pumpAndSettle();
      expect(fake.playing, isFalse);
      final repo = QuranRepo.instance;
      expect(opened, hasLength(1));
      expect(opened.single, isNot(repo.pageOfAyah(2, 1)));
      expect(opened.single,
          anyOf(repo.pageOfAyah(2, 254), repo.pageOfAyah(2, 255)));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('ayah menu Open in Mushaf pauses the recitation',
        (tester) async {
      await open(tester, const TranslationReaderScreen(surah: 1));
      await tester.tap(find.descendant(
          of: card(1, 2), matching: find.byTooltip('Play from here')));
      await tester.pumpAndSettle();
      expect(fake.playing, isTrue);
      await tester.tap(find.descendant(
          of: card(1, 2), matching: find.byTooltip('Ayah options')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open in Mushaf').last);
      await tester.pumpAndSettle();
      expect(fake.playing, isFalse);
      expect(opened, [QuranRepo.instance.pageOfAyah(1, 2)]);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
