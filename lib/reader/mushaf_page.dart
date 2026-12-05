import 'package:flutter/material.dart';

import '../data/juz_meta.dart';
import '../data/quran_repo.dart';
import '../data/surah_meta.dart';
import '../ui/theme.dart';
import 'layout.dart';
import 'ornaments.dart';

const _bismillah = 'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ';

/// Arabic-Indic number in the system font (the Mushaf font's digits are the
/// tiny ayah-marker digits and it has no parentheses).
TextSpan numSpan(int n, double size, {bool parens = false}) => TextSpan(
      text: parens ? '(${arabicNum(n)})' : arabicNum(n),
      style: TextStyle(
        fontFamily: 'Roboto',
        fontFamilyFallback: const [kArabicFallbackFamily],
        fontSize: size,
        color: Colors.black,
        fontWeight: FontWeight.w600,
        height: 1.0,
      ),
    );

/// One printed Mushaf page, laid out in the fixed virtual size of
/// [MushafLayout] and scaled to whatever box it is given.
class MushafPage extends StatelessWidget {
  final MushafPageData page;
  const MushafPage({super.key, required this.page});

  static const _text = TextStyle(
    fontFamily: MushafLayout.fontFamily,
    fontSize: MushafLayout.fontSize,
    color: Color(0xFF000000),
    height: 1.25,
    leadingDistribution: TextLeadingDistribution.even,
  );

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox(
          width: MushafLayout.pageW,
          height: MushafLayout.pageH,
          child: _content(),
        ),
      ),
    );
  }

  Widget _content() {
    const L = MushafLayout.linesPerPage;
    final lines = page.lines;
    final juz = kJuz[page.juz - 1];
    final surah = page.surah;
    final isText = [
      for (var i = 0; i < L; i++)
        i < lines.length && lines[i].kind == LineKind.text
    ];

    return Stack(children: [
      // Header strip (none on the title page).
      if (!page.isTitle) Positioned(
        left: MushafLayout.frameLeft + 24,
        right: MushafLayout.sideMargin + 24,
        top: 0,
        height: MushafLayout.headerH,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(children: [
            Expanded(
                child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${juz.nameAr} ', style: _header),
                      numSpan(juz.number, 34),
                    ]),
                    textAlign: TextAlign.start)),
            Text.rich(numSpan(page.number, 36)),
            Expanded(
                child: Text.rich(
                    TextSpan(children: [
                      TextSpan(text: '${surah.nameAr} ', style: _header),
                      numSpan(surah.number, 34),
                    ]),
                    textAlign: TextAlign.end)),
          ]),
        ),
      ),
      // Vertical juz label in the side margin.
      if (!page.isTitle) Positioned(
        right: 0,
        width: MushafLayout.sideMargin,
        top: MushafLayout.frameTop + 40,
        height: 560,
        child: RotatedBox(
          quarterTurns: 1,
          child: Center(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(
                    text: 'الجزء ${kJuzOrdinalAr[juz.number - 1]} ',
                    style: _side),
                numSpan(juz.number, 28, parens: true),
              ]),
              textDirection: TextDirection.rtl,
              maxLines: 1,
            ),
          ),
        ),
      ),
      // Border.
      Positioned.fill(
        child: CustomPaint(
          painter: PageBorderPainter(
            const Rect.fromLTRB(MushafLayout.frameLeft, MushafLayout.frameTop,
                MushafLayout.frameRight, MushafLayout.frameBottom),
            MushafLayout.border,
          ),
        ),
      ),
      // Lines.
      Positioned(
        left: MushafLayout.textLeft,
        top: MushafLayout.textTop,
        width: MushafLayout.textRight - MushafLayout.textLeft,
        height: MushafLayout.textBottom - MushafLayout.textTop,
        child: CustomPaint(
          painter: LineRulesPainter(isText, MushafLayout.lineH),
          child: Column(children: _slots(lines)),
        ),
      ),
    ]);
  }

  /// Builds the 13 line slots. On the two opening pages, runs of empty slots
  /// become ornamental panels, as in printed Mushafs.
  List<Widget> _slots(List<PageLine> lines) {
    const L = MushafLayout.linesPerPage;
    final opening = page.number <= 3; // title, Al-Fatihah, Al-Baqarah
    final out = <Widget>[];
    var i = 0;
    while (i < L) {
      final empty = i >= lines.length || lines[i].kind == LineKind.empty;
      if (opening && empty) {
        var j = i;
        while (j < L && (j >= lines.length || lines[j].kind == LineKind.empty)) {
          j++;
        }
        out.add(SizedBox(
          width: double.infinity,
          height: MushafLayout.lineH * (j - i),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: CustomPaint(
                size: Size.infinite, painter: OrnamentPanelPainter()),
          ),
        ));
        i = j;
        continue;
      }
      out.add(SizedBox(
        width: double.infinity,
        height: MushafLayout.lineH,
        child: i < lines.length ? _line(lines[i]) : null,
      ));
      i++;
    }
    return out;
  }

  static const _header = TextStyle(
    fontFamily: MushafLayout.fontFamily,
    fontSize: 46,
    color: Colors.black,
    height: 1.2,
  );
  static const _side = TextStyle(
    fontFamily: MushafLayout.fontFamily,
    fontSize: 38,
    color: Colors.black,
  );

  Widget _line(PageLine l) {
    switch (l.kind) {
      case LineKind.empty:
        return const SizedBox.shrink();
      case LineKind.bismillah:
        return CustomPaint(
          painter: BismillahPainter(),
          child: const Align(
            alignment: Alignment(0, 0.75),
            child: Text(_bismillah,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: MushafLayout.fontFamily,
                  fontSize: 50,
                  color: Colors.black,
                  height: 1.0,
                )),
          ),
        );
      case LineKind.surahHeader:
        return _SurahHeader(kSurahs[l.surah - 1]);
      case LineKind.title:
        return CustomPaint(
          painter: BismillahPainter(),
          child: const Align(
            alignment: Alignment(0, 0.6),
            child: Text('اَلْقُرْاٰنُ الْكَرِيْمُ',
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontFamily: MushafLayout.fontFamily,
                  fontSize: 62,
                  color: Colors.black,
                  height: 1.0,
                )),
          ),
        );
      case LineKind.text:
        return _textLine(l);
    }
  }

  Widget _textLine(PageLine l) {
    final style = l.highlight ? _text.copyWith(color: Colors.white) : _text;
    final words = [
      for (final u in l.units)
        Text(u,
            style: style,
            textDirection: TextDirection.rtl,
            softWrap: false,
            overflow: TextOverflow.visible),
    ];
    final Widget row;
    if (l.justify && words.length > 1) {
      row = Row(
        textDirection: TextDirection.rtl,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: words,
      );
    } else {
      // Short (unjustified) line: centred with comfortable spacing, scaled
      // down if the wider spacing would not fit.
      row = FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          textDirection: TextDirection.rtl,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < words.length; i++) ...[
              if (i > 0) const SizedBox(width: MushafLayout.minGap * 1.8),
              words[i],
            ]
          ],
        ),
      );
    }
    // The text is laid out wider by 1/scaleX and condensed back, exactly as
    // the pagination tool measured it.
    final x = page.scaleX;
    final content = LayoutBuilder(
      builder: (context, c) => FittedBox(
        fit: BoxFit.fill,
        child: SizedBox(
          width: c.maxWidth / x,
          height: c.maxHeight,
          child: Padding(
            padding:
                EdgeInsets.symmetric(horizontal: MushafLayout.linePad / x),
            child: Align(alignment: const Alignment(0, 0.25), child: row),
          ),
        ),
      ),
    );
    if (!l.highlight) return content;
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      color: const Color(0xFF2B2B2B),
      child: content,
    );
  }
}

