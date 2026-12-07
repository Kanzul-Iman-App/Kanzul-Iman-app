import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/translation/translation_data.dart';
import 'package:holy_quran/features/translation/translation_search.dart';

void main() {
  // ज़मीन with the precomposed U+095B, and with ज + nukta (U+091C U+093C).
  const precomposed = 'ज़मीन';
  const decomposed = 'ज़मीन';

  test('precomposed nukta letters fold like the decomposed forms', () {
    expect(normalizeForSearch(precomposed), normalizeForSearch(decomposed));
    expect(normalizeForSearch(precomposed), normalizeForSearch('जमीन'));
    const pairs = {
      0x958: 'क़', 0x959: 'ख़', 0x95A: 'ग़',
      0x95B: 'ज़', 0x95C: 'ड़', 0x95D: 'ढ़',
      0x95E: 'फ़', 0x95F: 'य़', 0x929: 'ऩ',
      0x931: 'ऱ', 0x934: 'ऴ',
    };
    pairs.forEach((c, d) {
      expect(normalizeForSearch(String.fromCharCode(c)), normalizeForSearch(d),
          reason: c.toRadixString(16));
    });
  });

  test('highlight spans cover the precomposed letter', () {
    const text = 'यह $precomposed है';
    final spans = matchSpans(text, [normalizeForSearch(decomposed)]);
    expect(spans, [(3, 7)]);
    expect(text.substring(spans.first.$1, spans.first.$2), precomposed);
  });

  test('query typed with U+095B finds the same Hindi verses', () {
    final info = kTranslations.firstWhere((t) => t.languageCode == 'hi');
    final f = File(info.asset);
    if (!f.existsSync()) return;
    final verses = TranslationStore.parse(info, f.readAsStringSync()).verses;
    final idx = SearchIndex.build('hi', verses);
    final a = idx.search(precomposed, limit: 100000);
    final b = idx.search(decomposed, limit: 100000);
    expect(b.total, greaterThan(0));
    expect(a.total, b.total);
    expect(a.hits.map((h) => h.key).toList(), b.hits.map((h) => h.key).toList());
  });
}
