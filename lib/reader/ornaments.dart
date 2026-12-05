import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Painters for the printed-Mushaf decorations: the page border, the surah
/// heading band and the Bismillah arch. All drawn in black on white so night
/// mode can simply invert the page.

const _ink = Color(0xFF111111);

/// Draws a lattice of small diamonds/rosettes in [color] over [rect].
void paintLattice(Canvas canvas, Rect rect, Color color, {double step = 18}) {
  canvas.save();
  canvas.clipRect(rect);
  final p = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  final dot = Paint()..color = color;
  final h = step / 2;
  var row = 0;
  for (var y = rect.top - step; y < rect.bottom + step; y += h, row++) {
    final off = row.isOdd ? h : 0.0;
    for (var x = rect.left - step + off; x < rect.right + step; x += step) {
      final path = Path()
        ..moveTo(x, y - h * 0.8)
        ..lineTo(x + h * 0.8, y)
        ..lineTo(x, y + h * 0.8)
        ..lineTo(x - h * 0.8, y)
        ..close();
      canvas.drawPath(path, p);
      canvas.drawCircle(Offset(x, y), 1.8, dot);
    }
  }
  canvas.restore();
}

/// Cartouche with ogee (pointed, curled) ends.
Path cartouchePath(Rect r) {
  final cy = r.center.dy;
  final e = r.height * 0.55; // length of the pointed ends
  final p = Path()
    ..moveTo(r.left, cy)
    ..cubicTo(r.left + e * 0.35, cy, r.left + e * 0.55, r.top,
        r.left + e, r.top)
    ..lineTo(r.right - e, r.top)
    ..cubicTo(r.right - e * 0.55, r.top, r.right - e * 0.35, cy, r.right, cy)
    ..cubicTo(r.right - e * 0.35, cy, r.right - e * 0.55, r.bottom,
        r.right - e, r.bottom)
    ..lineTo(r.left + e, r.bottom)
    ..cubicTo(
        r.left + e * 0.55, r.bottom, r.left + e * 0.35, cy, r.left, cy)
    ..close();
  return p;
}

class PageBorderPainter extends CustomPainter {
  final Rect outer;
  final double band;
  PageBorderPainter(this.outer, this.band);

  @override
  void paint(Canvas canvas, Size size) {
    final thick = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    final thin = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final inner = outer.deflate(band);
    canvas.drawRect(outer, thick);
    canvas.drawRect(outer.deflate(5), thin);
    canvas.drawRect(inner, thick);
    canvas.drawRect(inner.inflate(4), thin);

    // Chain ornament inside the band.
    final mid = outer.deflate(band / 2 + 1);
    final fill = Paint()..color = _ink;
    final stroke = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final s = band * 0.26;
    void motif(Offset c, bool horizontal) {
      final path = Path()
        ..moveTo(c.dx - s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy - s * 1.25, c.dx + s, c.dy)
        ..quadraticBezierTo(c.dx, c.dy + s * 1.25, c.dx - s, c.dy)
        ..close();
      canvas.save();
      if (!horizontal) {
        canvas.translate(c.dx, c.dy);
        canvas.rotate(math.pi / 2);
        canvas.translate(-c.dx, -c.dy);
      }
      canvas.drawPath(path, stroke);
      canvas.restore();
      canvas.drawCircle(c, s * 0.32, fill);
    }

    const step = 22.0;
    for (var x = mid.left + step; x < mid.right - step / 2; x += step) {
      motif(Offset(x, mid.top), true);
      motif(Offset(x, mid.bottom), true);
      canvas.drawCircle(Offset(x - step / 2, mid.top), 1.5, fill);
      canvas.drawCircle(Offset(x - step / 2, mid.bottom), 1.5, fill);
    }
    for (var y = mid.top + step; y < mid.bottom - step / 2; y += step) {
      motif(Offset(mid.left, y), false);
      motif(Offset(mid.right, y), false);
      canvas.drawCircle(Offset(mid.left, y - step / 2), 1.5, fill);
      canvas.drawCircle(Offset(mid.right, y - step / 2), 1.5, fill);
    }
    // Corner rosettes.
    for (final c in [mid.topLeft, mid.topRight, mid.bottomLeft, mid.bottomRight]) {
      canvas.drawCircle(c, band * 0.36, Paint()..color = Colors.white);
      canvas.drawCircle(c, band * 0.36, stroke);
      for (var k = 0; k < 8; k++) {
        final a = k * math.pi / 4;
        canvas.drawCircle(
            c + Offset(math.cos(a), math.sin(a)) * band * 0.2, 2.2, fill);
      }
      canvas.drawCircle(c, 3, fill);
    }
  }

  @override
  bool shouldRepaint(covariant PageBorderPainter old) =>
      old.outer != outer || old.band != band;
}

