import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/features/translation/translation_search.dart';

/// The bundled text of [lang], or null when its file is not in the repo.
Map<String, String>? bundled(String lang) {
  final info = kTranslations.firstWhere((t) => t.languageCode == lang);
  final f = File(info.asset);
  if (!f.existsSync()) return null;
  return TranslationStore.parse(info, f.readAsStringSync()).verses;
}

String marked(String text, List<(int, int)> spans) {
  final b = StringBuffer();
  var at = 0;
  for (final (s, e) in spans) {
    b
      ..write(text.substring(at, s))
      ..write('[')
      ..write(text.substring(s, e))
      ..write(']');
    at = e;
  }
  b.write(text.substring(at));
  return b.toString();
}

void main() {
  group('normalisation', () {
    test('English: case, punctuation, apostrophes, diacritics', () {
      expect(normalizeForSearch('Allah’s Mercy, (and) “Peace”!'),
          'allahs mercy and peace');
      expect(normalizeForSearch("Prophet's"), normalizeForSearch('Prophet’s'));
      expect(normalizeForSearch('Mūsā Ḥajj Café ÉCOLE'), 'musa hajj cafe ecole');
      expect(normalizeForSearch('  a -- b  '), 'a b');
    });

    test('Hindi: nukta, chandrabindu/anusvara, curly apostrophe, danda', () {
      expect(normalizeForSearch('ज़मीन'), normalizeForSearch('जमीन'));
      expect(normalizeForSearch('हँसी'), normalizeForSearch('हंसी'));
      expect(normalizeForSearch('मा’बूद'), 'माबूद');
      expect(normalizeForSearch('है। और'), 'है और');
    });

    test('Arabic: harakat, tatweel and letter variants', () {
      expect(normalizeForSearch('بِسْمِ اللّٰهِ الرَّحْمٰنِ'), 'بسم الله الرحمن');
      expect(normalizeForSearch('أَحْمَد إِلٰى ٱلْكِتٰبِ'),
          normalizeForSearch('احمد الي الكتب'));
      expect(normalizeForSearch('رَحْمَةٌ'), normalizeForSearch('رحمه'));
      expect(normalizeForSearch('عـلـم'), 'علم');
    });

    test('spans map back to the original text', () {
      expect(marked('Allah’s mercy', matchSpans('Allah’s mercy', ['allahs'])),
          '[Allah’s] mercy');
      expect(
          marked('The Lord of the worlds', matchSpans('The Lord of the worlds',
              ['lord', 'the'])),
          '[The] [Lord] of [the] worlds');
      // The nukta and the vowel sign stay inside the highlighted syllable.
      const hi = 'ज़मीन में';
      expect(marked(hi, matchSpans(hi, ['जम'])), '[ज़मी]न में');
      expect(marked(hi, matchSpans(hi, ['मे'])), 'ज़मीन [में]');
    });
  });

  group('queries (synthetic)', () {
    final idx = SearchIndex.build('en', {
      '2:3': 'Those who believe in the unseen and keep prayer established.',
      '1:2': 'All praise to Allah, the Lord of the worlds.',
      '2:2': 'This is the Book, no doubt; guidance for the pious.',
      '3:1': 'Alif Lam Mim.',
      '1:1': 'In the name of Allah, the Most Compassionate.',
      'title': 'not a verse',
    });

    test('all words must match, in any order', () {
      final r = idx.search('lord allah');
      expect(r.hits.map((h) => h.key), ['1:2']);
      expect(idx.search('allah').hits.map((h) => h.key), ['1:1', '1:2']);
      expect(idx.search('allah book').hits, isEmpty);
    });

    test('quoted phrase matches as a whole', () {
      expect(idx.search('"the lord"').hits.map((h) => h.key), ['1:2']);
      expect(idx.search('"lord the"').hits, isEmpty);
      expect(idx.search('“name of allah”').hits.map((h) => h.key), ['1:1']);
    });

    test('results are in surah/ayah order with spans', () {
      final r = idx.search('the');
      expect(r.hits.map((h) => h.key), ['1:1', '1:2', '2:2', '2:3']);
      expect(r.hits.first.spans, isNotEmpty);
    });

    test('scope limits to one surah', () {
      expect(idx.search('the', surah: 2).hits.map((h) => h.key), ['2:2', '2:3']);
      expect(idx.search('the', surah: 3).hits, isEmpty);
    });

    test('cap keeps the total', () {
      final many = SearchIndex.build('en', {
        for (var a = 1; a <= 286; a++) '2:$a': 'verse $a',
        for (var a = 1; a <= 200; a++) '3:$a': 'verse $a',
        for (var a = 1; a <= 176; a++) '4:$a': 'verse $a',
      });
      final r = many.search('verse');
      expect(r.total, 662);
      expect(r.hits.length, kSearchResultCap);
      expect(r.capped, isTrue);
      expect(r.hits.last.key, '4:${kSearchResultCap - 486}');
      expect(many.search('verse', limit: 3).hits.length, 3);
    });

    test('empty query', () {
      expect(idx.search('   ').isEmpty, isTrue);
      expect(idx.search('?!').isEmpty, isTrue);
    });
  });

  group('references and surah names', () {
    final idx = SearchIndex.build('en', {'2:255': 'Allah ...', '1:1': 'x'});

    test('2:255 and 2 255 give that verse', () {
      for (final q in ['2:255', '2 255', ' 2 : 255 ', '2.255']) {
        final r = idx.search(q);
        expect(r.hits.map((h) => h.key), ['2:255'], reason: q);
        expect(r.invalidReference, isFalse);
      }
    });

    test('invalid references', () {
      for (final q in ['115:1', '2:287', '0:1', '1:0']) {
        final r = idx.search(q);
        expect(r.hits, isEmpty, reason: q);
        expect(r.invalidReference, isTrue, reason: q);
      }
    });

    test('a valid reference without text still lists the verse', () {
      final r = idx.search('2:1');
      expect(r.hits.single.key, '2:1');
      expect(r.hits.single.text, '');
    });

    test('surah number and names', () {
      expect(idx.search('36').surahs.single.number, 36);
      expect(idx.search('115').surahs, isEmpty);
      for (final q in ['baqarah', 'Al-Baqarah', 'al baqarah', 'surah baqara',
          'البقرة']) {
        expect(idx.search(q).surahs.map((s) => s.number), contains(2),
            reason: q);
      }
      expect(idx.search('yasin').surahs.map((s) => s.number), contains(36));
      expect(idx.search('imran').surahs.map((s) => s.number), [3]);
      expect(idx.search('ta-ha').surahs.map((s) => s.number), contains(20));
      expect(idx.search('al').surahs, isEmpty);
    });
  });

  group('bundled Kanzul Iman', () {
    final en = bundled('en');
    final hi = bundled('hi');

    test('English index: build time, words, phrase, reference', () {
      if (en == null) return;
      final sw = Stopwatch()..start();
      final idx = SearchIndex.build('en', en);
      sw.stop();
      // ignore: avoid_print
      print('English index: ${idx.length} verses in ${sw.elapsedMilliseconds} ms');
      expect(idx.length, en.length);
      final keys = idx.search('worthy of worship').hits.map((h) => h.key);
      expect(keys, contains('2:255'));
      final ayat = idx.search('"neither drowsiness nor sleep"');
      expect(ayat.hits.map((h) => h.key), ['2:255']);
      final h = ayat.hits.single;
      expect(h.text.substring(h.spans.single.$1, h.spans.single.$2).toLowerCase(),
          'neither drowsiness nor sleep');
      expect(idx.search('2:255').hits.single.text, en['2:255']);
      final r = idx.search('allah');
      expect(r.total, greaterThan(kSearchResultCap));
      expect(r.hits.length, kSearchResultCap);
      final order = r.hits.map((h) => h.surah * 1000 + h.ayah).toList();
      expect(order, [...order]..sort());
      final sw2 = Stopwatch()..start();
      idx.search('the mercy of allah');
      // ignore: avoid_print
      print('English query: ${sw2.elapsedMilliseconds} ms');
    });

    test('Hindi index: nukta-insensitive search', () {
      if (hi == null) return;
      final sw = Stopwatch()..start();
      final idx = SearchIndex.build('hi', hi);
      // ignore: avoid_print
      print('Hindi index: ${idx.length} verses in ${sw.elapsedMilliseconds} ms');
      final a = idx.search('ज़िन्दा क़ाइम').hits.map((h) => h.key);
      final b = idx.search('जिन्दा काइम').hits.map((h) => h.key);
      expect(a, contains('2:255'));
      expect(b, a);
      expect(idx.search('माबूद').total, idx.search('मा’बूद').total);
      expect(idx.search('2:1').hits.single.text, '');
    });

    test('Arabic index ignores harakat', () {
      final repo = QuranRepo.instance;
      repo.parse(File('assets/data/pages.json').readAsStringSync());
      final sw = Stopwatch()..start();
      final idx = SearchIndex.build(kArabicSearchLang, arabicVerses(repo));
      // ignore: avoid_print
      print('Arabic index: ${idx.length} verses in ${sw.elapsedMilliseconds} ms');
      expect(idx.length, 6236);
      expect(idx.search('الحي القيوم').hits.map((h) => h.key), contains('2:255'));
      expect(idx.search('الحمد لله رب العلمين').hits.map((h) => h.key),
          contains('1:2'));
      // Ayah markers and their digits are not searchable text.
      expect(idx.search('٢٥٥').hits, isEmpty);
    });
  });
}
