import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Drives a [PageCurlView] from outside (toolbar, audio auto-advance).
class PageCurlController {
  _PageCurlViewState? _state;

  bool get isAttached => _state != null;
  int get index => _state?._index ?? 0;

  /// Animated turn to the next page (index + 1).
  void next() => _state?._animatedTurn(forward: true);

  /// Animated turn back to the previous page (index - 1).
  void previous() => _state?._animatedTurn(forward: false);

  /// Shows [index] immediately, without animation.
  void jumpTo(int index) => _state?._jumpTo(index);
}

/// A book-style pager with a realistic page-curl turn for right-to-left
/// books (the Mushaf): the spine is on the right, the next page is reached by
/// lifting the left edge of the current page and folding it over to the
/// right.
///
/// The fold is the perpendicular bisector between the lifted corner and its
/// current position. The part of the page beyond the fold is mirrored across
/// it (showing the faint reversed print of the back of the paper), the page
/// underneath is revealed, and soft shadows are cast along the fold and by
/// the lifted flap.
class PageCurlView extends StatefulWidget {
  final int itemCount;
  final int initialIndex;
  final IndexedWidgetBuilder itemBuilder;
  final ValueChanged<int>? onPageChanged;
  final VoidCallback? onCenterTap;
  final PageCurlController? controller;

  /// Colour of the back of the paper.
  final Color paperColor;

  const PageCurlView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.initialIndex = 0,
    this.onPageChanged,
    this.onCenterTap,
    this.controller,
    this.paperColor = Colors.white,
  });

  @override
  State<PageCurlView> createState() => _PageCurlViewState();
}

class _Turn {
  final bool forward;
  final Offset corner; // the lifted corner at rest (left edge)
  final bool edgeGrip; // page held by the middle of its edge, not a corner
  Offset p; // where that corner is now
  _Turn(this.forward, this.corner, this.p, {this.edgeGrip = false});
}

/// How much narrower the curled-over flap looks than a flat fold (the
/// sheet rolls over instead of lying flat).
const double _kFlapFore = 0.78;

