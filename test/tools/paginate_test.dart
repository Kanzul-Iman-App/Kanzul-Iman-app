// Generates assets/data/pages.json — the fixed Mushaf pagination.
// Run:  flutter test test/tools/paginate_test.dart
//
// The layout follows the classic 13-line Indo-Pak Mushaf: page 1 is a title
// page, Al-Fatihah is page 2, Al-Baqarah begins on page 3, and every juz
// starts at the top of a page and fills exactly 28 pages (juz n begins on
// page 28(n-1)+1). Juz 30 keeps the compression of its neighbours.
//
// To make each juz fit its 28 pages, the text is condensed horizontally by a
// per-juz factor, found by binary search and stored per page as 'x'. Words
// are measured with Flutter's own text engine and the bundled DigitalKhatt
// IndoPak font, using the geometry in MushafLayout, so the app renders every
// line exactly as it was measured here.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/juz_meta.dart';
import 'package:holy_quran/data/surah_meta.dart';
import 'package:holy_quran/reader/layout.dart';

const _pagesPerJuz = 28;

bool _isAttachToken(String t) {
  if (t.contains('۝')) return true; // ayah-end marker (with number)
  for (final r in t.runes) {
    final mark = (r >= 0x0610 && r <= 0x061A) ||
        (r >= 0x064B && r <= 0x065F) ||
        r == 0x0670 ||
        (r >= 0x06D6 && r <= 0x06ED) ||
        (r >= 0x08D3 && r <= 0x08FF);
    if (!mark) return false;
  }
  return true;
}

/// A surah heading (unit == null) or one break unit of text.
typedef _Item = ({int surah, int ayah, String? unit, bool juzStart});

