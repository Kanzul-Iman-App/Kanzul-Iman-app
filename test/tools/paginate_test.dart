// Generates assets/data/pages.json — the fixed Mushaf pagination.
// Run:  flutter test test/tools/paginate_test.dart
//
// Words are measured with Flutter's own text engine and the bundled
// DigitalKhatt IndoPak font, using the geometry in MushafLayout, so the app
// renders every line exactly as it was measured here.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/juz_meta.dart';
import 'package:holy_quran/data/surah_meta.dart';
import 'package:holy_quran/reader/layout.dart';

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

void main() {
  test('paginate', () async {
    final fontBytes =
        File('assets/fonts/DigitalKhattIndoPak.otf').readAsBytesSync();
    final loader = FontLoader(MushafLayout.fontFamily)
      ..addFont(Future.value(ByteData.view(fontBytes.buffer)));
    await loader.load();

    final Map<String, dynamic> quran = jsonDecode(
        File('assets/data/quran_indopak.json').readAsStringSync());

    final style = const TextStyle(
        fontFamily: MushafLayout.fontFamily, fontSize: MushafLayout.fontSize);
    final widthCache = <String, double>{};
    double measure(String s) => widthCache.putIfAbsent(s, () {
          final tp = TextPainter(
              text: TextSpan(text: s, style: style),
              textDirection: TextDirection.rtl)
            ..layout();
          return tp.width;
        });

    final juzStarts = {for (final j in kJuz.skip(1)) '${j.surah}:${j.ayah}'};

    const L = MushafLayout.linesPerPage;
    final pages = <Map<String, dynamic>>[];
    var lines = <Map<String, dynamic>>[];
    List<int>? first; // first ayah on current page
    List<int>? last;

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
      pages.add({'a': first, 'z': last, 'l': lines});
      lines = [];
      first = null;
    }

    void addLine(Map<String, dynamic> line) {
      if (lines.length >= L) pushPage();
      lines.add(line);
    }

    for (final s in kSurahs) {
      // Build break units: a word plus any following stand-alone marks and
      // the ayah-end marker, so a line never starts with a marker.
      final units = <({String text, int ayah, bool juzStart})>[];
      for (var a = 1; a <= s.ayahs; a++) {
        final text = (quran['${s.number}:$a'] as String).trim();
        var firstOfAyah = true;
        for (final tok in text.split(RegExp(r'\s+'))) {
          if (tok.isEmpty) continue;
          if (units.isNotEmpty && _isAttachToken(tok) && !firstOfAyah) {
            final u = units.removeLast();
            units.add((text: '${u.text} $tok', ayah: u.ayah, juzStart: u.juzStart));
          } else {
            units.add((
              text: tok,
              ayah: a,
              juzStart: firstOfAyah && juzStarts.contains('${s.number}:$a')
            ));
          }
          firstOfAyah = false;
        }
      }

      // Greedy line breaking (forced break before a juz start).
      final textLines = <Map<String, dynamic>>[];
      var cur = <String>[];
      var curW = 0.0;
      var curA0 = 1, curA1 = 1;
      var curHi = false;
      void flush({required bool full}) {
        if (cur.isEmpty) return;
        textLines.add({
          'k': 't',
          'u': cur,
          if (full) 'j': 1,
          if (curHi) 'h': 1,
          '_a0': curA0,
          '_a1': curA1,
        });
        cur = <String>[];
        curW = 0;
        curHi = false;
      }

      for (final u in units) {
        final w = measure(u.text);
        if (u.juzStart) flush(full: false);
        final need = cur.isEmpty ? w : curW + MushafLayout.minGap + w;
        if (cur.isNotEmpty && need > MushafLayout.lineWidth) {
          flush(full: true);
        }
        if (cur.isEmpty) {
          curA0 = u.ayah;
          if (u.juzStart) curHi = true;
        }
        curW = cur.isEmpty ? w : curW + MushafLayout.minGap + w;
        cur.add(u.text);
        curA1 = u.ayah;
      }
      flush(full: false);

      // Surah heading.
      final headerSlots = (s.number == 1 || s.number == 9) ? 1 : 2;
      if (s.number == 2) pushPage(center: true); // Al-Fatihah on its own page
      if (lines.length + headerSlots + 1 > L) {
        while (lines.length < L) {
          lines.add({'k': 'e'});
        }
        pushPage();
      }
      addLine({'k': 's', 's': s.number});
      if (headerSlots == 2) addLine({'k': 'b'});

      for (var i = 0; i < textLines.length; i++) {
        final tl = textLines[i];
        if (lines.length >= L) pushPage();
        final a0 = tl.remove('_a0') as int;
        final a1 = tl.remove('_a1') as int;
        first ??= [s.number, a0];
        last = [s.number, a1];
        lines.add(tl);
        // Page 2 (opening of Al-Baqarah) is a short decorated page.
        if (s.number == 2 && pages.length == 1 && lines.length == 8) {
          pushPage(center: true);
        }
      }
    }
    pushPage();

    // Pad the final page.
    final out = {'v': 1, 'pages': pages};
    File('assets/data/pages.json').writeAsStringSync(jsonEncode(out));
    // Report.
    var maxW = 0.0;
    for (final w in widthCache.values) {
      if (w > maxW) maxW = w;
    }
    // ignore: avoid_print
    print('pages=${pages.length} uniqueUnits=${widthCache.length} '
        'maxUnitW=${maxW.toStringAsFixed(1)} lineW=${MushafLayout.lineWidth}');
    for (final j in kJuz) {
      final p = pages.indexWhere((pg) {
        final z = pg['z'] as List;
        return (z[0] as int) > j.surah ||
            (z[0] == j.surah && (z[1] as int) >= j.ayah);
      });
      // ignore: avoid_print
      print('juz ${j.number} -> page ${p + 1}');
    }
  }, timeout: const Timeout(Duration(minutes: 10)));
}
