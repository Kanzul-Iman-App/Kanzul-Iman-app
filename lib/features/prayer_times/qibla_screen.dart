import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:adhan/adhan.dart' as adhan;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_compass/flutter_compass.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'city_db.dart';
import 'prayer_store.dart';

// ---------------------------------------------------------------------------
// Pure helpers (unit-tested).

/// The Kaaba, Makkah.
const kKaabaLat = 21.4225;
const kKaabaLng = 39.8262;

/// Mean Earth radius in km.
const _earthRadiusKm = 6371.0088;

/// How close (degrees either side) the phone must point to count as aligned.
const kQiblaTolerance = 3.0;

/// The Qibla direction from a place, in degrees clockwise from true north.
double qiblaBearing(double lat, double lng) =>
    adhan.Qibla(adhan.Coordinates(lat, lng)).direction;

/// Great-circle (haversine) distance from a place to the Kaaba, in km.
double distanceToKaabaKm(double lat, double lng) {
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(kKaabaLat - lat);
  final dLng = rad(kKaabaLng - lng);
  final a = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat)) * math.cos(rad(kKaabaLat)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * _earthRadiusKm * math.asin(math.min(1.0, math.sqrt(a)));
}

/// [deg] wrapped into [0, 360).
double normalizeDegrees(double deg) {
  final d = deg % 360;
  return d < 0 ? d + 360 : d;
}

/// The turn from [heading] to [target], in (−180, 180]: positive means turn
/// right (clockwise), negative turn left.
double relativeAngle(double target, double heading) {
  final d = normalizeDegrees(target - heading);
  return d > 180 ? d - 360 : d;
}

/// True when the phone points within [tolerance] degrees of the Qibla.
bool isAligned(double target, double heading,
        {double tolerance = kQiblaTolerance}) =>
    relativeAngle(target, heading).abs() <= tolerance;

/// The heading from true north, given a compass [magnetic] heading and the
/// local magnetic [declination] (degrees, east positive).
double trueHeading(double magnetic, double declination) =>
    normalizeDegrees(magnetic + declination);

/// "3.2° E" / "1.5° W".
String formatDeclination(double d) =>
    '${d.abs().toStringAsFixed(1)}° ${d < 0 ? 'W' : 'E'}';

/// Looks up the magnetic declination (degrees, east positive) at a place;
/// null when unknown.
typedef DeclinationLookup = Future<double?> Function(double lat, double lng);

const _geomag = MethodChannel('kanzul_iman/geomag');

/// The phone's declination (Android's GeomagneticField, via MainActivity);
/// null on other platforms, in tests, or on error.
Future<double?> platformDeclination(double lat, double lng) async {
  if (kIsWeb || !Platform.isAndroid) return null;
  try {
    final v = await _geomag
        .invokeMethod<double>('declination', {'lat': lat, 'lng': lng});
    return v != null && v.isFinite ? v : null;
  } catch (_) {
    return null;
  }
}

/// The 16-point compass name of a bearing, e.g. "WNW".
String compassPoint(double deg) {
  const names = [
    'N', 'NNE', 'NE', 'ENE', 'E', 'ESE', 'SE', 'SSE', //
    'S', 'SSW', 'SW', 'WSW', 'W', 'WNW', 'NW', 'NNW',
  ];
  return names[((normalizeDegrees(deg) + 11.25) ~/ 22.5) % 16];
}

/// "1,234 km" (or "850 m" when very close).
String formatDistance(double km) {
  if (km < 1) return '${(km * 1000).round()} m';
  final s = km.round().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '$b km';
}

// ---------------------------------------------------------------------------
// Screen.

/// The Qibla direction for the chosen city, with a live compass when the
/// phone has a magnetometer.
class QiblaScreen extends StatefulWidget {
  /// Compass readings; defaults to [FlutterCompass.events]. Tests pass a
  /// fake stream.
  final Stream<CompassEvent>? compassEvents;

  /// Magnetic declination lookup; defaults to [platformDeclination]. Tests
  /// pass a fixed value.
  final DeclinationLookup? declination;

  const QiblaScreen({super.key, this.compassEvents, this.declination});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

enum _SensorState { waiting, live, none }

class _QiblaScreenState extends State<QiblaScreen> {
  final store = PrayerStore.instance;

  StreamSubscription<CompassEvent>? _sub;
  Timer? _timeout;
  _SensorState _sensor = _SensorState.waiting;
  double? _heading; // magnetic, as reported
  double? _accuracy;
  bool _wasAligned = false;

  /// Declination for [_declFor] (a city key); null = unknown (treated as 0).
  double? _declination;
  String? _declFor;

  double get _declOr0 => _declination ?? 0;

  /// Fetches the declination once per city.
  void _ensureDeclination(City city) {
    final key = '${city.lat},${city.lng}';
    if (_declFor == key) return;
    _declFor = key;
    _declination = null;
    final lookup = widget.declination ?? platformDeclination;
    Future<double?>.sync(() => lookup(city.lat, city.lng))
        .catchError((Object _) => null)
        .then((d) {
      if (!mounted || _declFor != key) return;
      setState(() => _declination = d);
    });
  }

