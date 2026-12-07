import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/calendar/hijri_month.dart';
import 'package:holy_quran/features/calendar/islamic_events.dart';
import 'package:holy_quran/features/prayer_times/prayer_calc.dart';

void main() {
  group('conversions', () {
    test('1 Ramadan 1447 is 18 Feb 2026 (Umm al-Qura)', () {
      expect(HijriMonths.toGregorian(const HijriDate(1447, 9, 1)),
          DateTime(2026, 2, 18));
      expect(HijriMonths.fromGregorian(DateTime(2026, 2, 18)),
          const HijriDate(1447, 9, 1));
    });

    test('7 Dec 2026 is 27 Jumada-al-Akhirah 1448', () {
      final h = HijriMonths.fromGregorian(DateTime(2026, 12, 7))!;
      expect(h, const HijriDate(1448, 6, 27));
      expect(h.monthName, 'Jumada-al-Akhirah');
      expect(h.label, '27 Jumada-al-Akhirah 1448 AH');
    });

    test('round trip over several years', () {
      var d = DateTime(2024, 1, 1);
      for (var i = 0; i < 1200; i++) {
        final h = HijriMonths.fromGregorian(d)!;
        expect(HijriMonths.toGregorian(h), d);
        d = DateTime(d.year, d.month, d.day + 1);
      }
    });

    test('agrees with PrayerCalc.hijriOf, with adjustments', () {
      for (final adj in [-2, -1, 0, 1, 2]) {
        for (final d in [DateTime(2026, 2, 18), DateTime(2026, 12, 7)]) {
          final a = PrayerCalc.hijriOf(d, adjust: adj)!;
          final b = HijriMonths.fromGregorian(d, adjust: adj)!;
          expect(b, HijriDate(a.hYear, a.hMonth, a.hDay));
          expect(HijriMonths.toGregorian(b, adjust: adj), d);
        }
      }
    });

    test('adjustment shifts the Gregorian date the other way', () {
      const h = HijriDate(1447, 9, 1);
      expect(HijriMonths.toGregorian(h, adjust: 1), DateTime(2026, 2, 17));
      expect(HijriMonths.toGregorian(h, adjust: -1), DateTime(2026, 2, 19));
      expect(HijriMonths.fromGregorian(DateTime(2026, 2, 18), adjust: -1),
          const HijriDate(1447, 8, 29));
    });

    test('invalid day throws', () {
      expect(() => HijriMonths.toGregorian(const HijriDate(1447, 9, 31)),
          throwsRangeError);
    });
  });

  group('months', () {
    test('lengths are 29 or 30 and a year is 354 or 355 days', () {
      for (var y = 1440; y <= 1460; y++) {
        var total = 0;
        for (var m = 1; m <= 12; m++) {
          final n = HijriMonths.daysIn(y, m);
          expect(n, anyOf(29, 30));
          total += n;
        }
        expect(total, anyOf(354, 355));
      }
      expect(HijriMonths.daysIn(1447, 9), 30);
      expect(HijriMonths.daysIn(1448, 6), 29);
    });

    test('monthDays are consecutive Gregorian days with events', () {
      final days = HijriMonths.monthDays(1447, 9);
      expect(days.length, 30);
      expect(days.first.gregorian, DateTime(2026, 2, 18));
      for (var i = 1; i < days.length; i++) {
        expect(days[i].gregorian,
            DateTime(2026, 2, 18 + i));
        expect(days[i].hijri.day, i + 1);
      }
      expect(days[26].events.map((e) => e.title),
          contains('Laylat-ul-Qadr (27th night)'));
      expect(days[26].hasMajor, isTrue);
      // The next month starts the day after.
      final shawwal = HijriMonths.monthDays(1447, 10);
      expect(shawwal.first.gregorian, DateTime(2026, 3, 20));
      expect(shawwal.first.events.first.title, 'Eid-ul-Fitr');
    });

    test('adjusted month moves every day', () {
      final a = HijriMonths.monthDays(1447, 9);
      final b = HijriMonths.monthDays(1447, 9, adjust: -1);
      for (var i = 0; i < a.length; i++) {
        expect(b[i].gregorian, a[i].gregorian.add(const Duration(days: 1)));
      }
    });

    test('shift wraps years', () {
      expect(HijriMonths.shift(1447, 12, 1), (1448, 1));
      expect(HijriMonths.shift(1448, 1, -1), (1447, 12));
      expect(HijriMonths.shift(1447, 5, 24), (1449, 5));
    });

    test('range limits', () {
      expect(HijriMonths.inRange(1356, 1), isTrue);
      expect(HijriMonths.inRange(1500, 12), isTrue);
      expect(HijriMonths.inRange(1355, 12), isFalse);
      expect(HijriMonths.inRange(1501, 1), isFalse);
      expect(HijriMonths.canShift(1356, 1, -1), isFalse);
      expect(HijriMonths.canShift(1500, 12, 1), isFalse);
      expect(HijriMonths.canShift(1500, 11, 1), isTrue);
      expect(() => HijriMonths.daysIn(1501, 1), throwsRangeError);
      expect(HijriMonths.fromGregorian(DateTime(1900)), isNull);
      expect(HijriMonths.fromGregorian(DateTime(2090)), isNull);
      expect(HijriMonths.monthDays(1356, 1).first.gregorian,
          DateTime(1937, 3, 14));
      expect(HijriMonths.monthDays(1500, 12).last.gregorian,
          DateTime(2077, 11, 16));
    });

    test('names', () {
      expect(kHijriMonthNames.length, 12);
      expect(kHijriMonthNamesArabic.length, 12);
      expect(const HijriDate(1448, 3, 12).monthName, 'Rabi-ul-Awwal');
    });
  });

  group('events', () {
    String titles(int m, int d, {bool minor = true}) =>
        eventsOn(m, d, includeMinor: minor).map((e) => e.title).join('|');

    test('well-known days', () {
      expect(titles(1, 1), 'Islamic New Year');
      expect(titles(1, 10), 'Ashura');
      expect(titles(2, 25), 'Urs-e-Ala Hazrat');
      expect(titles(3, 12), contains('Milad-un-Nabi'));
      expect(titles(4, 11), 'Gyarhwin Sharif');
      expect(titles(7, 6), contains('Gharib Nawaz'));
      expect(titles(7, 27), 'Shab-e-Meraj');
      expect(titles(9, 1), 'Ramadan begins');
      expect(titles(9, 17), 'Ghazwa-e-Badr');
      expect(titles(10, 1), 'Eid-ul-Fitr');
      expect(titles(12, 9), 'Day of Arafah');
      expect(titles(12, 10), 'Eid-ul-Adha');
      expect(titles(5, 20), '');
    });

    test('Shab-e-Barat is on 15 Sha\'ban, night before, with Ayyam-ul-Bid',
        () {
      final e = eventsOn(8, 15);
      expect(e.first.title, 'Shab-e-Barat');
      expect(e.first.isMajor, isTrue);
      expect(e.first.nightBefore, isTrue);
      expect(e.first.description, contains('Maghrib'));
      expect(e.last.title, 'Ayyam-ul-Bid');
      expect(titles(8, 15, minor: false), 'Shab-e-Barat');
    });

    test('odd nights of Ramadan', () {
      for (final d in [21, 23, 25, 27, 29]) {
        final e = eventsOn(9, d);
        expect(e, hasLength(1), reason: 'day $d');
        expect(e.single.nightBefore, isTrue);
      }
      expect(eventsOn(9, 27).single.isMajor, isTrue);
      expect(eventsOn(9, 22), isEmpty);
    });

    test('Ayyam-ul-Bid recurs but not in Ramadan or on 13 Dhul-Hijjah', () {
      for (final m in [1, 2, 5, 11]) {
        for (final d in [13, 14, 15]) {
          expect(titles(m, d), contains('Ayyam-ul-Bid'));
        }
        expect(titles(m, 16), isNot(contains('Ayyam-ul-Bid')));
      }
      expect(titles(9, 14), isEmpty);
      expect(titles(12, 13), isNot(contains('Ayyam-ul-Bid')));
      expect(titles(12, 14), contains('Ayyam-ul-Bid'));
    });

    test('Hajj days 8 to 13 Dhul-Hijjah all have an event', () {
      for (var d = 8; d <= 13; d++) {
        expect(eventsOn(12, d, includeMinor: false), isNotEmpty);
      }
    });
  });

  group('upcoming', () {
    test('ordered, with days left', () {
      final today = DateTime(2026, 12, 7); // 27 Jumada-al-Akhirah 1448
      final list = HijriMonths.upcoming(today, count: 20);
      expect(list.length, 20);
      expect(list.first.event.title, contains('Gharib Nawaz'));
      expect(list.first.hijri, const HijriDate(1448, 7, 6));
      expect(list.first.gregorian,
          HijriMonths.toGregorian(const HijriDate(1448, 7, 6)));
      for (var i = 0; i < list.length; i++) {
        expect(list[i].daysLeft,
            daysBetween(today, list[i].gregorian));
        if (i > 0) {
          expect(list[i].daysLeft, greaterThanOrEqualTo(list[i - 1].daysLeft));
        }
        expect(list[i].event.isMinor, isFalse);
      }
      final titles = list.map((e) => e.event.title).toList();
      expect(titles.indexOf('Shab-e-Meraj'),
          lessThan(titles.indexOf('Shab-e-Barat')));
      expect(titles.indexOf('Shab-e-Barat'),
          lessThan(titles.indexOf('Eid-ul-Fitr')));
    });

    test('an event today counts 0; a night event tomorrow is tonight', () {
      final eid = HijriMonths.toGregorian(const HijriDate(1448, 10, 1));
      final u = HijriMonths.upcoming(eid, count: 1).single;
      expect(u.event.title, 'Eid-ul-Fitr');
      expect(u.daysLeft, 0);
      expect(u.countdown, 'Today');

      final barat = HijriMonths.toGregorian(const HijriDate(1448, 8, 15));
      final eve = DateTime(barat.year, barat.month, barat.day - 1);
      final v = HijriMonths.upcoming(eve, count: 1).single;
      expect(v.event.title, 'Shab-e-Barat');
      expect(v.countdown, 'Tonight');
    });

    test('includeMinor adds Ayyam-ul-Bid; adjustment moves dates', () {
      final today = DateTime(2026, 12, 7);
      final withMinor =
          HijriMonths.upcoming(today, count: 50, includeMinor: true);
      expect(withMinor.any((u) => u.event.isMinor), isTrue);

      final a = HijriMonths.upcoming(today, count: 3);
      final b = HijriMonths.upcoming(today, count: 3, adjust: -1);
      expect(b.first.event.title, a.first.event.title);
      expect(b.first.daysLeft, a.first.daysLeft + 1);
    });

    test('stops at the end of the supported range', () {
      expect(HijriMonths.upcoming(DateTime(2090)), isEmpty);
      final late = HijriMonths.upcoming(DateTime(2077, 11, 1), count: 50);
      expect(late.length, lessThan(50));
    });
  });
}
