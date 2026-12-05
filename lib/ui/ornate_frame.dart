import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/material.dart';

import 'theme.dart';

/// Insets of the inner panel (where buttons / lists live) inside the
/// ornamental frame, in logical pixels.
const EdgeInsets kFrameContentInsets = EdgeInsets.fromLTRB(43, 49, 43, 51);

/// Light-blue page with an engraved navy filigree border: lobed corner
/// cartouches with long arms, domed medallions at the top and bottom, stacked
/// medallions on both sides, a ruled outer border and a rounded inner border
/// around the content panel.
class OrnateFramePainter extends CustomPainter {
  const OrnateFramePainter();

  static const _ink = Color(0xFF0B3A85);

  // Geometry (logical pixels).
  static const _sideRuleX = 27.7;
  static const _topRuleY = 31.3;
  static const _bottomShift = 2.9; // bottom rule sits a little higher up
  static const _inner = EdgeInsets.fromLTRB(37.2, 42.7, 37.2, 44.8);

  static final Paint _fill = Paint()..color = _ink;
  static Paint _line(double w) => Paint()
    ..color = _ink
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.light);

    final armX = math.min(136.0, w / 2 - 66); // corner arm reach along top
    final armY = math.min(166.0, h / 2 - 20); // and down the sides

    // Outer rules.
    final rule = _line(1.5);
    canvas.drawLine(Offset(armX - 30, _topRuleY), Offset(w - armX + 30, _topRuleY), rule);
    final by = h - _bottomShift - _topRuleY;
    canvas.drawLine(Offset(armX - 30, by), Offset(w - armX + 30, by), rule);
    for (final x in [_sideRuleX, w - _sideRuleX]) {
      canvas.drawLine(Offset(x, armY - 30), Offset(x, h - armY + 30), rule);
    }

    // Rounded inner border around the content panel.
    canvas.drawRRect(
      RRect.fromLTRBR(_inner.left, _inner.top, w - _inner.right,
          h - _inner.bottom, const Radius.circular(6)),
      _line(2.2),
    );

    // Corners (top-left drawn, the rest mirrored).
    for (final (sx, sy) in const [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)]) {
      canvas.save();
      canvas.translate(sx < 0 ? w : 0, sy < 0 ? h - _bottomShift : 0);
      canvas.scale(sx, sy);
      _corner(canvas, armX, armY);
      canvas.restore();
    }

    // Domes on the top and bottom rules.
    for (final top in const [true, false]) {
      canvas.save();
      canvas.translate(w / 2, top ? 0 : h - _bottomShift);
      if (!top) canvas.scale(1, -1);
      _dome(canvas);
      canvas.restore();
    }

    // Stacked side medallions, as many as fit between the corner arms.
    const pitch = 90.0;
    final n = ((h - 2 * (armY + 4)) / pitch).floor().clamp(0, 3);
    for (var i = 0; i < n; i++) {
      final cy = h / 2 + (i - (n - 1) / 2) * pitch;
      for (final left in const [true, false]) {
        canvas.save();
        canvas.translate(left ? 0 : w, cy);
        if (!left) canvas.scale(-1, 1);
        _sideMedallion(canvas);
        canvas.restore();
      }
    }
  }

  // ------------------------------------------------------------ primitives

  /// Filled ribbon along [pts] whose width goes from [w0] to [w1].
  static Path _ribbon(List<Offset> pts, double w0, double w1) {
    final left = <Offset>[], right = <Offset>[];
    for (var i = 0; i < pts.length; i++) {
      final a = pts[math.max(0, i - 1)], b = pts[math.min(pts.length - 1, i + 1)];
      var d = b - a;
      if (d.distance == 0) d = const Offset(1, 0);
      final t = pts.length == 1 ? 0.0 : i / (pts.length - 1);
      final half = (w0 + (w1 - w0) * t) / 2;
      final nrm = Offset(-d.dy, d.dx) / d.distance * half;
      left.add(pts[i] + nrm);
      right.add(pts[i] - nrm);
    }
    final p = Path()..moveTo(left.first.dx, left.first.dy);
    for (final o in left.skip(1)) {
      p.lineTo(o.dx, o.dy);
    }
    for (final o in right.reversed) {
      p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  static Offset _cubic(Offset a, Offset b, Offset c, Offset d, double t) {
    final u = 1 - t;
    return a * (u * u * u) + b * (3 * u * u * t) + c * (3 * u * t * t) + d * (t * t * t);
  }

  /// Tapered stroke along a cubic Bézier.
  static void _tendril(Canvas c, Offset a, Offset b, Offset cc, Offset d,
      double w0, double w1) {
    final pts = [for (var i = 0; i <= 24; i++) _cubic(a, b, cc, d, i / 24)];
    c.drawPath(_ribbon(pts, w0, w1), _fill);
  }

  /// Engraved scroll: a spiral tapering towards its centre, ending in a dot.
  /// [dir] 1 turns clockwise on screen, -1 anticlockwise.
  static void _scroll(Canvas c, Offset center, double r, double start,
      double turns, int dir,
      {double w = 1.7}) {
    final pts = <Offset>[];
    for (var i = 0; i <= 40; i++) {
      final t = i / 40;
      final a = start + dir * turns * 2 * math.pi * t;
      final rr = r * math.pow(0.16, t);
      pts.add(center + Offset(math.cos(a), math.sin(a)) * rr.toDouble());
    }
    c.drawPath(_ribbon(pts, w, w * 0.45), _fill);
    c.drawCircle(pts.last, w * 0.75, _fill);
  }

  /// Large scroll with a thinner companion spiral inside it.
  static void _bigScroll(Canvas c, Offset center, double r, double start,
      double turns, int dir,
      {double w = 2.6}) {
    _scroll(c, center, r, start, turns, dir, w: w);
    _scroll(c, center, r * 0.6, start + dir * 0.9, turns * 0.75, dir, w: w * 0.5);
  }

  /// Pointed leaf from [base] to [tip], [width] at its widest, bent sideways
  /// by [bend] (fraction of its length).
  static void _leaf(Canvas c, Offset base, Offset tip, double width,
      {double bend = 0}) {
    final d = tip - base;
    final n = Offset(-d.dy, d.dx) / d.distance;
    final mid = base + d * 0.45 + n * (bend * d.distance);
    final p = Path()
      ..moveTo(base.dx, base.dy)
      ..quadraticBezierTo((mid + n * width).dx, (mid + n * width).dy, tip.dx, tip.dy)
      ..quadraticBezierTo((mid - n * width).dx, (mid - n * width).dy, base.dx, base.dy)
      ..close();
    c.drawPath(p, _fill);
  }

  /// Fleur-de-lis growing from [base] along unit vector [dir], [s] long.
  static void _fleur(Canvas c, Offset base, Offset dir, double s) {
    final n = Offset(-dir.dy, dir.dx);
    Offset at(double along, double side) => base + dir * (along * s) + n * (side * s);
    _leaf(c, at(0.16, 0), at(1.0, 0), 0.2 * s);
    for (final k in const [1.0, -1.0]) {
      _tendril(c, at(0.18, 0.05 * k), at(0.50, 0.12 * k), at(0.72, 0.48 * k),
          at(0.44, 0.46 * k), 0.19 * s, 0.09 * s);
      c.drawCircle(at(0.44, 0.46 * k), 0.075 * s, _fill);
    }
    c.drawPath(
        Path()..addPolygon([at(0.18, 0.2), at(0.18, -0.2), at(0.08, -0.2), at(0.08, 0.2)], true),
        _fill);
    _tendril(c, at(0.08, 0), at(0.0, 0), at(-0.06, 0.05), at(-0.12, 0.02),
        0.11 * s, 0.05 * s);
  }

  /// Small dots along [path], [inset] towards [inside].
  static void _dots(Canvas c, Path path, Offset inside,
      {double spacing = 4.6, double inset = 2.6, double r = 0.75}) {
    for (final PathMetric m in path.computeMetrics()) {
      for (var d = spacing / 2; d < m.length; d += spacing) {
        final t = m.getTangentForOffset(d);
        if (t == null) continue;
        var n = Offset(-t.vector.dy, t.vector.dx);
        if ((inside - t.position).dx * n.dx + (inside - t.position).dy * n.dy < 0) {
          n = -n;
        }
        c.drawCircle(t.position + n * inset, r, _fill);
      }
    }
  }

  /// Appends a row of small lobes from [a] to [b], bulging towards [out].
  static void _scallops(Path p, Offset a, Offset b, int count, double bulge, Offset out) {
    final d = (b - a) / count.toDouble();
    var n = Offset(-d.dy, d.dx) / d.distance;
    final mid = (a + b) / 2;
    if ((out - mid).dx * n.dx + (out - mid).dy * n.dy < 0) n = -n;
    for (var i = 0; i < count; i++) {
      final s = a + d * i.toDouble(), e = a + d * (i + 1).toDouble();
      final ctl = (s + e) / 2 + n * (bulge * 2);
      p.quadraticBezierTo(ctl.dx, ctl.dy, e.dx, e.dy);
    }
  }

  // ---------------------------------------------------------------- pieces

  /// Top-left corner cartouche with its arms.
  void _corner(Canvas c, double armX, double armY) {
    const out = Offset(70, 70); // towards the content
    final shape = Path()
      ..moveTo(1.6, 24)
      ..cubicTo(1.6, 9, 9, 1.6, 24, 1.6);
    _scallops(shape, const Offset(24, 1.6), const Offset(82, 1.6), 4, 1.5, const Offset(50, -20));
    shape
      ..cubicTo(91, 1.6, 96, 9, 94, 18)
      ..cubicTo(92, 27, 85, 31, 78, 31);
    _scallops(shape, const Offset(78, 31), const Offset(31, 31), 4, 3.4, out);
    _scallops(shape, const Offset(31, 31), const Offset(28.5, 33.5), 1, 0.4, out);
    _scallops(shape, const Offset(28.5, 33.5), const Offset(28.5, 114), 6, 3.4, out);
    shape
      ..cubicTo(28.5, 124, 22, 133, 14, 133)
      ..cubicTo(5, 133, 1.6, 126, 1.6, 116);
    _scallops(shape, const Offset(1.6, 116), const Offset(1.6, 24), 6, 1.5, const Offset(-20, 60));
    shape.close();
    c.drawPath(shape, Paint()..color = AppColors.light);
    c.drawPath(shape, _line(1.9));
    final dotsPath = Path()..moveTo(76, 27.4);
    _scallops(dotsPath, const Offset(76, 27.4), const Offset(33, 27.4), 4, 3.4, out);
    dotsPath.moveTo(25, 36);
    _scallops(dotsPath, const Offset(25, 36), const Offset(25, 112), 6, 3.4, out);
    _dots(c, dotsPath, const Offset(0, 0), spacing: 5.2, inset: 0, r: 0.9);

    // Corner knot: big scroll with leaves.
    _bigScroll(c, const Offset(15, 15), 11, math.pi * 1.25, 1.35, 1, w: 3.0);
    _leaf(c, const Offset(20, 21), const Offset(31, 31), 3.6, bend: 0.05);
    _leaf(c, const Offset(26, 6), const Offset(31, 16), 2.8, bend: -0.2);
    _leaf(c, const Offset(6, 26), const Offset(16, 31), 2.8, bend: 0.2);

    // Top arm: fleur flanked by big scrolls.
    _fleur(c, const Offset(55, 29), const Offset(0, -1), 26);
    _bigScroll(c, const Offset(38, 14), 10, math.pi * 0.1, 1.3, -1, w: 2.9);
    _bigScroll(c, const Offset(73, 14), 10, math.pi * 0.9, 1.3, 1, w: 2.9);
    _scroll(c, const Offset(88, 16), 5, math.pi * 0.5, 1.2, -1, w: 1.8);
    _leaf(c, const Offset(46, 26), const Offset(32, 27), 3.0, bend: 0.12);
    _leaf(c, const Offset(64, 26), const Offset(80, 27), 3.0, bend: -0.12);
    _leaf(c, const Offset(30, 4), const Offset(44, 3), 2.0, bend: -0.2);
    _leaf(c, const Offset(80, 4), const Offset(66, 3), 2.0, bend: 0.2);

    // Left arm: fleur pointing out, scrolls above and below.
    _fleur(c, const Offset(28, 62), const Offset(-1, 0), 26);
    _bigScroll(c, const Offset(14, 42), 10, math.pi * 1.6, 1.3, 1, w: 2.9);
    _bigScroll(c, const Offset(14, 82), 10, math.pi * 0.4, 1.3, -1, w: 2.9);
    _bigScroll(c, const Offset(14, 106), 7.5, math.pi * 1.6, 1.25, 1, w: 2.5);
    _scroll(c, const Offset(14, 124), 4.8, math.pi * 0.4, 1.2, -1, w: 1.7);
    _leaf(c, const Offset(26, 53), const Offset(27, 36), 3.0, bend: -0.12);
    _leaf(c, const Offset(26, 71), const Offset(27, 90), 3.0, bend: 0.12);
    _leaf(c, const Offset(24, 95), const Offset(26, 104), 2.2);
    _leaf(c, const Offset(4, 30), const Offset(3, 44), 2.0, bend: 0.2);
    _leaf(c, const Offset(4, 94), const Offset(3, 80), 2.0, bend: -0.2);

    // Arm along the top rule, ending in a curl.
    _tendril(c, const Offset(93, 21), const Offset(103, 30), const Offset(110, 9),
        const Offset(120, 11), 2.8, 1.6);
    _bigScroll(c, const Offset(121, 19), 7.5, -math.pi / 2, 1.25, 1, w: 2.3);
    _tendril(c, const Offset(106, 25), Offset(armX - 18, 25), Offset(armX - 8, 31),
        Offset(armX, _topRuleY), 1.5, 1.0);
    _leaf(c, const Offset(100, 24), const Offset(107, 33), 2.6);
    _leaf(c, const Offset(112, 26), const Offset(124, 30), 2.0, bend: 0.15);

    // Arm down the side rule.
    _tendril(c, const Offset(15, 133), const Offset(8, 143), const Offset(27, 148),
        const Offset(24, 160), 2.8, 1.6);
    _bigScroll(c, const Offset(16, 161), 7.5, 0, 1.25, -1, w: 2.3);
    _tendril(c, const Offset(20, 147), Offset(23, armY - 18), Offset(_sideRuleX, armY - 10),
        Offset(_sideRuleX, armY), 1.5, 1.0);
    _leaf(c, const Offset(18, 140), const Offset(6, 148), 2.6);
  }

  /// Domed medallion on the top rule (origin = top centre).
  void _dome(Canvas c) {
    final shape = Path()
      ..moveTo(-43, _topRuleY)
      ..cubicTo(-42, 20, -32, 15.5, -20, 14)
      ..cubicTo(-10.5, 13, -4.5, 9, 0, 2.5)
      ..cubicTo(4.5, 9, 10.5, 13, 20, 14)
      ..cubicTo(32, 15.5, 42, 20, 43, _topRuleY)
      ..close();
    c.drawPath(shape, Paint()..color = AppColors.light);
    c.drawPath(shape, _line(1.9));
    _dots(c, Path()
      ..moveTo(-38.5, _topRuleY - 1.5)
      ..cubicTo(-37.5, 22, -29, 18.5, -19, 17.3)
      ..cubicTo(-10, 16.4, -4, 12.8, 0, 7.5)
      ..cubicTo(4, 12.8, 10, 16.4, 19, 17.3)
      ..cubicTo(29, 18.5, 37.5, 22, 38.5, _topRuleY - 1.5),
        const Offset(0, 40), spacing: 4.4, inset: 0, r: 0.9);
    c.drawCircle(const Offset(0, 1.8), 2.2, _fill);

    _fleur(c, const Offset(0, 31), const Offset(0, -1), 21);
    for (final k in const [-1.0, 1.0]) {
      _bigScroll(c, Offset(k * 18, 24.5), 7.2, k < 0 ? math.pi * 0.05 : math.pi * 0.95, 1.3,
          k < 0 ? -1 : 1, w: 2.5);
      _leaf(c, Offset(k * 26, 29.5), Offset(k * 38, 30), 2.6, bend: k * 0.12);
      _scroll(c, Offset(k * 31, 23), 4.2, math.pi * 1.5, 1.15, k < 0 ? -1 : 1, w: 1.6);
      // Curls on the rule either side.
      _tendril(c, Offset(k * 43, _topRuleY - 0.5), Offset(k * 50, 23),
          Offset(k * 58, 22), Offset(k * 63, 27), 2.0, 1.2);
      _scroll(c, Offset(k * 62, 26.5), 4.2, k < 0 ? 0 : math.pi, 1.2, k < 0 ? -1 : 1,
          w: 1.6);
      _leaf(c, Offset(k * 52, 28), Offset(k * 72, 30), 1.8, bend: k * 0.1);
    }
  }

  /// Side medallion attached to the left rule (origin = rule centre height).
  void _sideMedallion(Canvas c) {
    final shape = Path()
      ..moveTo(_sideRuleX, -45)
      ..cubicTo(17, -45, 8.5, -38, 7.5, -27)
      ..cubicTo(6.5, -16, 2, -9, 0.8, 0)
      ..cubicTo(2, 9, 6.5, 16, 7.5, 27)
      ..cubicTo(8.5, 38, 17, 45, _sideRuleX, 45)
      ..close();
    c.drawPath(shape, Paint()..color = AppColors.light);
    c.drawPath(shape, _line(1.9));
    _dots(c, Path()
      ..moveTo(24.5, -41.2)
      ..cubicTo(17, -41, 11.6, -35, 11, -26.5)
      ..cubicTo(10.2, -16, 6, -9, 4.6, 0)
      ..cubicTo(6, 9, 10.2, 16, 11, 26.5)
      ..cubicTo(11.6, 35, 17, 41, 24.5, 41.2),
        const Offset(30, 0), spacing: 4.6, inset: 0, r: 0.9);

    _fleur(c, const Offset(27, 0), const Offset(-1, 0), 21);
    for (final k in const [-1.0, 1.0]) {
      _bigScroll(c, Offset(19, k * 23), 8, k < 0 ? math.pi * 0.55 : math.pi * 1.45, 1.3,
          k < 0 ? 1 : -1, w: 2.6);
      _scroll(c, Offset(22.5, k * 37), 4.4, math.pi, 1.15, k < 0 ? -1 : 1, w: 1.6);
      _leaf(c, Offset(25, k * 10), Offset(24, k * 17), 2.2);
      _leaf(c, Offset(11, k * 12), Offset(8, k * 4), 1.6);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A screen body: ornate frame background with [child] placed in the inner
/// panel.
class OrnateFrame extends StatelessWidget {
  final Widget child;
  const OrnateFrame({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      const Positioned.fill(
        child: RepaintBoundary(
          child: CustomPaint(painter: OrnateFramePainter(), isComplex: true),
        ),
      ),
      Padding(padding: kFrameContentInsets, child: child),
    ]);
  }
}