class _SurahHeader extends StatelessWidget {
  final SurahInfo s;
  const _SurahHeader(this.s);

  static const _st = TextStyle(
    fontFamily: MushafLayout.fontFamily,
    color: Colors.black,
    height: 1.0,
  );

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final size = Size(c.maxWidth, c.maxHeight);
      final rects = SurahHeaderPainter.cartoucheRects(size);
      Widget at(Rect r, List<InlineSpan> spans) => Positioned.fromRect(
            rect: r,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 26),
                  child: Text.rich(TextSpan(children: spans),
                      textDirection: TextDirection.rtl),
                ),
              ),
            ),
          );
      return CustomPaint(
        painter: SurahHeaderPainter(),
        child: Stack(children: [
          at(rects[0], [
            TextSpan(text: 'اٰيَاتُهَا ', style: _st.copyWith(fontSize: 34)),
            numSpan(s.ayahs, 26),
          ]),
          at(rects[1], [
            numSpan(s.number, 30, parens: true),
            TextSpan(
                text:
                    ' سُوْرَةُ ${s.nameAr} ${s.meccan ? 'مَكِّيَّةٌ' : 'مَدَنِيَّةٌ'}',
                style: _st.copyWith(fontSize: 42)),
          ]),
          at(rects[2], [
            TextSpan(text: 'رَقْمُهَا ', style: _st.copyWith(fontSize: 34)),
            numSpan(s.number, 26),
          ]),
        ]),
      );
    });
  }
}