class _PageCurlViewState extends State<PageCurlView>
    with SingleTickerProviderStateMixin {
  late int _index = widget.initialIndex.clamp(0, widget.itemCount - 1);
  _Turn? _turn;
  Size _size = Size.zero;

  late final AnimationController _ctl = AnimationController(vsync: this);
  Offset Function(double t)? _path;
  bool _commitOnEnd = false;

  Offset? _dragStart;
  bool _dragActive = false;

  final Map<int, Widget> _cache = {};

  @override
  void initState() {
    super.initState();
    widget.controller?._state = this;
    _ctl.addListener(_tick);
    _ctl.addStatusListener((s) {
      if (s == AnimationStatus.completed) _finishAnimation();
    });
  }

  @override
  void didUpdateWidget(PageCurlView old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller?._state = null;
      widget.controller?._state = this;
    }
    _cache.clear(); // builder output may have changed (e.g. night mode)
    if (_index >= widget.itemCount) _index = widget.itemCount - 1;
  }

  @override
  void dispose() {
    if (widget.controller?._state == this) widget.controller?._state = null;
    _ctl.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ geometry

  double get _w => _size.width;
  double get _h => _size.height;

  /// Keeps the fold from tearing the page off the spine (right edge).
  Offset _constrain(Offset p, Offset corner) {
    final s1 = Offset(_w, corner.dy); // spine corner on the same edge
    final s2 = Offset(_w, _h - corner.dy); // opposite spine corner
    var v = p - s1;
    if (v.distance > _w) p = s1 + v / v.distance * _w;
    final diag = math.sqrt(_w * _w + _h * _h);
    v = p - s2;
    if (v.distance > diag) p = s2 + v / v.distance * diag;
    return p;
  }

  Offset _restFor(bool forward, Offset corner) =>
      forward ? corner : Offset(2 * _w, corner.dy);
  Offset _doneFor(bool forward, Offset corner) =>
      forward ? Offset(2 * _w, corner.dy) : corner;

  // ------------------------------------------------------------ animation

  void _tick() {
    final t = _turn;
    final path = _path;
    if (t == null || path == null) return;
    setState(() => t.p = _constrain(path(_ctl.value), t.corner));
  }

  void _finishAnimation() {
    final t = _turn;
    if (t == null) return;
    final commit = _commitOnEnd;
    setState(() {
      if (commit) {
        _index += t.forward ? 1 : -1;
        _cache.clear();
      }
      _turn = null;
      _path = null;
    });
    if (commit) widget.onPageChanged?.call(_index);
  }

  void _run(Offset Function(double t) path, Duration d, bool commit,
      {Curve curve = Curves.easeOut}) {
    _commitOnEnd = commit;
    _path = (t) => path(curve.transform(t));
    _ctl.duration = d;
    _ctl.forward(from: 0);
  }

  bool _canTurn(bool forward) =>
      forward ? _index < widget.itemCount - 1 : _index > 0;

  void _animatedTurn({required bool forward}) {
    if (_size.isEmpty) return;
    if (_ctl.isAnimating) {
      _ctl.stop();
      _finishAnimation();
    }
    if (!_canTurn(forward)) return;
    final corner = Offset(0, _h);
    final from = _restFor(forward, corner);
    final to = _doneFor(forward, corner);
    _turn = _Turn(forward, corner, from, edgeGrip: true);
    // The lower corner sags a little while the page travels, so the fold
    // stays nearly upright and leans to the right at the top.
    _run(
      (t) => Offset.lerp(from, to, t)! +
          Offset(0, math.sin(math.pi * t) * _h * 0.07),
      const Duration(milliseconds: 700),
      true,
      curve: Curves.easeInOut,
    );
  }

  void _jumpTo(int index) {
    if (_ctl.isAnimating) _ctl.stop();
    setState(() {
      _turn = null;
      _path = null;
      _index = index.clamp(0, widget.itemCount - 1);
      _cache.clear();
    });
  }

  // ------------------------------------------------------------ gestures

  void _onDragStart(DragStartDetails d) {
    if (_ctl.isAnimating) {
      _dragStart = null;
      return;
    }
    _dragStart = d.localPosition;
    _dragActive = false;
  }

  void _onDragUpdate(DragUpdateDetails d) {
    final start = _dragStart;
    if (start == null) return;
    final delta = d.localPosition - start;
    if (!_dragActive) {
      if (delta.dx.abs() < 3) return;
      final forward = delta.dx > 0; // finger moves right → next page (RTL)
      if (!_canTurn(forward)) {
        _dragStart = null;
        return;
      }
      // Near the top or bottom the page is lifted by its corner; elsewhere
      // it is held by the edge and turns with an almost upright fold.
      final edge = start.dy > _h * 0.2 && start.dy < _h * 0.8;
      final corner = Offset(0, !edge && start.dy < _h / 2 ? 0 : _h);
      _turn = _Turn(forward, corner, _restFor(forward, corner), edgeGrip: edge);
      _dragActive = true;
    }
    final t = _turn!;
    final Offset p;
    if (t.edgeGrip) {
      final sag = math.min(delta.dx.abs() * 0.12, _h * 0.07);
      p = _restFor(t.forward, t.corner) +
          Offset(delta.dx * 1.15, sag + delta.dy * 0.35);
    } else {
      final liftSign = t.corner.dy == 0 ? 1.0 : -1.0;
      final lift = liftSign * math.min(delta.dx.abs() * 0.2, _h * 0.1);
      p = _restFor(t.forward, t.corner) +
          Offset(delta.dx * 1.15, delta.dy * 0.6 + lift);
    }
    setState(() => t.p = _constrain(p, t.corner));
  }

  void _onDragEnd(DragEndDetails d) {
    final t = _turn;
    _dragStart = null;
    if (!_dragActive || t == null) return;
    _dragActive = false;
    final v = d.velocity.pixelsPerSecond.dx;
    final bool complete;
    if (t.forward) {
      complete = v > 350 || (v > -350 && t.p.dx > _w * 0.3);
    } else {
      complete = v < -350 || (v < 350 && t.p.dx < 2 * _w - _w * 0.3);
    }
    final from = t.p;
    final to = complete ? _doneFor(t.forward, t.corner) : _restFor(t.forward, t.corner);
    final dist = (to - from).distance / (2 * _w);
    _run((x) => Offset.lerp(from, to, x)!,
        Duration(milliseconds: (160 + 380 * dist).round()), complete);
  }

  void _onTapUp(TapUpDetails d) {
    final x = d.localPosition.dx;
    if (x < _w * 0.22) {
      _animatedTurn(forward: true);
    } else if (x > _w * 0.78) {
      _animatedTurn(forward: false);
    } else {
      widget.onCenterTap?.call();
    }
  }

  // ------------------------------------------------------------ build

  Widget _page(int i) => _cache.putIfAbsent(
      i,
      () => RepaintBoundary(
            key: ValueKey('page-$i'),
            child: Builder(builder: (c) => widget.itemBuilder(c, i)),
          ));

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      _size = cons.biggest;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: _onTapUp,
        onHorizontalDragStart: _onDragStart,
        onHorizontalDragUpdate: _onDragUpdate,
        onHorizontalDragEnd: _onDragEnd,
        onHorizontalDragCancel: () {
          if (_dragActive && _turn != null) {
            _onDragEnd(DragEndDetails());
          }
          _dragStart = null;
        },
        child: ClipRect(child: _turn == null ? _page(_index) : _turning()),
      );
    });
  }

  Widget _turning() {
    final t = _turn!;
    final turnIdx = t.forward ? _index : _index - 1;
    final underIdx = t.forward ? _index + 1 : _index;
    final c = t.corner, p = t.p;
    final d = p - c;
    if (d.distance < 0.5) return _page(turnIdx);

    final n = d / d.distance; // fold normal, pointing from corner to finger
    final m = (c + p) / 2; // a point on the fold line
    final rect = [
      Offset.zero,
      Offset(_w, 0),
      Offset(_w, _h),
      Offset(0, _h),
    ];
    final remaining = _clipHalfPlane(rect, m, n, true);
    final flap = _clipHalfPlane(rect, m, n, false);
    final reflected = [for (final q in flap) _fore(_reflect(q, m, n), m, n)];
    var extent = 1.0;
    for (final q in flap) {
      extent = math.max(extent, -((q - m).dx * n.dx + (q - m).dy * n.dy));
    }

    return Stack(fit: StackFit.expand, children: [
      _page(underIdx),
      if (flap.length >= 3)
        IgnorePointer(
          child: CustomPaint(painter: _FoldShadowPainter(flap, m, n, extent)),
        ),
      if (remaining.length >= 3)
        ClipPath(clipper: _PolyClipper(remaining), child: _page(turnIdx)),
      if (remaining.length >= 3 && reflected.length >= 3)
        IgnorePointer(
          child: CustomPaint(
              painter: _FlapCastShadowPainter(reflected, remaining)),
        ),
      if (flap.length >= 3)
        IgnorePointer(
          child: Transform(
            transform: _foreMatrix(m, n)..multiply(_reflectionMatrix(m, n)),
            child: ClipPath(
              clipper: _PolyClipper(flap),
              child: Stack(fit: StackFit.expand, children: [
                _page(turnIdx),
                ColoredBox(color: widget.paperColor.withValues(alpha: 0.86)),
                CustomPaint(painter: _FlapShadePainter(m, n, extent)),
              ]),
            ),
          ),
        ),
    ]);
  }
}

