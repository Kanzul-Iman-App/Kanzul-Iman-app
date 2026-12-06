import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/prayer_calc.dart';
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

const delhi = City(
  name: 'New Delhi',
  countryCode: 'IN',
  countryName: 'India',
  state: 'Delhi',
  lat: 28.6139,
  lng: 77.2090,
  timeZone: 'Asia/Kolkata',
);

City city(String name, double lat, double lng, String zone) => City(
  name: name,
  countryCode: 'XX',
  countryName: 'X',
  state: '',
  lat: lat,
  lng: lng,
  timeZone: zone,
);

final tromso = city('Tromso', 69.6496, 18.9560, 'Europe/Oslo');
final murmansk = city('Murmansk', 68.9792, 33.0925, 'Europe/Moscow');
final longyearbyen = city(
  'Longyearbyen',
  78.2232,
  15.6267,
  'Arctic/Longyearbyen',
);
final mcMurdo = city('McMurdo', -77.846, 166.676, 'Antarctica/McMurdo');
final apia = city('Apia', -13.8333, -171.7667, 'Pacific/Apia');
final nukualofa = city("Nuku'alofa", -21.1394, -175.2049, 'Pacific/Tongatapu');
final auckland = city('Auckland', -36.8485, 174.7633, 'Pacific/Auckland');
final london = city('London', 51.5074, -0.1278, 'Europe/London');

void expectOrdered(DayTimes t) {
  final times = PrayerSlot.values.map(t.timeOf).toList();
  for (var i = 1; i < times.length; i++) {
    expect(
      times[i].isAfter(times[i - 1]),
      isTrue,
      reason:
          '${PrayerSlot.values[i].name} not after '
          '${PrayerSlot.values[i - 1].name}',
    );
  }
}

/// Reference times from api.aladhan.com (method=1 Karachi, school=1 Hanafi).
const refs = {
  '2026-01-15': ['05:58', '07:19', '12:41', '16:28', '18:04', '19:24'],
  '2026-06-21': ['04:14', '05:43', '12:34', '17:16', '19:24', '20:53'],
};

