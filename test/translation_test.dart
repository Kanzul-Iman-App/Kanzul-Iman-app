import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/data/surah_meta.dart';
import 'package:holy_quran/features/translation/translation_data.dart';

void main() {
  final repo = QuranRepo.instance;
  setUpAll(() => repo.parse(File('assets/data/pages.json').readAsStringSync()));

  test('every ayah has its Arabic text, ending with its marker', () {
    for (final s in kSurahs) {
      for (var a = 1; a <= s.ayahs; a++) {
        final t = repo.ayahText(s.number, a);
        expect(t, isNotEmpty, reason: '${s.number}:$a');
        expect(t.contains('۝'), isTrue, reason: '${s.number}:$a');
      }
    }
  });

  test('only Kanzul Iman in English and Hindi is offered', () {
    expect(kTranslations.map((t) => t.id), ['kanzul_iman_en', 'kanzul_iman_hi']);
  });

  test('translation files, when present, are valid', () {
    for (final info in kTranslations) {
      final f = File(info.asset);
      if (!f.existsSync()) continue;
      final t = TranslationStore.parse(info, f.readAsStringSync());
      for (final key in t.verses.keys) {
        final [s, a] = key.split(':').map(int.parse).toList();
        expect(s >= 1 && s <= 114 && a >= 1 && a <= kSurahs[s - 1].ayahs, isTrue,
            reason: '${info.id} $key');
      }
    }
  });

  testWidgets('a missing translation file reads as not added', (tester) async {
    final t = await tester.runAsync(
        () => TranslationStore.instance.text(kTranslations.first));
    expect(t == null || t.verseCount > 0, isTrue);
    await tester.pumpWidget(const SizedBox());
  });
}