  @override
  void initState() {
    super.initState();
    Stream<CompassEvent>? events;
    try {
      events = widget.compassEvents ?? FlutterCompass.events;
    } catch (_) {
      events = null;
    }
    if (events == null) {
      _sensor = _SensorState.none;
      return;
    }
    _sub = events.listen(_onEvent,
        onError: (Object _) => _setNoSensor(), cancelOnError: true);
    // No reading at all after a few seconds: treat as no compass.
    _timeout = Timer(const Duration(seconds: 4), () {
      if (_sensor == _SensorState.waiting) _setNoSensor();
    });
  }

  void _setNoSensor() {
    if (!mounted) return;
    setState(() => _sensor = _SensorState.none);
  }

  void _onEvent(CompassEvent e) {
    if (!mounted) return;
    final h = e.heading;
    if (h == null) {
      _setNoSensor();
      return;
    }
    final city = store.city;
    if (city != null) {
      final aligned = isAligned(
          qiblaBearing(city.lat, city.lng), trueHeading(h, _declOr0));
      if (aligned && !_wasAligned) HapticFeedback.mediumImpact();
      _wasAligned = aligned;
    }
    setState(() {
      _sensor = _SensorState.live;
      _heading = normalizeDegrees(h);
      _accuracy = e.accuracy;
    });
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final city = store.city;
        return FramedScaffold(
          title: 'Qibla Direction',
          showBanner: false,
          child: city == null
              ? const Center(
                  child: Text('Choose a city on the Prayer Times screen '
                      'first.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.primaryDark)))
              : _body(city),
        );
      },
    );
  }

  Widget _body(City city) {
    _ensureDeclination(city);
    final qibla = qiblaBearing(city.lat, city.lng);
    final km = distanceToKaabaKm(city.lat, city.lng);
    final live = _sensor == _SensorState.live && _heading != null;
    // The dial and the alignment use the heading from true north.
    final heading = live ? trueHeading(_heading!, _declOr0) : 0.0;
    final decl = _declination;
    final aligned = live && isAligned(qibla, heading);
    final rel = relativeAngle(qibla, heading);

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Row(children: [
          const Icon(Icons.place, color: AppColors.primary, size: 22),
          const SizedBox(width: 6),
          Expanded(
            child: Text(city.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 8),
        _InfoBar(qibla: qibla, km: km),
        const SizedBox(height: 14),
        Center(
          child: LayoutBuilder(builder: (context, c) {
            final size = math.min(c.maxWidth, 320.0);
            return SizedBox(
              width: size,
              height: size,
              child: CustomPaint(
                key: const ValueKey('qibla-dial'),
                painter: QiblaDialPainter(
                    heading: heading, qibla: qibla, aligned: aligned),
              ),
            );
          }),
        ),
        const SizedBox(height: 12),
        _StatusText(
          sensor: _sensor,
          aligned: aligned,
          rel: rel,
          qibla: qibla,
        ),
        const SizedBox(height: 12),
        if (live && (_accuracy == null || _accuracy! >= 30))
          const _Hint(
            icon: Icons.screen_rotation_alt,
            text: 'Compass accuracy is low. Move the phone in a figure-8 a '
                'few times to calibrate it, away from metal and magnets.',
          ),
        _Hint(
          icon: Icons.info_outline,
          text: 'Hold the phone flat, top edge pointing away from you. '
              '${decl != null ? 'The compass is corrected from magnetic to '
                  'true north (declination ${formatDeclination(decl)} '
                  'here). ' : 'The phone\'s compass follows magnetic north, '
                  'which can differ from true north by a few degrees. '}'
              'For the best result, calibrate the compass when asked and '
              'keep away from metal, magnets and '
              'electronics; if in doubt, check against a known direction '
              'such as a nearby mosque\'s mihrab.',
        ),
      ],
    );
  }
}

class _InfoBar extends StatelessWidget {
  final double qibla, km;
  const _InfoBar({required this.qibla, required this.km});

  @override
  Widget build(BuildContext context) {
    Widget item(String title, String value) => Expanded(
          child: Column(children: [
            Text(title,
                style:
                    const TextStyle(color: AppColors.subtitle, fontSize: 13)),
            const SizedBox(height: 2),
            Text(value,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600)),
          ]),
        );
    return Material(
      color: AppColors.primary,
      elevation: 2,
      borderRadius: BorderRadius.circular(3),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          item('Qibla', '${qibla.toStringAsFixed(1)}° ${compassPoint(qibla)}'),
          item('Distance to Kaaba', formatDistance(km)),
        ]),
      ),
    );
  }
}

class _StatusText extends StatelessWidget {
  final _SensorState sensor;
  final bool aligned;
  final double rel, qibla;
  const _StatusText({
    required this.sensor,
    required this.aligned,
    required this.rel,
    required this.qibla,
  });

