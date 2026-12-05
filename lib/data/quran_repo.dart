import 'dart:convert';

import 'package:flutter/services.dart';

import 'juz_meta.dart';
import 'surah_meta.dart';

enum LineKind { text, surahHeader, bismillah, title, empty }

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
      case 'T':
        return const PageLine(LineKind.title);
      default:
        return const PageLine(LineKind.empty);
    }
  }
}

class MushafPageData {
  final int number; // 1-based
  final int firstSurah, firstAyah, lastSurah, lastAyah;
  final List<PageLine> lines;

  /// Horizontal condensing of the text, chosen per juz so that every juz
  /// fills exactly 28 pages.
  final double scaleX;

  /// The decorated title page before Al-Fatihah. It carries Al-Waqi'ah
  /// 56:77-80 but is not part of the reading order.
  final bool isTitle;

  const MushafPageData(this.number, this.firstSurah, this.firstAyah,
      this.lastSurah, this.lastAyah, this.lines,
      {this.scaleX = 1, this.isTitle = false});

  int get juz => isTitle ? 1 : juzOf(lastSurah, lastAyah);
  SurahInfo get surah => kSurahs[lastSurah - 1];

  /// Ayahs recited for this page: its own, or 56:77-80 on the title page.
  List<(int, int)> get recitedAyahs =>
      isTitle ? const [(56, 77), (56, 78), (56, 79), (56, 80)] : ayahs;

  /// All ayahs on this page in reading order, as (surah, ayah).
  List<(int, int)> get ayahs {
    if (isTitle) return const [];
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
      final title = p['t'] == 1;
      // The title page sorts before 1:1 (it "ends" at 1:0).
      final a = title ? const [1, 0] : (p['a'] as List).cast<int>();
      final z = title ? const [1, 0] : (p['z'] as List).cast<int>();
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
        scaleX: (p['x'] as num?)?.toDouble() ?? 1,
        isTitle: title,
      ));
    }
    pages = out;
    _ayahText = null;
    for (final s in kSurahs) {
      _surahStart[s.number] = pageOfAyah(s.number, 1);
    }
    for (final j in kJuz) {
      _juzStart[j.number] = pageOfAyah(j.surah, j.ayah);
    }
  }

  List<List<String>>? _ayahText;

  /// Arabic text of one ayah, ending with its ayah marker. Rebuilt from the
  /// page lines, where every ayah ends with exactly one marker.
  String ayahText(int surah, int ayah) {
    final all = _ayahText ??= _buildAyahText();
    return all[surah - 1][ayah - 1];
  }

  List<List<String>> _buildAyahText() {
    final out = [for (final s in kSurahs) List.filled(s.ayahs, '')];
    var s = 1, a = 1;
    final buf = <String>[];
    for (final p in pages) {
      if (p.isTitle) continue;
      for (final l in p.lines) {
        if (l.kind != LineKind.text) continue;
        for (final u in l.units) {
          buf.add(u);
          if (!u.contains('۝')) continue;
          if (s <= 114) out[s - 1][a - 1] = buf.join(' ');
          buf.clear();
          a++;
          if (s <= 114 && a > kSurahs[s - 1].ayahs) {
            s++;
            a = 1;
          }
        }
      }
    }
    return out;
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