// ---------------------------------------------------------------- helpers

/// Sutherland–Hodgman clip of a convex polygon by the half-plane
/// (x - m)·n >= 0 (or <= 0 when [positive] is false).
List<Offset> _clipHalfPlane(
    List<Offset> poly, Offset m, Offset n, bool positive) {
  double f(Offset x) {
    final v = (x.dx - m.dx) * n.dx + (x.dy - m.dy) * n.dy;
    return positive ? v : -v;
  }

  final out = <Offset>[];
  for (var i = 0; i < poly.length; i++) {
    final a = poly[i], b = poly[(i + 1) % poly.length];
    final fa = f(a), fb = f(b);
    if (fa >= 0) out.add(a);
    if ((fa >= 0) != (fb >= 0)) {
      out.add(Offset.lerp(a, b, fa / (fa - fb))!);
    }
  }
  return out;
}

Offset _reflect(Offset x, Offset m, Offset n) {
  final k = 2 * ((x.dx - m.dx) * n.dx + (x.dy - m.dy) * n.dy);
  return x - n * k;
}

/// Squeezes a point on the folded-over side towards the fold line.
Offset _fore(Offset x, Offset m, Offset n) {
  final d = (x.dx - m.dx) * n.dx + (x.dy - m.dy) * n.dy;
  return x - n * (d * (1 - _kFlapFore));
}

