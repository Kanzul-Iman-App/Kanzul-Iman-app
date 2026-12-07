import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/calendar/hijri_month.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/city_picker_screen.dart';
import 'package:holy_quran/features/prayer_times/prayer_store.dart';
import 'package:holy_quran/features/ramadan/ramadan_calc.dart';
import 'package:holy_quran/features/ramadan/ramadan_screen.dart';
import 'package:holy_quran/features/ramadan/ramadan_store.dart';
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

Widget app() => MaterialApp(theme: buildTheme(), home: const RamadanScreen());

/// Noon in Karachi (UTC+5) on [d].
DateTime karachiNoon(DateTime d) => DateTime.utc(d.year, d.month, d.day, 7);

String plain(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).textSpan?.toPlainText() ??
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  final store = RamadanStore.instance;
  final start1448 = HijriMonths.toGregorian(const HijriDate(1448, 9, 1));

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await PrayerStore.instance.load();
    await store.load();
  });

  tearDown(() => RamadanClock.now = DateTime.now);

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
  }

  /// Scrolls the screen until [f] is built and visible.
  Future<void> reveal(WidgetTester tester, Finder f, {bool up = false}) async {
    await tester.scrollUntilVisible(
      f,
      up ? -200 : 200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapCell(
    WidgetTester tester,
    String key, {
    bool long = false,
  }) async {
    final f = find.byKey(ValueKey(key));
    await reveal(tester, f);
    long ? await tester.longPress(f) : await tester.tap(f);
    await tester.pumpAndSettle();
  }

  testWidgets('no city, outside Ramadan', (tester) async {
    RamadanClock.now = () => karachiNoon(DateTime(2026, 12, 7));
    // Wide enough for the city picker's rows in the test font.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
    expect(find.text('Choose city'), findsOneWidget);
    expect(find.byKey(const ValueKey('ramadan-countdown')), findsNothing);
    final header = plain(tester, 'ramadan-header');
    final days = daysBetween(DateTime(2026, 12, 7), start1448);
    expect(
      header,
      'Ramadan 1448 begins in $days days (≈ ${shortDate(start1448)})',
    );
    expect(find.text('Record of Ramadan 1447 AH'), findsOneWidget);
    expect(find.byKey(const ValueKey('ramadan-year')), findsNothing);
    // The button opens the Prayer Times city picker.
    await tester.tap(find.text('Choose city'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(CityPickerScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('shows the moon sighting note', (tester) async {
    RamadanClock.now = () => karachiNoon(DateTime(2026, 12, 7));
    await pumpScreen(tester);
    await tester.scrollUntilVisible(
      find.byKey(const ValueKey('ramadan-note')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text(kRamadanNote), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('in Ramadan: times, countdown, fasts and taraweeh', (
    tester,
  ) async {
    await PrayerStore.instance.setCity(karachi);
    final day3 = DateTime(start1448.year, start1448.month, start1448.day + 2);
    RamadanClock.now = () => karachiNoon(day3);
    await pumpScreen(tester);
    expect(find.text('Karachi, Sindh, Pakistan'), findsOneWidget);
    expect(find.text('Sehri ends'), findsOneWidget);
    expect(plain(tester, 'ramadan-countdown'), startsWith('Iftar in '));
    expect(plain(tester, 'ramadan-header'), 'Ramadan day 3');
    expect(find.text('This Ramadan (1448 AH)'), findsOneWidget);
    // The countdown ticks.
    final before = plain(tester, 'ramadan-countdown');
    final t0 = karachiNoon(day3);
    RamadanClock.now = () => t0.add(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    expect(plain(tester, 'ramadan-countdown'), isNot(before));

    await tapCell(tester, 'fast-1');
    await tester.tap(find.widgetWithText(ListTile, 'Fasted'));
    await tester.pumpAndSettle();
    expect(store.fast(1448, 1), FastStatus.fasted);

    await tapCell(tester, 'fast-2');
    await tester.tap(find.widgetWithText(ListTile, 'Excused: travel'));
    await tester.pumpAndSettle();
    expect(store.fast(1448, 2), FastStatus.travel);

    await tapCell(tester, 'taraweeh-2');
    expect(store.taraweeh(1448, 2), 20);
    await tapCell(tester, 'taraweeh-3', long: true);
    await tester.tap(find.widgetWithText(ListTile, '8 rakats'));
    await tester.pumpAndSettle();
    expect(store.taraweeh(1448, 3), 8);

    await reveal(tester, find.byKey(const ValueKey('stat-kept')));
    expect(plain(tester, 'stat-kept'), 'Fasts kept: 1');
    expect(plain(tester, 'stat-owed'), 'Qaza owed: 1');
    expect(plain(tester, 'stat-taraweeh'), 'Taraweeh nights: 2');

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('outside Ramadan: browse past years and mark qaza made up', (
    tester,
  ) async {
    await PrayerStore.instance.setCity(karachi);
    store.setFast(1446, 4, FastStatus.missed);
    store.setFast(1447, 5, FastStatus.illness);
    RamadanClock.now = () => karachiNoon(DateTime(2026, 12, 7));
    await pumpScreen(tester);
    // Today's times are still shown, for nafl fasts.
    expect(find.text('Iftar'), findsOneWidget);
    expect(find.byKey(const ValueKey('ramadan-countdown')), findsOneWidget);
    expect(find.text('Record of Ramadan 1447 AH'), findsOneWidget);

    await tapCell(tester, 'fast-5');
    await tester.tap(find.widgetWithText(ListTile, 'Qaza made up'));
    await tester.pumpAndSettle();
    expect(store.fast(1447, 5), FastStatus.madeUp);

    final picker = find.byKey(const ValueKey('ramadan-year'));
    await reveal(tester, picker, up: true);
    await tester.tap(picker);
    await tester.pumpAndSettle();
    await tester.tap(find.text('1446 AH').last);
    await tester.pumpAndSettle();
    expect(find.text('Record of Ramadan 1446 AH'), findsOneWidget);
    await reveal(tester, find.byKey(const ValueKey('stat-owed')));
    expect(plain(tester, 'stat-owed'), 'Qaza owed: 1');
    await tester.pumpWidget(const SizedBox());
  });
}
