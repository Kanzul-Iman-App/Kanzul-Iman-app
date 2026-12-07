import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/duas/dua_list_screen.dart';
import 'package:holy_quran/features/duas/duas_data.dart';
import 'package:holy_quran/features/duas/duas_home_screen.dart';
import 'package:holy_quran/features/duas/duas_store.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final store = DuasStore.instance;
  late Map<String, TranslationText> texts;

  setUpAll(() {
    QuranRepo.instance
        .parse(File('assets/data/pages.json').readAsStringSync());
    // Loaded the same way as test/translation_test.dart.
    texts = {
      for (final info in kTranslations)
        info.id: TranslationStore.parse(info, File(info.asset).readAsStringSync())
    };
    DuasStore.loadTranslation = (info) => Future.value(texts[info.id]);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store.now = () => DateTime(2026, 12, 7, 6);
    await store.load();
    TranslationStore.instance.languageCode = 'en';
  });

  Future<void> pump(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: home));
    await tester.pump();
  }

  testWidgets('home lists the categories and the scholar note',
      (tester) async {
    await pump(tester, const DuasHomeScreen());
    expect(find.text('Duas & Adhkar'), findsOneWidget);
    for (final c in DuaCategory.values) {
      expect(find.text(c.title), findsOneWidget);
    }
    final n = duasIn(DuaCategory.morning).length;
    expect(find.text('$n duas · today 0/$n'), findsOneWidget);
    expect(find.text('Favourites (0)'), findsOneWidget);
    await tester.scrollUntilVisible(find.text(kDuasScholarNote), 200,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey('duas-home-list')),
            matching: find.byType(Scrollable)).first);
    expect(find.text(kDuasScholarNote), findsOneWidget);
  });

  testWidgets('search filters by title, meaning and transliteration',
      (tester) async {
    await pump(tester, const DuasHomeScreen());
    await tester.enterText(find.byKey(const ValueKey('duas-search')), 'masjid');
    await tester.pump();
    expect(find.byKey(const ValueKey('duas-result-d_masjid_in')), findsOneWidget);
    expect(find.byKey(const ValueKey('duas-result-d_masjid_out')), findsOneWidget);
    expect(find.text('Morning adhkar'), findsNothing);

    await tester.enterText(
        find.byKey(const ValueKey('duas-search')), 'ghufranak');
    await tester.pump();
    expect(find.text('Results (1)'), findsOneWidget);
    expect(find.byKey(const ValueKey('duas-result-d_toilet_out')), findsOneWidget);

    // Kanzul Iman text of Quranic duas is searched too.
    await tester.enterText(
        find.byKey(const ValueKey('duas-search')), 'more knowledge');
    await tester.pump();
    expect(find.byKey(const ValueKey('duas-result-q_20_114')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('duas-search')), 'zzzqqq');
    await tester.pump();
    expect(find.text('No duas found'), findsOneWidget);
  });

  testWidgets('opening a category shows its duas', (tester) async {
    await pump(tester, const DuasHomeScreen());
    await tester.tap(find.text('Daily life'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('dua-card-d_wake')), findsOneWidget);
    expect(find.text('On waking up'), findsOneWidget);
    expect(find.text('Sahih al-Bukhari 6312'), findsWidgets);
  });

  testWidgets('a Quranic dua shows the Mushaf Arabic and Kanzul Iman',
      (tester) async {
    final dua = duaById('q_2_201')! as QuranicDua;
    await pump(tester, DuaListScreen(title: dua.title, duas: [dua]));
    await tester.pump();
    final en = texts['kanzul_iman_en']!.verse(2, 201)!;
    expect(find.text(en), findsOneWidget);
    expect(find.text('Kanzul Iman (English)'), findsOneWidget);
    expect(find.text(QuranRepo.instance.ayahText(2, 201)), findsOneWidget);
    expect(find.textContaining('Al-Baqarah 2:201'), findsOneWidget);

    // Follows the translation language.
    TranslationStore.instance.setLanguage('hi');
    await tester.pump();
    await tester.pump();
    expect(find.text(texts['kanzul_iman_hi']!.verse(2, 201)!), findsOneWidget);
    TranslationStore.instance.setLanguage('en');
  });

  testWidgets('favourite toggle shows on the home screen', (tester) async {
    await pump(tester, const DuasHomeScreen());
    await tester.tap(find.text('Durood'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('dua-fav-durood_ibrahimi')));
    await tester.pump();
    expect(store.isFavourite('durood_ibrahimi'), isTrue);
    expect(find.byIcon(Icons.star), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Favourites (1)'), findsOneWidget);
    expect(find.byKey(const ValueKey('duas-fav-tile-durood_ibrahimi')),
        findsOneWidget);
  });

  testWidgets('tap counter counts to the target and updates progress',
      (tester) async {
    await pump(tester, DuaListScreen.category(DuaCategory.morning));
    final total = duasIn(DuaCategory.morning).length;
    expect(find.text('0 / $total done'), findsOneWidget);
    final card = find.byKey(const ValueKey('dua-card-m_bismillah'));
    await tester.scrollUntilVisible(card, 300,
        scrollable: find.descendant(
            of: find.byKey(const ValueKey('duas-list')),
            matching: find.byType(Scrollable)));
    final counter = find.byKey(const ValueKey('dua-count-m_bismillah'));
    await tester.ensureVisible(counter);
    await tester.pumpAndSettle();
    String countText() => tester
        .widget<Text>(find.byKey(const ValueKey('dua-count-text-m_bismillah')))
        .data!;
    expect(countText(), '0 / 3');
    for (var i = 0; i < 3; i++) {
      await tester.tap(counter);
      await tester.pump();
    }
    expect(countText(), '3 / 3');
    expect(store.countToday(duaById('m_bismillah')!), 3);
    // A fourth tap does nothing.
    await tester.tap(counter);
    await tester.pump();
    expect(countText(), '3 / 3');
    expect(find.text('1 / $total done'), findsOneWidget);
  });

  testWidgets('transliteration can be hidden', (tester) async {
    final dua = duaById('d_rain')! as HadithDua;
    await pump(tester, DuaListScreen(title: dua.title, duas: [dua]));
    expect(find.text(dua.transliteration), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('duas-translit')));
    await tester.pump();
    expect(find.text(dua.transliteration), findsNothing);
  });
}