  @override
  Widget build(BuildContext context) {
    String title;
    String body;
    switch (sensor) {
      case _SensorState.waiting:
        title = 'Waiting for the compass…';
        body = 'The Qibla is ${qibla.toStringAsFixed(0)}° clockwise from '
            'north.';
      case _SensorState.none:
        title = 'No compass on this phone';
        body = 'This phone has no compass sensor, so the dial cannot turn. '
            'Face north (with a map or a real compass); the Qibla is '
            '${qibla.toStringAsFixed(0)}° clockwise from north, as shown.';
      case _SensorState.live:
        if (aligned) {
          title = 'Facing the Qibla';
          body = 'Your phone points towards the Kaaba.';
        } else {
          title = rel > 0
              ? 'Turn right ${rel.round()}°'
              : 'Turn left ${(-rel).round()}°';
          body = 'Turn until the Kaaba marker reaches the top pointer.';
        }
    }
    return Column(children: [
      Text(title,
          key: const ValueKey('qibla-status'),
          textAlign: TextAlign.center,
          style: TextStyle(
              color: aligned ? const Color(0xFF1B7F3B) : AppColors.primaryDark,
              fontSize: 20,
              fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text(body,
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.primaryDark, fontSize: 14.5)),
    ]);
  }
}

class _Hint extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Hint({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.tileBorder),
      ),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppColors.primary, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text,
              style: const TextStyle(
                  color: AppColors.primaryDark, fontSize: 13.5)),
        ),
      ]),
    );
  }
}

/// The compass dial: turns with the phone so north on the dial points to
/// north on the ground, with the Kaaba marker at the Qibla bearing. A fixed
/// pointer at the top shows where the phone points.
class QiblaDialPainter extends CustomPainter {
  /// Where the phone points, degrees from north.
  final double heading;

  /// The Qibla bearing, degrees from north.
  final double qibla;
  final bool aligned;

  QiblaDialPainter(
      {required this.heading, required this.qibla, required this.aligned});

  static const _gold = Color(0xFFD4A537);
  static const _green = Color(0xFF1B7F3B);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 14;
    double rad(double d) => d * math.pi / 180;

    // Face.
    canvas.drawCircle(
        c, r, Paint()..color = aligned ? const Color(0xFFE6F4EA) : Colors.white);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = aligned ? 6 : 4
          ..color = aligned ? _green : AppColors.primary);

    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(rad(-heading));

    // Ticks every 5°, longer every 30°.
    final tick = Paint()..color = AppColors.primaryDark;
    for (var d = 0; d < 360; d += 5) {
      final long = d % 30 == 0;
      tick.strokeWidth = long ? 2 : 1;
      final a = rad(d.toDouble());
      final dir = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(dir * (r - (long ? 14 : 7)), dir * (r - 2), tick);
    }

    // Cardinal letters and degree numbers, kept upright relative to the dial.
    void label(String s, double deg, double dist, TextStyle style) {
      final tp = TextPainter(
          text: TextSpan(text: s, style: style),
          textDirection: TextDirection.ltr)
        ..layout();
      final a = rad(deg);
      final p = Offset(math.sin(a), -math.cos(a)) * dist;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(a);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
    }

    const card = TextStyle(
        color: AppColors.primaryDark, fontSize: 20, fontWeight: FontWeight.w700);
    label('N', 0, r - 30, card.copyWith(color: const Color(0xFFC62828)));
    label('E', 90, r - 30, card);
    label('S', 180, r - 30, card);
    label('W', 270, r - 30, card);
    for (var d = 30; d < 360; d += 30) {
      if (d % 90 == 0) continue;
      label('$d', d.toDouble(), r - 28,
          const TextStyle(color: AppColors.primaryDark, fontSize: 11));
    }

    // Needle from the centre to the Kaaba marker.
    final qa = rad(qibla);
    final qdir = Offset(math.sin(qa), -math.cos(qa));
    canvas.drawLine(
        Offset.zero,
        qdir * (r - 58),
        Paint()
          ..color = aligned ? _green : _gold
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round);

    // Kaaba marker: a black cube with a gold band.
    final m = qdir * (r - 46);
    canvas.save();
    canvas.translate(m.dx, m.dy);
    canvas.rotate(qa);
    const s = 22.0;
    final rect = Rect.fromCenter(center: Offset.zero, width: s, height: s);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(2)),
        Paint()..color = const Color(0xFF111111));
    canvas.drawRect(
        Rect.fromLTWH(-s / 2, -s / 2 + 5, s, 3.5), Paint()..color = _gold);
    if (aligned) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(rect.inflate(3), const Radius.circular(4)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = _green);
    }
    canvas.restore();

    canvas.restore();

    // Hub.
    canvas.drawCircle(c, 7, Paint()..color = AppColors.primaryDark);
    canvas.drawCircle(c, 3, Paint()..color = _gold);

    // Fixed pointer at the top: where the phone points.
    final top = Path()
      ..moveTo(c.dx, c.dy - r - 10)
      ..lineTo(c.dx - 10, c.dy - r + 8)
      ..lineTo(c.dx + 10, c.dy - r + 8)
      ..close();
    canvas.drawPath(top, Paint()..color = aligned ? _green : AppColors.fab);
  }

  @override
  bool shouldRepaint(QiblaDialPainter old) =>
      old.heading != heading || old.qibla != qibla || old.aligned != aligned;
}
