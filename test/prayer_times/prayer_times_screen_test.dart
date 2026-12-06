import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/monthly_timetable_screen.dart';
import 'package:holy_quran/features/prayer_times/prayer_settings_screen.dart';
import 'package:holy_quran/features/prayer_times/prayer_store.dart';
import 'package:holy_quran/features/prayer_times/prayer_times_screen.dart';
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

Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrayerStore.instance.load();
  });

  testWidgets('empty state without a city', (tester) async {
    await tester.pumpWidget(app(const PrayerTimesScreen()));
    expect(find.text('Use my location'), findsOneWidget);
    expect(find.text('Choose city'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows times and a ticking countdown', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await PrayerStore.instance.setCity(karachi);
    await tester.pumpWidget(app(const PrayerTimesScreen()));
    expect(find.text('Karachi, Sindh, Pakistan'), findsOneWidget);
    for (final s in PrayerSlot.values) {
      expect(find.textContaining(s.label), findsWidgets);
    }
    expect(find.byKey(const ValueKey('prayer-countdown')), findsOneWidget);
    expect(find.textContaining('Sehri ends', findRichText: true), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));

    // Next day, then back to today.
    await tester.tap(find.byTooltip('Next day'));
    await tester.pump();
    expect(find.byKey(const ValueKey('prayer-countdown')), findsNothing);
    await tester.tap(find.text('Today'));
    await tester.pump();
    expect(find.byKey(const ValueKey('prayer-countdown')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('monthly timetable and settings render', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await PrayerStore.instance.setCity(karachi);
    await tester
        .pumpWidget(app(const MonthlyTimetableScreen(year: 2026, month: 2)));
    expect(find.text('February 2026'), findsOneWidget);
    expect(find.text('28 Sat'), findsOneWidget);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(find.text('March 2026'), findsOneWidget);

    await tester.pumpWidget(app(const PrayerSettingsScreen()));
    expect(find.text('Calculation method'), findsOneWidget);
    await tester.tap(find.text('Shafi\'i, Maliki, Hanbali'));
    await tester.pump();
    expect(PrayerStore.instance.settings.hanafiAsr, isFalse);
  });

  testWidgets('polar night: monthly table marks estimated times',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await PrayerStore.instance.setCity(const City(
        name: 'Tromso',
        countryCode: 'NO',
        countryName: 'Norway',
        state: 'Troms',
        lat: 69.6496,
        lng: 18.9560,
        timeZone: 'Europe/Oslo'));
    await tester
        .pumpWidget(app(const MonthlyTimetableScreen(year: 2026, month: 12)));
    expect(find.byKey(const ValueKey('prayer-approximate-note')),
        findsOneWidget);
    expect(find.textContaining('based on latitude 65'), findsOneWidget);
    expect(find.text('6 Sun *'), findsOneWidget);

    // The times screen renders without an error for the same city.
    await tester.pumpWidget(app(const PrayerTimesScreen()));
    expect(find.textContaining('cannot be calculated'), findsNothing);
    expect(find.text('Tromso, Troms, Norway'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
