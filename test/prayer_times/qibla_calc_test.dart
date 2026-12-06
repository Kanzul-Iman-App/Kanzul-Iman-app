import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_compass/flutter_compass.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/prayer_store.dart';
import 'package:holy_quran/features/prayer_times/qibla_screen.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const karachi = City(
  name: 'Karachi',
  countryCode: 'PK',
  countryName: 'Pakistan',
  state: 'Sindh',
  lat: 24.8607,
  lng: 67.0011,
  timeZone: 'Asia/Karachi',
);

void main() {
  group('bearing', () {
    test('known Qibla directions', () {
      // Published values: Karachi ~267.6°, London ~118.99°, New York ~58.48°.
      expect(qiblaBearing(24.8607, 67.0011), closeTo(267.6, 0.6));
      expect(qiblaBearing(51.5074, -0.1278), closeTo(119.0, 0.5));
      expect(qiblaBearing(40.7128, -74.0060), closeTo(58.5, 0.5));
    });
  });

  group('distance', () {
    test('known distances to the Kaaba', () {
      expect(distanceToKaabaKm(kKaabaLat, kKaabaLng), closeTo(0, 0.001));
      expect(distanceToKaabaKm(24.8607, 67.0011), closeTo(2795, 30));
      expect(distanceToKaabaKm(51.5074, -0.1278), closeTo(4790, 40));
    });
    test('formatting', () {
      expect(formatDistance(2795.4), '2,795 km');
      expect(formatDistance(12345.6), '12,346 km');
      expect(formatDistance(0.42), '420 m');
      expect(formatDistance(999.6), '1,000 km');
    });
  });

  group('angles', () {
    test('normalizeDegrees', () {
      expect(normalizeDegrees(0), 0);
      expect(normalizeDegrees(360), 0);
      expect(normalizeDegrees(-90), 270);
      expect(normalizeDegrees(725), 5);
    });
    test('relativeAngle picks the shorter turn', () {
      expect(relativeAngle(10, 350), 20);
      expect(relativeAngle(350, 10), -20);
      expect(relativeAngle(267, 90), 177);
      expect(relativeAngle(90, 267), -177);
      expect(relativeAngle(180, 0), 180);
    });
    test('isAligned within ±3°', () {
      expect(isAligned(267.6, 265), isTrue);
      expect(isAligned(267.6, 271), isFalse);
      expect(isAligned(1, 359), isTrue);
    });
    test('trueHeading adds the declination (east positive)', () {
      expect(trueHeading(100, 0), 100);
      expect(trueHeading(100, 2.5), 102.5);
      expect(trueHeading(100, -12), 88);
      expect(trueHeading(355, 10), closeTo(5, 1e-9));
      expect(trueHeading(3, -5), 358);
      expect(formatDeclination(2.46), '2.5° E');
      expect(formatDeclination(-12.04), '12.0° W');
      // Corrected, a magnetic 256° in Karachi with +10° is aligned.
      expect(isAligned(267.6, 256), isFalse);
      expect(isAligned(267.6, trueHeading(256, 10)), isTrue);
    });
    test('platformDeclination is null off Android', () async {
      expect(await platformDeclination(24.86, 67.0), isNull);
    });
    test('compassPoint', () {
      expect(compassPoint(0), 'N');
      expect(compassPoint(359), 'N');
      expect(compassPoint(267.6), 'W');
      expect(compassPoint(119), 'ESE');
    });
  });

  group('screen', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await PrayerStore.instance.load();
      await PrayerStore.instance.setCity(karachi);
    });

    Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

    testWidgets('follows the compass and shows alignment', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final ctl = StreamController<CompassEvent>();
      await tester.pumpWidget(app(QiblaScreen(compassEvents: ctl.stream)));
      expect(find.text('Waiting for the compass…'), findsOneWidget);
      expect(find.textContaining('km'), findsOneWidget);

      ctl.add(CompassEvent.fromList([0, 0, 15]));
      await tester.pump();
      await tester.pump();
      expect(find.text('Turn left 92°'), findsOneWidget);

      ctl.add(CompassEvent.fromList([266, 0, 15]));
      await tester.pump();
      await tester.pump();
      expect(find.text('Facing the Qibla'), findsOneWidget);

      ctl.add(CompassEvent.fromList([266, 0, 45]));
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('figure-8'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      unawaited(ctl.close());
    });

    testWidgets('applies the magnetic declination', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      final ctl = StreamController<CompassEvent>();
      await tester.pumpWidget(app(QiblaScreen(
        compassEvents: ctl.stream,
        declination: (lat, lng) async => 10.0,
      )));
      await tester.pump();
      expect(find.textContaining('declination 10.0° E'), findsOneWidget);

      // Magnetic 256° + 10° = true 266°: within 3° of 267.6°.
      ctl.add(CompassEvent.fromList([256, 0, 15]));
      await tester.pump();
      await tester.pump();
      expect(find.text('Facing the Qibla'), findsOneWidget);

      // Magnetic 0° = true 10°: 267.6° is 102.4° to the left (92° uncorrected).
      ctl.add(CompassEvent.fromList([0, 0, 15]));
      await tester.pump();
      await tester.pump();
      expect(find.text('Turn left 102°'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      unawaited(ctl.close());
    });

    testWidgets('no sensor shows the static bearing', (tester) async {
      final ctl = StreamController<CompassEvent>();
      await tester.pumpWidget(app(QiblaScreen(compassEvents: ctl.stream)));
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('No compass on this phone'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      unawaited(ctl.close());
    });
  });
}
