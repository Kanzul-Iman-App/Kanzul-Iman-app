import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/prayer_calc.dart';
import 'package:holy_quran/features/prayer_times/prayer_widget_service.dart';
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

void main() {
  test('payload has 30 days of five prayers in order', () {
    final loc = PrayerCalc.locationOf(karachi);
    final now = tz.TZDateTime(loc, 2026, 12, 31, 21, 0);
    final p = PrayerWidgetService.buildPayload(
        karachi, const PrayerSettings(), now);
    // Must survive JSON (the Kotlin side parses it).
    final j = jsonDecode(jsonEncode(p)) as Map<String, dynamic>;
    expect(j['name'], 'Karachi');
    expect(j['city'], 'Karachi, Sindh, Pakistan');
    expect(j['tz'], 'Asia/Karachi');
    final days = j['days'] as List;
    expect(PrayerWidgetService.kDays, 30);
    expect(days, hasLength(30));
    expect([for (final d in days.take(3)) d['date']],
        ['2026-12-31', '2027-01-01', '2027-01-02']);
    expect(days.last['date'], '2027-01-29');
    // Karachi is UTC+5 all year.
    expect(days.every((d) => d['off'] == 300), isTrue);
    // Compact: about 10 KB for 30 days.
    expect(jsonEncode(p).length, lessThan(16000));
    expect(days[1]['weekday'], 'Fri');
    expect(days.first['hijri'], isNotEmpty);

    var last = 0;
    for (final d in days) {
      final times = d['times'] as List;
      expect([for (final t in times) t['k']],
          ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']);
      for (final t in times) {
        expect(t['t'] as int, greaterThan(last));
        last = t['t'] as int;
      }
    }

    // Matches the calculator, and the next prayer after 9 pm is tomorrow's
    // Fajr (what the widget will pick).
    final today = PrayerCalc.forDay(
        karachi, DateTime(2026, 12, 31), const PrayerSettings());
    expect(days[0]['times'][0]['t'], today.fajr.millisecondsSinceEpoch);
    expect((days[0]['times'][0] as Map).keys, ['k', 'l', 't']);
    final next = today.next(now, includeSunrise: false);
    final firstAhead = [
      for (final d in days) ...(d['times'] as List)
    ].firstWhere((t) => (t['t'] as int) > now.millisecondsSinceEpoch);
    expect(firstAhead['k'], 'fajr');
    expect(firstAhead['t'], next.time.millisecondsSinceEpoch);
  });

  test('offset follows daylight saving time', () {
    const london = City(
      name: 'London',
      countryCode: 'GB',
      countryName: 'United Kingdom',
      state: 'England',
      lat: 51.5074,
      lng: -0.1278,
      timeZone: 'Europe/London',
    );
    final loc = PrayerCalc.locationOf(london);
    // 20 March 2026; summer time starts on 29 March.
    final now = tz.TZDateTime(loc, 2026, 3, 20, 12);
    final p = PrayerWidgetService.buildPayload(
        london, const PrayerSettings(), now);
    final days = {
      for (final d in p['days'] as List) d['date']: d['off'],
    };
    expect(days['2026-03-28'], 0);
    expect(days['2026-03-29'], 60);
  });

  test('update() is a no-op off-device and never throws', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await PrayerWidgetService.instance.update();
  });
}