/// Affine version of [_fore]: scale by [_kFlapFore] along [n] about the
/// line through [m].
Matrix4 _foreMatrix(Offset m, Offset n) {
  const k = _kFlapFore - 1;
  final c = m.dx * n.dx + m.dy * n.dy;
  return Matrix4(
    1 + k * n.dx * n.dx, k * n.dx * n.dy, 0, 0, //
    k * n.dx * n.dy, 1 + k * n.dy * n.dy, 0, 0,
    0, 0, 1, 0,
    -k * c * n.dx, -k * c * n.dy, 0, 1,
  );
}

/// Affine reflection across the line through [m] with normal [n].
Matrix4 _reflectionMatrix(Offset m, Offset n) {
  final a00 = 1 - 2 * n.dx * n.dx;
  final a01 = -2 * n.dx * n.dy;
  final a11 = 1 - 2 * n.dy * n.dy;
  final k = 2 * (m.dx * n.dx + m.dy * n.dy);
  return Matrix4(
    a00, a01, 0, 0, //
    a01, a11, 0, 0,
    0, 0, 1, 0,
    k * n.dx, k * n.dy, 0, 1,
  );
}

Path _polyPath(List<Offset> pts) => Path()..addPolygon(pts, true);

class _PolyClipper extends CustomClipper<Path> {
  final List<Offset> pts;
  _PolyClipper(this.pts);
  @override
  Path getClip(Size size) => _polyPath(pts);
  @override
  bool shouldReclip(covariant _PolyClipper old) => true;
}

/// Shadow on the revealed page, darkest right at the fold.
class _FoldShadowPainter extends CustomPainter {
  final List<Offset> region;
  final Offset m, n;
  final double extent;
  _FoldShadowPainter(this.region, this.m, this.n, this.extent);

  @override
  void paint(Canvas canvas, Size size) {
    final reach = math.min(extent, 46.0).clamp(1.0, 46.0);
    canvas.save();
    canvas.clipPath(_polyPath(region));
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(m, m - n * reach,
            [const Color(0x66000000), const Color(0x00000000)]),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Soft shadow the lifted flap casts on the part of the page still lying
/// flat.
class _FlapCastShadowPainter extends CustomPainter {
  final List<Offset> flap;
  final List<Offset> clip;
  _FlapCastShadowPainter(this.flap, this.clip);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipPath(_polyPath(clip));
    canvas.drawPath(
      _polyPath(flap),
      Paint()
        ..color = const Color(0x59000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

/// Curvature shading across the back of the flap (painted before the
/// reflection, so the fold is at [m] and the free edge is towards -n).
class _FlapShadePainter extends CustomPainter {
  final Offset m, n;
  final double extent;
  _FlapShadePainter(this.m, this.n, this.extent);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = ui.Gradient.linear(
          m,
          m - n * extent,
          const [
            Color(0x4D000000),
            Color(0x14000000),
            Color(0x00FFFFFF),
            Color(0x08000000),
            Color(0x26000000),
          ],
          const [0.0, 0.07, 0.3, 0.75, 1.0],
        ),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
