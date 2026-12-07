import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/features/translation/translation_home_screen.dart';
import 'package:holy_quran/features/translation/translation_reader_screen.dart';
import 'package:holy_quran/features/translation/translation_search.dart';
import 'package:holy_quran/features/translation/translation_search_screen.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _en = SearchIndex.build('en', {
  '1:1': 'In the name of Allah, the Most Compassionate, the Most Merciful.',
  '1:2': 'All praise is to Allah, the Lord of all the worlds.',
  '2:255': 'Allah, there is no one worthy of worship except Him. Neither '
      'drowsiness nor sleep overcomes Him.',
  '12:4': 'When Yusuf said to his father...',
});

final _hi = SearchIndex.build('hi', {
  '2:255': 'अल्लाह है जिस के सिवा कोई मा’बूद नहीं वोह आप ज़िन्दा',
});

void main() {
  setUpAll(() => QuranRepo.instance
      .parse(File('assets/data/pages.json').readAsStringSync()));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.load();
    await TranslationStore.instance.load();
    TranslationStore.instance.setLanguage('en');
    TranslationSearch.debugUse({'en': _en, 'hi': _hi});
  });
  tearDown(TranslationSearch.debugReset);

  Future<void> pump(WidgetTester tester, {Widget? home}) async {
    // Wide enough for the surah tiles in the test font.
    tester.view.physicalSize = const Size(4000, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        theme: buildTheme(), home: home ?? const TranslationSearchScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> type(WidgetTester tester, String q) async {
    await tester.enterText(find.byKey(const ValueKey('search-field')), q);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
  }

  testWidgets('home app bar opens the search', (tester) async {
    await pump(tester, home: const TranslationHomeScreen());
    await tester.tap(find.byTooltip('Search translation'));
    await tester.pumpAndSettle();
    expect(find.byType(TranslationSearchScreen), findsOneWidget);
  });

  testWidgets('typing shows highlighted results; tap opens the verse',
      (tester) async {
    await pump(tester);
    expect(find.text('Search the Kanzul Iman translation'), findsOneWidget);
    expect(find.byKey(const ValueKey('lang-en')), findsOneWidget);
    expect(find.byKey(const ValueKey('lang-hi')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('search-field')), 'sleep');
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(const ValueKey('results')), findsNothing); // debounced
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();

    expect(find.text('1 verse'), findsOneWidget);
    expect(find.text('Al-Baqarah 2:255'), findsOneWidget);
    final rich = tester.widget<RichText>(find.descendant(
        of: find.byKey(const ValueKey('hit-2:255')),
        matching: find.byType(RichText)).last);
    final bold = <String>[];
    rich.text.visitChildren((s) {
      if (s is TextSpan && s.style?.fontWeight == FontWeight.bold) {
        bold.add(s.text!);
      }
      return true;
    });
    expect(bold, ['sleep']);

    await tester.tap(find.byKey(const ValueKey('hit-2:255')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final reader =
        tester.widget<TranslationReaderScreen>(find.byType(TranslationReaderScreen));
    expect(reader.surah, 2);
    expect(reader.ayah, 255);

    final p = await SharedPreferences.getInstance();
    expect(p.getStringList(kRecentSearchesKey), ['sleep']);
  });

  testWidgets('reference, surah name and no-result states', (tester) async {
    await pump(tester);
    await type(tester, '2 255');
    expect(find.text('Al-Baqarah 2:255'), findsOneWidget);

    await type(tester, '115:1');
    expect(find.text('There is no verse 115:1'), findsOneWidget);
    expect(find.textContaining('2:255'), findsWidgets); // the tip

    await type(tester, 'yusuf');
    expect(find.text('Surah Yusuf'), findsOneWidget);
    expect(find.text('Yusuf 12:4'), findsOneWidget);
    await tester.tap(find.text('Surah Yusuf'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final reader =
        tester.widget<TranslationReaderScreen>(find.byType(TranslationReaderScreen));
    expect(reader.surah, 12);
    expect(reader.ayah, isNull);
  });

  testWidgets('Hindi chip searches the Hindi text', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('lang-hi')));
    await tester.pumpAndSettle();
    await type(tester, 'जिन्दा माबूद');
    expect(find.text('Al-Baqarah 2:255'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('hit-2:255')));
    await tester.pump();
    expect(TranslationStore.instance.languageCode, 'hi');
  });

  testWidgets('recent searches show when empty and can be reused',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      kRecentSearchesKey: ['sleep', 'mercy'],
    });
    await pump(tester);
    expect(find.text('Recent searches'), findsOneWidget);
    expect(find.text('mercy'), findsOneWidget);
    await tester.tap(find.text('sleep'));
    await tester.pumpAndSettle();
    expect(find.text('Al-Baqarah 2:255'), findsOneWidget);

    // Submitting moves a query to the front; the list keeps at most 10.
    for (var i = 0; i < 12; i++) {
      await tester.enterText(find.byKey(const ValueKey('search-field')), 'q$i');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();
    }
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList(kRecentSearchesKey)!;
    expect(list.length, 10);
    expect(list.first, 'q11');

    await tester.enterText(find.byKey(const ValueKey('search-field')), '');
    await tester.pumpAndSettle();
    await tester.tap(find.text('CLEAR'));
    await tester.pumpAndSettle();
    expect(find.text('Recent searches'), findsNothing);
  });
}
