import 'dart:convert';

import 'package:flutter/services.dart';

import 'juz_meta.dart';
import 'surah_meta.dart';

enum LineKind { text, surahHeader, bismillah, empty }

class PageLine {
  final LineKind kind;
  final List<String> units;
  final bool justify;
  final bool highlight;
  final int surah;
  const PageLine(this.kind,
      {this.units = const [],
      this.justify = false,
      this.highlight = false,
      this.surah = 0});

  factory PageLine.fromJson(Map<String, dynamic> j) {
    switch (j['k']) {
      case 't':
        return PageLine(LineKind.text,
            units: (j['u'] as List).cast<String>(),
            justify: j['j'] == 1,
            highlight: j['h'] == 1);
      case 's':
        return PageLine(LineKind.surahHeader, surah: j['s'] as int);
      case 'b':
        return const PageLine(LineKind.bismillah);
      default:
        return const PageLine(LineKind.empty);
    }
  }
}

class MushafPageData {
  final int number; // 1-based
  final int firstSurah, firstAyah, lastSurah, lastAyah;
  final List<PageLine> lines;
  const MushafPageData(this.number, this.firstSurah, this.firstAyah,
      this.lastSurah, this.lastAyah, this.lines);

  int get juz => juzOf(lastSurah, lastAyah);
  SurahInfo get surah => kSurahs[lastSurah - 1];

  /// All ayahs on this page in reading order, as (surah, ayah).
  List<(int, int)> get ayahs {
    final out = <(int, int)>[];
    var s = firstSurah, a = firstAyah;
    while (true) {
      out.add((s, a));
      if (s == lastSurah && a == lastAyah) break;
      a++;
      if (a > kSurahs[s - 1].ayahs) {
        s++;
        a = 1;
      }
      if (s > 114) break;
    }
    return out;
  }
}

class QuranRepo {
  QuranRepo._();
  static final QuranRepo instance = QuranRepo._();

  List<MushafPageData> pages = const [];
  final List<int> _surahStart = List.filled(115, 1);
  final List<int> _juzStart = List.filled(31, 1);

  int get pageCount => pages.length;
  bool get loaded => pages.isNotEmpty;

  Future<void> load() async {
    if (loaded) return;
    final raw = await rootBundle.loadString('assets/data/pages.json');
    parse(raw);
  }

  void parse(String raw) {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final list = data['pages'] as List;
    final out = <MushafPageData>[];
    for (var i = 0; i < list.length; i++) {
      final p = list[i] as Map<String, dynamic>;
      final a = (p['a'] as List).cast<int>();
      final z = (p['z'] as List).cast<int>();
      out.add(MushafPageData(
        i + 1,
        a[0],
        a[1],
        z[0],
        z[1],
        [
          for (final l in p['l'] as List)
            PageLine.fromJson(l as Map<String, dynamic>)
        ],
      ));
    }
    pages = out;
    for (final s in kSurahs) {
      _surahStart[s.number] = pageOfAyah(s.number, 1);
    }
    for (final j in kJuz) {
      _juzStart[j.number] = pageOfAyah(j.surah, j.ayah);
    }
  }

  int surahStartPage(int surah) => _surahStart[surah];
  int juzStartPage(int juz) => _juzStart[juz];

  /// Page (1-based) that contains the given ayah.
  int pageOfAyah(int surah, int ayah) {
    var lo = 0, hi = pages.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      final p = pages[mid];
      final afterEnd = surah > p.lastSurah ||
          (surah == p.lastSurah && ayah > p.lastAyah);
      if (afterEnd) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo + 1;
  }
}
