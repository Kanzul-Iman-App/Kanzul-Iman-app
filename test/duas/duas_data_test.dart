import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/data/surah_meta.dart';
import 'package:holy_quran/features/duas/duas_data.dart';
import 'package:holy_quran/features/translation/translation_data.dart';

void main() {
  test('ids are unique', () {
    final ids = kDuas.map((d) => d.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('every category has entries', () {
    for (final c in DuaCategory.values) {
      expect(duasIn(c), isNotEmpty, reason: c.name);
    }
    expect(kDuas.length, inInclusiveRange(40, 70));
  });

  test('every Quranic reference exists', () {
    for (final d in kDuas.whereType<QuranicDua>()) {
      expect(d.ranges, isNotEmpty, reason: d.id);
      for (final r in d.ranges) {
        expect(r.surah, inInclusiveRange(1, 114), reason: d.id);
        final n = kSurahs[r.surah - 1].ayahs;
        expect(r.from, inInclusiveRange(1, n), reason: d.id);
        expect(r.to, inInclusiveRange(r.from, n), reason: d.id);
      }
      expect(d.title, isNotEmpty);
    }
  });

  test('Quranic duas have Arabic and Kanzul Iman English text', () {
    QuranRepo.instance
        .parse(File('assets/data/pages.json').readAsStringSync());
    final en = TranslationStore.parse(kTranslations.first,
        File(kTranslations.first.asset).readAsStringSync());
    for (final d in kDuas.whereType<QuranicDua>()) {
      for (final (s, a) in d.verses) {
        expect(QuranRepo.instance.ayahText(s, a), contains('۝'),
            reason: '${d.id} $s:$a');
        expect(en.verse(s, a), isNotNull, reason: '${d.id} $s:$a');
      }
    }
    // Spot checks that the references are the intended duas.
    expect(en.verse(2, 201), contains('good in the world'));
    expect(en.verse(20, 114), contains('more knowledge'));
    expect(en.verse(17, 24), contains('have mercy on them both'));
  });

  test('every hadith dua is complete', () {
    for (final d in kDuas.whereType<HadithDua>()) {
      expect(d.arabic.trim(), isNotEmpty, reason: d.id);
      expect(d.transliteration.trim(), isNotEmpty, reason: d.id);
      expect(d.meaning.trim(), isNotEmpty, reason: d.id);
      expect(d.source.trim(), isNotEmpty, reason: d.id);
      expect(d.title.trim(), isNotEmpty, reason: d.id);
      expect(d.count, greaterThanOrEqualTo(1), reason: d.id);
      expect(RegExp(r'[؀-ۿ]').hasMatch(d.arabic), isTrue,
          reason: d.id);
    }
  });

  test('Durood-e-Ibrahimi and the short Durood are included', () {
    final durood = duasIn(DuaCategory.durood).whereType<HadithDua>();
    expect(durood.map((d) => d.id),
        containsAll(['durood_ibrahimi', 'durood_short']));
    expect(duaById('durood_short')!.let((d) => (d as HadithDua).arabic),
        'صَلَّى اللّٰهُ عَلَيْهِ وَاٰلِهٖ وَسَلَّم');
  });

  test('only morning and evening show progress', () {
    expect(DuaCategory.values.where((c) => c.hasProgress),
        [DuaCategory.morning, DuaCategory.evening]);
  });
}

extension<T> on T {
  R let<R>(R Function(T) f) => f(this);
}
