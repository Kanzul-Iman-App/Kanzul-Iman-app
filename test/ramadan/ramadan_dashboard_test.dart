import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/features/calendar/hijri_month.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/prayer_store.dart';
import 'package:holy_quran/features/ramadan/ramadan_calc.dart';
import 'package:holy_quran/features/ramadan/ramadan_screen.dart';
import 'package:holy_quran/features/ramadan/ramadan_store.dart';
import 'package:holy_quran/screens/dashboard_screen.dart';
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

DateTime karachiNoon(DateTime d) => DateTime.utc(d.year, d.month, d.day, 7);

void main() {
  final start1448 = HijriMonths.toGregorian(const HijriDate(1448, 9, 1));
  const card = ValueKey('ramadan-card');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppState.instance.load();
    // The dashboard's resume banner needs the page layout.
    if (!QuranRepo.instance.loaded) {
      QuranRepo.instance.parse(
        File('assets/data/pages.json').readAsStringSync(),
      );
    }
    await PrayerStore.instance.load();
    await RamadanStore.instance.load();
  });

  tearDown(() => RamadanClock.now = DateTime.now);

  Future<Size> pumpDashboard(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    // The test font is much wider than a phone's, so give the tiles room.
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: buildTheme(), home: const DashboardScreen()),
    );
    await tester.pump();
    return tester.getSize(find.byType(FeatureTile).first);
  }

  testWidgets('hidden outside Ramadan and without a city', (tester) async {
    RamadanClock.now = () => karachiNoon(DateTime(2026, 12, 7));
    final plain = await pumpDashboard(tester);
    expect(find.byKey(card), findsNothing);

    // In Ramadan but no city: still hidden.
    RamadanClock.now = () => karachiNoon(start1448);
    await tester.pumpWidget(const SizedBox());
    expect(await pumpDashboard(tester), plain);
    expect(find.byKey(card), findsNothing);

    // City set, outside Ramadan: hidden, tiles unchanged.
    await PrayerStore.instance.setCity(karachi);
    RamadanClock.now = () => karachiNoon(DateTime(2026, 12, 7));
    await tester.pumpWidget(const SizedBox());
    expect(await pumpDashboard(tester), plain);
    expect(find.byKey(card), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shown in Ramadan with a city; opens the Ramadan screen', (
    tester,
  ) async {
    final noCard = await pumpDashboard(tester);
    await tester.pumpWidget(const SizedBox());

    await PrayerStore.instance.setCity(karachi);
    RamadanClock.now = () => karachiNoon(
      DateTime(start1448.year, start1448.month, start1448.day + 4),
    );
    final withCard = await pumpDashboard(tester);
    expect(find.byKey(card), findsOneWidget);
    expect(find.text('Ramadan day 5'), findsOneWidget);
    final line = tester
        .widget<Text>(find.byKey(const ValueKey('ramadan-card-line')))
        .data!;
    expect(
      line,
      matches(
        RegExp(
          r'^Sehri ends \d+:\d\d am · Iftar \d+:\d\d pm · Iftar in \d\d:\d\d:\d\d$',
        ),
      ),
    );
    // The grid shrank to make room and nothing overflowed.
    expect(withCard.height, lessThanOrEqualTo(noCard.height));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(card));
    await tester.pumpAndSettle();
    expect(find.byType(RamadanScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shown in the last days of Shaban', (tester) async {
    await PrayerStore.instance.setCity(karachi);
    RamadanClock.now = () => karachiNoon(
      DateTime(start1448.year, start1448.month, start1448.day - 2),
    );
    await pumpDashboard(tester);
    expect(find.byKey(card), findsOneWidget);
    expect(find.text('Ramadan begins in 2 days'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