int minutesOf(String hhmm) {
  final p = hhmm.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

void main() {
  const s = PrayerSettings();

  setUpAll(PrayerCalc.ensureTimeZones);

  test('defaults: Karachi method, Hanafi Asr', () {
    expect(s.method, CalcMethodChoice.karachi);
    expect(s.hanafiAsr, isTrue);
    expect(s.highLatitudeRule, HighLatRule.middleOfTheNight);
  });

  for (final e in refs.entries) {
    test('Karachi ${e.key} matches the reference within 2 minutes', () {
      final d = DateTime.parse(e.key);
      final t = PrayerCalc.forDay(karachi, d, s);
      for (final slot in PrayerSlot.values) {
        final got = t.timeOf(slot);
        expect(got.location.name, 'Asia/Karachi');
        expect(got.timeZoneOffset, const Duration(hours: 5));
        expect(got.day, d.day, reason: slot.name);
        final diff =
            (got.hour * 60 + got.minute) - minutesOf(e.value[slot.index]);
        expect(
          diff.abs(),
          lessThanOrEqualTo(2),
          reason:
              '${slot.name}: got ${formatClock(got, use24h: true)}, '
              'expected ${e.value[slot.index]}',
        );
      }
    });
  }

  test('times are in order, extras are consistent', () {
    final t = PrayerCalc.forDay(karachi, DateTime(2026, 3, 10), s);
    final times = PrayerSlot.values.map(t.timeOf).toList();
    for (var i = 1; i < times.length; i++) {
      expect(times[i].isAfter(times[i - 1]), isTrue);
    }
    expect(t.sehriEnds, t.fajr);
    expect(t.iftar, t.maghrib);
    expect(t.ishraq.difference(t.sunrise), const Duration(minutes: 20));
    expect(t.chasht.isAfter(t.ishraq), isTrue);
    expect(t.chasht.isBefore(t.zawalStart), isTrue);
    expect(t.zawalEnd, t.dhuhr);
    expect(t.makruhWindows, hasLength(3));
  });

  test("Shafi'i Asr is earlier than Hanafi", () {
    final d = DateTime(2026, 1, 15);
    final h = PrayerCalc.forDay(karachi, d, s);
    final sh = PrayerCalc.forDay(karachi, d, s.copyWith(hanafiAsr: false));
    expect(sh.asr.isBefore(h.asr), isTrue);
  });

  test('Delhi uses Asia/Kolkata (+5:30)', () {
    final t = PrayerCalc.forDay(delhi, DateTime(2026, 1, 15), s);
    expect(t.fajr.timeZoneOffset, const Duration(hours: 5, minutes: 30));
    // Reference (aladhan): Fajr 05:52, Maghrib 17:46.
    expect(
      (t.fajr.hour * 60 + t.fajr.minute - minutesOf('05:52')).abs(),
      lessThanOrEqualTo(2),
    );
    expect(
      (t.maghrib.hour * 60 + t.maghrib.minute - minutesOf('17:46')).abs(),
      lessThanOrEqualTo(2),
    );
  });

  test('unknown time zone falls back to UTC', () {
    const c = City(
      name: 'X',
      countryCode: 'XX',
      countryName: 'X',
      state: '',
      lat: 0,
      lng: 0,
      timeZone: 'Nowhere/Nothing',
    );
    final t = PrayerCalc.forDay(c, DateTime(2026, 1, 15), s);
    expect(t.dhuhr.timeZoneOffset, Duration.zero);
  });

  test('offsets shift times', () {
    final d = DateTime(2026, 1, 15);
    final base = PrayerCalc.forDay(karachi, d, s);
    final shifted = PrayerCalc.forDay(
      karachi,
      d,
      s.withOffset(PrayerSlot.fajr, 5).withOffset(PrayerSlot.isha, -10),
    );
    expect(shifted.fajr.difference(base.fajr), const Duration(minutes: 5));
    expect(shifted.isha.difference(base.isha), const Duration(minutes: -10));
    expect(shifted.dhuhr, base.dhuhr);
  });

  test('current and next, rolling into tomorrow after Isha', () {
    final d = DateTime(2026, 1, 15);
    final t = PrayerCalc.forDay(karachi, d, s);
    final loc = tz.getLocation('Asia/Karachi');

    // Isha (from the previous evening) lasts until Fajr.
    final early = tz.TZDateTime(loc, 2026, 1, 15, 3);
    expect(t.current(early), PrayerSlot.isha);
    expect(t.next(early).slot, PrayerSlot.fajr);

    final afternoon = t.dhuhr.add(const Duration(minutes: 30));
    expect(t.current(afternoon), PrayerSlot.dhuhr);
    expect(t.next(afternoon).slot, PrayerSlot.asr);

    final morning = t.fajr.add(const Duration(minutes: 1));
    expect(t.next(morning).slot, PrayerSlot.sunrise);
    expect(t.next(morning, includeSunrise: false).slot, PrayerSlot.dhuhr);

    final late = t.isha.add(const Duration(minutes: 1));
    expect(t.current(late), PrayerSlot.isha);
    final n = t.next(late);
    final tomorrow = PrayerCalc.forDay(karachi, DateTime(2026, 1, 16), s);
    expect(n.slot, PrayerSlot.fajr);
    expect(n.time, tomorrow.fajr);
    expect(n.time.day, 16);
  });

  group('polar days and nights do not throw', () {
    final cases = {
      'Tromso winter': (tromso, DateTime(2026, 12, 6)),
      'Tromso summer': (tromso, DateTime(2026, 6, 21)),
      'Murmansk winter': (murmansk, DateTime(2026, 12, 21)),
      'Murmansk summer': (murmansk, DateTime(2026, 6, 21)),
      'Longyearbyen winter': (longyearbyen, DateTime(2026, 12, 6)),
      'Longyearbyen summer': (longyearbyen, DateTime(2026, 6, 21)),
      'McMurdo summer': (mcMurdo, DateTime(2026, 12, 21)),
      'McMurdo winter': (mcMurdo, DateTime(2026, 6, 21)),
    };
    for (final e in cases.entries) {
      test(e.key, () {
        final (c, d) = e.value;
        final t = PrayerCalc.forDay(c, d, s);
        expect(t.approximate, isTrue);
        expect(t.approximateLatitude!.abs(), lessThanOrEqualTo(65));
        expect(t.approximateLatitude!.sign, c.lat.sign);
        expect(t.dhuhr.day, d.day);
        expectOrdered(t);
        // Other methods and rules too.
        for (final m in CalcMethodChoice.values) {
          for (final r in HighLatRule.values) {
            expectOrdered(
              PrayerCalc.forDay(
                c,
                d,
                s.copyWith(method: m, highLatitudeRule: r),
              ),
            );
          }
        }
      });
    }

    test('Tromso months and next() across the polar night', () {
      for (final m in [6, 12]) {
        expect(
          PrayerCalc.forMonth(tromso, 2026, m, s),
          hasLength(m == 6 ? 30 : 31),
        );
      }
      final t = PrayerCalc.forDay(tromso, DateTime(2026, 12, 6), s);
      final late = t.isha.add(const Duration(minutes: 1));
      expect(t.next(late).slot, PrayerSlot.fajr);
      expect(
        t.current(t.fajr.subtract(const Duration(minutes: 1))),
        PrayerSlot.isha,
      );
    });

    test('normal places are not approximate', () {
      final t = PrayerCalc.forDay(karachi, DateTime(2026, 12, 6), s);
      expect(t.approximate, isFalse);
      expect(t.approximateLatitude, isNull);
      expect(
        PrayerCalc.forDay(london, DateTime(2026, 6, 21), s).approximate,
        isFalse,
      );
    });
  });

  group('date line', () {
    test('Apia 2026-12-06 times fall on 6 December (aladhan reference)', () {
      final t = PrayerCalc.forDay(apia, DateTime(2026, 12, 6), s);
      expect(t.fajr.timeZoneOffset, const Duration(hours: 13));
      for (final slot in PrayerSlot.values) {
        expect(t.timeOf(slot).day, 6, reason: slot.name);
      }
      expect(
        (t.fajr.hour * 60 + t.fajr.minute - minutesOf('04:32')).abs(),
        lessThanOrEqualTo(2),
      );
      expect(
        (t.isha.hour * 60 + t.isha.minute - minutesOf('20:05')).abs(),
        lessThanOrEqualTo(2),
      );
      expectOrdered(t);
    });

    test("Nuku'alofa and Auckland stay on the right day", () {
      for (final c in [nukualofa, auckland]) {
        for (final d in [DateTime(2026, 12, 6), DateTime(2026, 6, 21)]) {
          final t = PrayerCalc.forDay(c, d, s);
          for (final slot in PrayerSlot.values) {
            expect(t.timeOf(slot).day, d.day, reason: '${c.name} ${slot.name}');
          }
          expect(t.dhuhr.hour, inInclusiveRange(11, 13), reason: c.name);
          expectOrdered(t);
        }
      }
      // Auckland 2026-12-06 (NZDT): Zuhr about 13:13.
      final a = PrayerCalc.forDay(auckland, DateTime(2026, 12, 6), s);
      expect(a.dhuhr.timeZoneOffset, const Duration(hours: 13));
      expect(
        (a.dhuhr.hour * 60 + a.dhuhr.minute - minutesOf('13:13')).abs(),
        lessThanOrEqualTo(3),
      );
    });
  });

  test("London summer: yesterday's Isha after midnight", () {
    final y = PrayerCalc.forDay(london, DateTime(2026, 6, 21), s);
    // Isha falls after midnight, on 22 June.
    expect(y.isha.day, 22);
    final t = PrayerCalc.forDay(london, DateTime(2026, 6, 22), s);
    final loc = tz.getLocation('Europe/London');
    final before = tz.TZDateTime(loc, 2026, 6, 22, 0, 15);
    expect(before.isBefore(y.isha), isTrue);
    expect(t.current(before), PrayerSlot.maghrib);
    final n = t.next(before);
    expect(n.slot, PrayerSlot.isha);
    expect(n.time, y.isha);
    expect(t.next(before, includeSunrise: false).time, y.isha);

    // With the middle-of-the-night rule that Isha coincides with this
    // day's Fajr, which then takes over.
    expect(t.current(y.isha), PrayerSlot.fajr);
    expect(t.next(y.isha).slot, PrayerSlot.sunrise);

    // Long before this day: nothing has begun.
    expect(t.current(tz.TZDateTime(loc, 2026, 6, 21, 12)), isNull);
  });

  test('hijriAdjust is clamped to -2..2', () {
    expect(PrayerSettings.fromJson(const {'hijriAdjust': 9}).hijriAdjust, 2);
    expect(PrayerSettings.fromJson(const {'hijriAdjust': -7}).hijriAdjust, -2);
    expect(PrayerSettings.fromJson(const {'hijriAdjust': 1}).hijriAdjust, 1);
  });

  test('forMonth returns every day', () {
    expect(PrayerCalc.forMonth(karachi, 2024, 2, s), hasLength(29));
    expect(PrayerCalc.forMonth(karachi, 2026, 12, s), hasLength(31));
  });

  test('settings json round trip', () {
    final x = s.copyWith(
      method: CalcMethodChoice.ummAlQura,
      hanafiAsr: false,
      highLatitudeRule: HighLatRule.twilightAngle,
      hijriAdjust: -1,
      offsetMinutes: {PrayerSlot.maghrib: 3},
    );
    expect(PrayerSettings.fromJson(x.toJson()), x);
    expect(PrayerSettings.fromJson(const {}), s);
  });

  test('hijri date and formatting', () {
    // 1 Ramadan 1447 is 18 February 2026 in Umm al-Qura.
    final h = PrayerCalc.hijriOf(DateTime(2026, 2, 18))!;
    expect([h.hDay, h.hMonth, h.hYear], [1, 9, 1447]);
    final h2 = PrayerCalc.hijriOf(DateTime(2026, 2, 18), adjust: -1)!;
    expect(h2.hMonth, 8);
    expect(PrayerCalc.hijriString(DateTime(1900, 1, 1)), '');
    expect(formatClock(DateTime(2026, 1, 1, 0, 5)), '12:05 am');
    expect(formatClock(DateTime(2026, 1, 1, 13, 7)), '1:07 pm');
    expect(formatClock(DateTime(2026, 1, 1, 13, 7), use24h: true), '13:07');
    expect(
      formatCountdown(const Duration(hours: 1, minutes: 2, seconds: 3)),
      '01:02:03',
    );
  });
}
