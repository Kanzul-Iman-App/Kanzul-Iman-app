import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/juz_meta.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/data/surah_meta.dart';

void main() {
  final repo = QuranRepo.instance;

  setUpAll(() {
    repo.parse(File('assets/data/pages.json').readAsStringSync());
  });

  test('pages cover the whole Quran without gaps', () {
    expect(repo.pageCount, greaterThan(800));
    expect(repo.pages.first.isTitle, isTrue);
    expect(repo.pages[1].ayahs.first, (1, 1));
    expect(repo.pages.last.ayahs.last, (114, 6));

    var total = 0;
    (int, int)? prev;
    for (final p in repo.pages) {
      for (final a in p.ayahs) {
        // An ayah may run on from the previous page.
        if (a == prev && a == p.ayahs.first) continue;
        if (prev != null) {
          final next = prev.$2 < kSurahs[prev.$1 - 1].ayahs
              ? (prev.$1, prev.$2 + 1)
              : (prev.$1 + 1, 1);
          expect(a, next, reason: 'page ${p.number}');
        }
        prev = a;
        total++;
      }
    }
    expect(total, 6236);
  });

  test('surahs and juz start on increasing pages', () {
    var last = 0;
    for (final s in kSurahs) {
      final page = repo.surahStartPage(s.number);
      expect(page, greaterThanOrEqualTo(last), reason: 'surah ${s.number}');
      expect(repo.pages[page - 1].ayahs, contains((s.number, 1)));
      last = page;
    }
    last = 0;
    for (final j in kJuz) {
      final page = repo.juzStartPage(j.number);
      expect(page, greaterThan(last), reason: 'juz ${j.number}');
      expect(repo.pages[page - 1].ayahs, contains((j.surah, j.ayah)));
      last = page;
    }
  });

  test('layout follows the 13-line Indo-Pak Mushaf', () {
    expect(repo.surahStartPage(1), 2);
    expect(repo.surahStartPage(2), 3);
    for (final j in kJuz) {
      expect(repo.juzStartPage(j.number), j.number == 1 ? 2 : 28 * (j.number - 1) + 1,
          reason: 'juz ${j.number}');
      // Every juz starts at the top of its page.
      final p = repo.pages[repo.juzStartPage(j.number) - 1];
      if (j.number > 1) expect(p.ayahs.first, (j.surah, j.ayah));
    }
    for (final p in repo.pages) {
      expect(p.lines.length, 13, reason: 'page ${p.number}');
    }
  });

  test('pageOfAyah finds the page holding the ayah', () {
    for (final s in kSurahs) {
      for (final a in {1, (s.ayahs + 1) ~/ 2, s.ayahs}) {
        final page = repo.pageOfAyah(s.number, a);
        expect(repo.pages[page - 1].ayahs, contains((s.number, a)),
            reason: '${s.number}:$a');
      }
    }
  });
}
