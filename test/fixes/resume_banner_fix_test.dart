import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/progress/progress_store.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/features/translation/translation_reader_screen.dart';
import 'package:holy_quran/ui/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final progress = ReadingProgressStore.instance;
  final store = TranslationStore.instance;

  setUpAll(() {
    if (!QuranRepo.instance.loaded) {
      QuranRepo.instance
          .parse(File('assets/data/pages.json').readAsStringSync());
    }
  });

  tearDown(() => store.setLanguage('en'));

  Future<void> setUp(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    progress.resetForTest();
    progress.now = () => DateTime(2026, 12, 7, 10);
    await tester.runAsync(AppState.instance.load);
    await tester.runAsync(progress.load);
    await tester.runAsync(store.load);
    for (final t in kTranslations) {
      await tester.runAsync(() => store.text(t));
    }
    store.setLanguage('en');
    tester.view.physicalSize = const Size(2000, 2340);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
  }

  Future<void> pumpBanner(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(bottomNavigationBar: ResumeBanner())),
    );
    await tester.pump();
  }

  testWidgets('opens the translation in the language it was read in',
      (tester) async {
    await setUp(tester);
    progress.setLastRead(2, 255, 'hi');
    await pumpBanner(tester);
    await tester.tap(find.text('Continue Translation'));
    // The text future completed outside the fake clock; let it deliver.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TranslationReaderScreen), findsOneWidget);
    expect(store.languageCode, 'hi');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('an unknown language keeps the current one', (tester) async {
    await setUp(tester);
    progress.setLastRead(2, 255, 'xx');
    await pumpBanner(tester);
    await tester.tap(find.text('Continue Translation'));
    // The text future completed outside the fake clock; let it deliver.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(TranslationReaderScreen), findsOneWidget);
    expect(store.languageCode, 'en');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the label and the opened verse use the clamped ayah',
      (tester) async {
    await setUp(tester);
    progress.setLastRead(2, 999, 'en');
    await pumpBanner(tester);
    expect(find.text('Al-Baqarah 2:286'), findsOneWidget);
    await tester.tap(find.text('Continue Translation'));
    // The text future completed outside the fake clock; let it deliver.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      tester
          .widget<TranslationReaderScreen>(find.byType(TranslationReaderScreen))
          .ayah,
      286,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