void main() {
  test('paginate', () async {
    final fontBytes =
        File('assets/fonts/DigitalKhattIndoPak.otf').readAsBytesSync();
    final loader = FontLoader(MushafLayout.fontFamily)
      ..addFont(Future.value(ByteData.view(fontBytes.buffer)));
    await loader.load();

    final Map<String, dynamic> quran = jsonDecode(
        File('assets/data/quran_indopak.json').readAsStringSync());

    const style = TextStyle(
        fontFamily: MushafLayout.fontFamily, fontSize: MushafLayout.fontSize);
    final widthCache = <String, double>{};
    double measure(String s) => widthCache.putIfAbsent(s, () {
          final tp = TextPainter(
              text: TextSpan(text: s, style: style),
              textDirection: TextDirection.rtl)
            ..layout();
          return tp.width;
        });

    // ---- Split the text into one item list per juz.
    final juzStarts = {for (final j in kJuz.skip(1)) '${j.surah}:${j.ayah}'};
    final segments = <List<_Item>>[[]];
    for (final s in kSurahs) {
      if (juzStarts.contains('${s.number}:1')) segments.add([]);
      segments.last.add((surah: s.number, ayah: 0, unit: null, juzStart: false));
      for (var a = 1; a <= s.ayahs; a++) {
        final start = juzStarts.contains('${s.number}:$a');
        if (start && a != 1) segments.add([]);
        final seg = segments.last;
        final text = (quran['${s.number}:$a'] as String).trim();
        var firstOfAyah = true;
        for (final tok in text.split(RegExp(r'\s+'))) {
          if (tok.isEmpty) continue;
          // Stand-alone marks and the ayah-end marker stay with the word
          // before them, so a line never starts with a marker.
          if (!firstOfAyah && _isAttachToken(tok)) {
            final u = seg.removeLast();
            seg.add((
              surah: u.surah,
              ayah: u.ayah,
              unit: '${u.unit} $tok',
              juzStart: u.juzStart
            ));
          } else {
            seg.add((
              surah: s.number,
              ayah: a,
              unit: tok,
              juzStart: firstOfAyah && start
            ));
          }
          firstOfAyah = false;
        }
      }
    }
    expect(segments.length, 30);

    const L = MushafLayout.linesPerPage;

    /// Lays out one juz with the text condensed by [x].
    List<Map<String, dynamic>> layout(List<_Item> items, double x,
        {required bool opening}) {
      final maxW = MushafLayout.lineWidth / x;
      final pages = <Map<String, dynamic>>[];
      var lines = <Map<String, dynamic>>[];
      List<int>? first, last;

      void pushPage({bool center = false}) {
        if (lines.isEmpty) return;
        if (center) {
          final pad = L - lines.length;
          final top = pad ~/ 2;
          lines = [
            for (var i = 0; i < top; i++) {'k': 'e'},
            ...lines,
            for (var i = 0; i < pad - top; i++) {'k': 'e'},
          ];
        }
        pages.add({'a': first, 'z': last, 'x': x, 'l': lines});
        lines = [];
        first = null;
      }

      var cur = <String>[];
      var curW = 0.0;
      var curS = 1, curA0 = 1, curA1 = 1;
      var curHi = false;
      void flushLine({required bool full}) {
        if (cur.isEmpty) return;
        if (lines.length >= L) pushPage();
        first ??= [curS, curA0];
        last = [curS, curA1];
        lines.add({
          'k': 't',
          'u': cur,
          if (full) 'j': 1,
          if (curHi) 'h': 1,
        });
        cur = <String>[];
        curW = 0;
        curHi = false;
        // The opening of Al-Baqarah is a short decorated page.
        if (opening && curS == 2 && pages.length == 1 && lines.length == 8) {
          pushPage(center: true);
        }
      }

      for (final it in items) {
        final unit = it.unit;
        if (unit == null) {
          // Surah heading: needs its slots plus one line of text.
          flushLine(full: false);
          if (opening && it.surah == 2) pushPage(center: true); // Al-Fatihah
          final slots = (it.surah == 1 || it.surah == 9) ? 1 : 2;
          if (lines.length + slots + 1 > L) {
            while (lines.length < L) {
              lines.add({'k': 'e'});
            }
            pushPage();
          }
          lines.add({'k': 's', 's': it.surah});
          if (slots == 2) lines.add({'k': 'b'});
          continue;
        }
        final w = measure(unit);
        if (cur.isNotEmpty && curW + MushafLayout.minGap + w > maxW) {
          flushLine(full: true);
        }
        if (cur.isEmpty) {
          curS = it.surah;
          curA0 = it.ayah;
          curHi = it.juzStart;
        }
        curW = cur.isEmpty ? w : curW + MushafLayout.minGap + w;
        cur.add(unit);
        curA1 = it.ayah;
      }
      flushLine(full: false);
      pushPage();
      return pages;
    }

    /// Largest condensing factor (4 decimals) that fits [items] in [target]
    /// pages.
    double fit(List<_Item> items, int target, {required bool opening}) {
      int count(double x) => layout(items, x, opening: opening).length;
      var lo = 0.4, hi = 1.15;
      if (count(hi) <= target) return hi;
      expect(count(lo), lessThanOrEqualTo(target));
      for (var i = 0; i < 40; i++) {
        final mid = (lo + hi) / 2;
        if (count(mid) <= target) {
          lo = mid;
        } else {
          hi = mid;
        }
      }
      return (lo * 10000).floorToDouble() / 10000;
    }

    final scales = <double>[];
    final pages = <Map<String, dynamic>>[];
    for (var j = 0; j < 30; j++) {
      final opening = j == 0;
      double x;
      if (j < 29) {
        // Juz 1 shares its 28 pages with the title page.
        x = fit(segments[j], opening ? _pagesPerJuz - 1 : _pagesPerJuz,
            opening: opening);
      } else {
        final sorted = [...scales]..sort();
        x = sorted[sorted.length ~/ 2];
      }
      scales.add(x);
      final out = layout(segments[j], x, opening: opening);
      // Fill the last page of the juz so the next juz starts on a new page.
      final lastLines = out.last['l'] as List;
      while (lastLines.length < L) {
        lastLines.add({'k': 'e'});
      }
      pages.addAll(out);
    }

    // Title page: "It is indeed a noble Quran ..." (Al-Waqi'ah 56:77-80).
    final title = <String, dynamic>{
      't': 1,
      'x': scales.first,
      'l': [
        for (var i = 0; i < 3; i++) {'k': 'e'},
        {'k': 'T'},
        for (var i = 0; i < 3; i++) {'k': 'e'},
        for (var a = 77; a <= 80; a++)
          {'k': 't', 'u': (quran['56:$a'] as String).trim().split(RegExp(r'\s+'))},
        for (var i = 0; i < 2; i++) {'k': 'e'},
      ],
    };
    pages.insert(0, title);

    File('assets/data/pages.json')
        .writeAsStringSync(jsonEncode({'v': 2, 'pages': pages}));

    // Report.
    // ignore: avoid_print
    print('pages=${pages.length} fontSize=${MushafLayout.fontSize}');
    // ignore: avoid_print
    print('x per juz: ${scales.map((x) => x.toStringAsFixed(3)).join(' ')}');
    for (final j in kJuz) {
      final p = pages.indexWhere((pg) {
        final z = pg['z'] as List?;
        if (z == null) return false;
        return (z[0] as int) > j.surah ||
            (z[0] == j.surah && (z[1] as int) >= j.ayah);
      });
      // ignore: avoid_print
      print('juz ${j.number} -> page ${p + 1}');
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
