import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/duas/duas_data.dart';
import 'package:holy_quran/features/duas/duas_home_screen.dart';
import 'package:holy_quran/features/duas/duas_store.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final store = DuasStore.instance;

  setUpAll(() {
    QuranRepo.instance.parse(File('assets/data/pages.json').readAsStringSync());
    final texts = {
      for (final info in kTranslations)
        info.id: TranslationStore.parse(
          info,
          File(info.asset).readAsStringSync(),
        ),
    };
    DuasStore.loadTranslation = (info) => Future.value(texts[info.id]);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store.now = () => DateTime(2026, 12, 7, 6);
    await store.load();
    TranslationStore.instance.languageCode = 'en';
  });

  for (final size in const [Size(360, 640), Size(320, 568)]) {
    testWidgets('Duas home does not overflow at ${size.width}x${size.height}',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(theme: buildTheme(), home: const DuasHomeScreen()),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      final n = duasIn(DuaCategory.morning).length;
      expect(find.text('$n duas · today 0/$n'), findsOneWidget);
      for (final c in DuaCategory.values) {
        expect(find.byKey(ValueKey('duas-cat-${c.name}')), findsOneWidget);
      }
      // Favourites with long titles must not overflow either.
      for (final d in kDuas.take(3)) {
        store.toggleFavourite(d.id);
      }
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }
}