/// Black band with lattice and three white cartouches (surah heading).
class SurahHeaderPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final band = Rect.fromLTWH(0, 6, size.width, size.height - 12);
    canvas.drawRect(band, Paint()..color = _ink);
    paintLattice(canvas, band.deflate(8), Colors.white70, step: 20);
    final white = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawRect(band.deflate(5), white);

    final fill = Paint()..color = Colors.white;
    final edge = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    final edge2 = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    for (final r in cartoucheRects(size)) {
      final halo = cartouchePath(r.inflate(6));
      canvas.drawPath(halo, fill);
      canvas.drawPath(halo, edge2);
      final p = cartouchePath(r);
      canvas.drawPath(p, edge);
    }
  }

  /// Rects of the [right, center, left] cartouches.
  static List<Rect> cartoucheRects(Size size) {
    final h = size.height * 0.56;
    final cy = size.height / 2;
    final cw = size.width * 0.54;
    final sw = size.width * 0.19;
    return [
      Rect.fromCenter(
          center: Offset(size.width * 0.87, cy), width: sw, height: h),
      Rect.fromCenter(
          center: Offset(size.width / 2, cy), width: cw, height: h),
      Rect.fromCenter(
          center: Offset(size.width * 0.13, cy), width: sw, height: h),
    ];
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Lattice side panels with a white cusped arch for the Bismillah.
class BismillahPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = _ink);
    paintLattice(canvas, rect.deflate(6), Colors.white70, step: 20);

    final arch = Path()
      ..moveTo(w * 0.1, h)
      ..lineTo(w * 0.1, h * 0.62)
      ..cubicTo(w * 0.1, h * 0.36, w * 0.2, h * 0.3, w * 0.3, h * 0.3)
      ..lineTo(w * 0.41, h * 0.3)
      ..cubicTo(w * 0.46, h * 0.3, w * 0.47, h * 0.12, w * 0.5, h * 0.04)
      ..cubicTo(w * 0.53, h * 0.12, w * 0.54, h * 0.3, w * 0.59, h * 0.3)
      ..lineTo(w * 0.7, h * 0.3)
      ..cubicTo(w * 0.8, h * 0.3, w * 0.9, h * 0.36, w * 0.9, h * 0.62)
      ..lineTo(w * 0.9, h)
      ..close();
    canvas.drawPath(arch, Paint()..color = Colors.white);
    canvas.drawPath(
        arch,
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    // Inner outline.
    final m = Matrix4.identity()
      ..translateByDouble(w * 0.5, h, 0, 1)
      ..scaleByDouble(0.965, 0.9, 1, 1)
      ..translateByDouble(-w * 0.5, -h, 0, 1);
    canvas.drawPath(
        arch.transform(m.storage),
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4);
    // Finial on the arch tip.
    canvas.drawCircle(Offset(w * 0.5, h * 0.04), 4, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Decorative block for the blank areas of the two opening pages: a lattice
/// field with a white eight-pointed medallion in the middle.
class OrnamentPanelPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = _ink);
    paintLattice(canvas, rect.deflate(10), Colors.white60, step: 22);
    final white = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5;
    canvas.drawRect(rect.deflate(6), white);

    final c = rect.center;
    final r = math.min(size.width, size.height) * 0.36;
    Path star(double rad, double inner) {
      final p = Path();
      for (var k = 0; k < 16; k++) {
        final a = -math.pi / 2 + k * math.pi / 8;
        final rr = k.isEven ? rad : rad * inner;
        final pt = c + Offset(math.cos(a), math.sin(a)) * rr;
        k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
      }
      return p..close();
    }

    canvas.drawPath(star(r * 1.08, 0.78), Paint()..color = Colors.white);
    canvas.drawPath(
        star(r, 0.78),
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
    canvas.drawCircle(
        c,
        r * 0.62,
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);
    final petal = Paint()..color = _ink;
    for (var k = 0; k < 8; k++) {
      final a = k * math.pi / 4;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(a);
      final p = Path()
        ..moveTo(0, -r * 0.08)
        ..quadraticBezierTo(r * 0.12, -r * 0.3, 0, -r * 0.5)
        ..quadraticBezierTo(-r * 0.12, -r * 0.3, 0, -r * 0.08)
        ..close();
      canvas.drawPath(p, petal);
      canvas.restore();
    }
    canvas.drawCircle(c, r * 0.07, petal);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Horizontal rules between text lines.
class LineRulesPainter extends CustomPainter {
  final List<bool> isText; // per slot
  final double lineH;
  LineRulesPainter(this.isText, this.lineH);

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = _ink
      ..strokeWidth = 1.6;
    for (var i = 1; i < isText.length; i++) {
      if (isText[i] || isText[i - 1]) {
        final y = i * lineH;
        canvas.drawLine(Offset(0, y), Offset(size.width, y), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant LineRulesPainter old) =>
      old.lineH != lineH || old.isText.length != isText.length;
}
