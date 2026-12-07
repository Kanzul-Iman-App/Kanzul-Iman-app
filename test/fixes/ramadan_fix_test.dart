import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/calendar/hijri_month.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/prayer_calc.dart';
import 'package:holy_quran/features/prayer_times/prayer_store.dart';
import 'package:holy_quran/features/ramadan/ramadan_calc.dart';
import 'package:holy_quran/features/ramadan/ramadan_screen.dart';
import 'package:holy_quran/features/ramadan/ramadan_store.dart';
import 'package:holy_quran/screens/dashboard_screen.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

const karachi = City(
  name: 'Karachi',
  countryCode: 'PK',
  countryName: 'Pakistan',
  state: 'Sindh',
  lat: 24.8607,
  lng: 67.0011,
  timeZone: 'Asia/Karachi',
);

DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// [hour]:[minute] in Karachi (UTC+5) on [d], as a UTC instant.
DateTime karachiAt(DateTime d, int hour, [int minute = 0, int second = 0]) =>
    DateTime.utc(d.year, d.month, d.day, hour - 5, minute, second);

void main() {
  final start = HijriMonths.toGregorian(const HijriDate(1448, 9, 1));
  final length = HijriMonths.daysIn(1448, kRamadanMonth);
  final lastDay = addDays(start, length - 1);
  const s = PrayerSettings();

  String? status(DateTime day, int hour) {
    final loc = PrayerCalc.locationOf(karachi);
    final now = tz.TZDateTime(loc, day.year, day.month, day.day, hour);
    final info = RamadanInfo.of(day)!;
    return cardCountdown(info, FastTimes.compute(karachi, s, now), now);
  }

  group('card countdown only for Ramadan fasts', () {
    test('two days before: no countdown at any hour', () {
      final d = addDays(start, -2);
      expect(status(d, 3), isNull);
      expect(status(d, 12), isNull);
      expect(status(d, 22), isNull);
    });

    test('on the eve: the first Sehri once today\'s Sehri has passed', () {
      final eve = addDays(start, -1);
      expect(status(eve, 3), isNull); // today's (Sha'ban) Sehri is next
      expect(status(eve, 12), isNull); // no Iftar: not a fast day
      expect(status(eve, 22), startsWith('Sehri ends in '));
    });

    test('in Ramadan: Sehri and Iftar', () {
      final d = addDays(start, 4);
      expect(status(d, 3), startsWith('Sehri ends in '));
      expect(status(d, 12), startsWith('Iftar in '));
      expect(status(d, 22), startsWith('Sehri ends in '));
    });

    test('last day after Iftar: Eid Mubarak', () {
      expect(status(lastDay, 12), startsWith('Iftar in '));
      expect(status(lastDay, 22), 'Eid Mubarak');
    });

    test('isRamadanDay and nextMidnight', () {
      final info = RamadanInfo.of(start)!;
      expect(info.isRamadanDay(start), isTrue);
      expect(info.isRamadanDay(lastDay), isTrue);
      expect(info.isRamadanDay(addDays(start, -1)), isFalse);
      expect(info.isRamadanDay(addDays(lastDay, 1)), isFalse);
      final loc = PrayerCalc.locationOf(karachi);
      expect(
        nextMidnight(tz.TZDateTime(loc, 2027, 2, 10, 23, 59)),
        tz.TZDateTime(loc, 2027, 2, 11),
      );
    });
  });

  group('Taraweeh night 1 on the eve', () {
    test('the eve edits the coming year, night 1 only', () {
      final eve = RamadanInfo.of(addDays(start, -1))!;
      expect(eve.isEve, isTrue);
      expect(eve.lastRecordYear, 1448);
      expect(eve.canMarkTaraweeh(1448, 1), isTrue);
      expect(eve.canMarkTaraweeh(1448, 2), isFalse);
      expect(eve.canMarkFast(1448, 1), isFalse);
      // Past years stay editable.
      expect(eve.canMarkFast(1447, 3), isTrue);
      expect(eve.canMarkTaraweeh(1447, 5), isTrue);

      final before = RamadanInfo.of(addDays(start, -2))!;
      expect(before.isEve, isFalse);
      expect(before.lastRecordYear, 1447);

      final day1 = RamadanInfo.of(start)!;
      expect(day1.isEve, isFalse);
      expect(day1.canMarkFast(1448, 1), isTrue);
      expect(day1.canMarkTaraweeh(1448, 2), isTrue);
    });
  });

  group('widgets', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AppState.instance.load();
      if (!QuranRepo.instance.loaded) {
        QuranRepo.instance.parse(
          File('assets/data/pages.json').readAsStringSync(),
        );
      }
      await PrayerStore.instance.load();
      await RamadanStore.instance.load();
      await PrayerStore.instance.setCity(karachi);
    });

    tearDown(() => RamadanClock.now = DateTime.now);

    Future<void> pumpDashboard(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(theme: buildTheme(), home: const DashboardScreen()),
      );
      await tester.pump();
    }

    String line(WidgetTester tester) => tester
        .widget<Text>(find.byKey(const ValueKey('ramadan-card-line')))
        .data!;

    testWidgets('dashboard card: no countdown before Ramadan; Eid at the end',
        (tester) async {
      RamadanClock.now = () => karachiAt(addDays(start, -2), 12);
      await pumpDashboard(tester);
      expect(line(tester), isNot(contains(' in ')));
      expect(line(tester), matches(RegExp(r'^Sehri ends .* · Iftar [^·]+$')));
      await tester.pumpWidget(const SizedBox());

      RamadanClock.now = () => karachiAt(addDays(start, -1), 21);
      await pumpDashboard(tester);
      expect(line(tester), contains('· Sehri ends in '));
      await tester.pumpWidget(const SizedBox());

      RamadanClock.now = () => karachiAt(lastDay, 21);
      await pumpDashboard(tester);
      expect(line(tester), endsWith('· Eid Mubarak'));
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a hidden card appears at midnight without a restart', (
      tester,
    ) async {
      // 23:59:50 four days before Ramadan: hidden until midnight.
      final day = addDays(start, -4);
      var now = karachiAt(day, 23, 59, 50);
      RamadanClock.now = () => now;
      await pumpDashboard(tester);
      expect(find.byKey(const ValueKey('ramadan-card')), findsNothing);

      now = karachiAt(addDays(day, 1), 0, 0, 30);
      await tester.pump(const Duration(seconds: 15));
      expect(find.byKey(const ValueKey('ramadan-card')), findsOneWidget);
      expect(find.text('Ramadan begins in 3 days'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('Ramadan screen on the eve: tick the first Taraweeh only', (
      tester,
    ) async {
      final store = RamadanStore.instance;
      RamadanClock.now = () => karachiAt(addDays(start, -1), 21);
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.75;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(theme: buildTheme(), home: const RamadanScreen()),
      );
      expect(find.text('This Ramadan (1448 AH)'), findsOneWidget);

      Future<void> tap(String key) async {
        final f = find.byKey(ValueKey(key));
        await tester.scrollUntilVisible(
          f,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await tap('taraweeh-1');
      expect(store.taraweeh(1448, 1), 20);
      await tap('taraweeh-2');
      expect(store.taraweeh(1448, 2), 0);
      await tap('fast-1');
      expect(find.widgetWithText(ListTile, 'Fasted'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
