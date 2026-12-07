import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/calendar/hijri_month.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/prayer_calc.dart';
import 'package:holy_quran/features/ramadan/ramadan_calc.dart';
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

void main() {
  final start1448 = HijriMonths.toGregorian(const HijriDate(1448, 9, 1));

  test('1 Ramadan 1448 is day 1', () {
    final i = RamadanInfo.of(start1448)!;
    expect(i.isRamadan, isTrue);
    expect(i.day, 1);
    expect(i.year, 1448);
    expect(i.daysUntil, 0);
    expect(i.showDashboardCard, isTrue);
    expect(i.lastRecordYear, 1448);
    expect(i.length, anyOf(29, 30));
    expect(RamadanInfo.of(addDays(start1448, 9))!.day, 10);
  });

  test('last days of Shaban', () {
    final i = RamadanInfo.of(addDays(start1448, -1))!;
    expect(i.isRamadan, isFalse);
    expect(i.hijri.month, 8);
    expect(i.daysUntil, 1);
    expect(i.isLastDaysOfShaban, isTrue);
    expect(i.showDashboardCard, isTrue);
    expect(RamadanInfo.of(addDays(start1448, -3))!.showDashboardCard, isTrue);
    expect(RamadanInfo.of(addDays(start1448, -4))!.showDashboardCard, isFalse);
  });

  test('the Hijri adjustment moves the start', () {
    // +1: the Hijri date runs a day ahead, so Ramadan starts a day earlier.
    final early = RamadanInfo.of(addDays(start1448, -1), adjust: 1)!;
    expect(early.isRamadan, isTrue);
    expect(early.day, 1);
    expect(early.start, addDays(start1448, -1));
    // −1: a day later.
    final late = RamadanInfo.of(start1448, adjust: -1)!;
    expect(late.isRamadan, isFalse);
    expect(late.daysUntil, 1);
    expect(late.start, addDays(start1448, 1));
  });

  test('begins in N days, from December 2026', () {
    final today = DateTime(2026, 12, 7);
    final i = RamadanInfo.of(today)!;
    expect(i.hijri.month, 6); // Jumada al-Akhirah
    expect(i.year, 1448);
    expect(i.start, start1448);
    expect(i.daysUntil, daysBetween(today, start1448));
    expect(i.daysUntil, greaterThan(40));
    expect(i.showDashboardCard, isFalse);
    expect(i.lastRecordYear, 1447);
    expect(shortDate(DateTime(2027, 2, 8)), '8 Feb 2027');
  });

  test('after Ramadan the next one is a year on', () {
    final eid = HijriMonths.toGregorian(const HijriDate(1448, 10, 1));
    final i = RamadanInfo.of(eid)!;
    expect(i.isRamadan, isFalse);
    expect(i.year, 1449);
    expect(i.lastRecordYear, 1448);
    expect(i.daysUntil, greaterThan(320));
  });

  test('next Sehri / Iftar', () {
    final loc = PrayerCalc.locationOf(karachi);
    const s = PrayerSettings();
    final night = tz.TZDateTime(loc, 2027, 2, 10, 3);
    final a = FastTimes.compute(karachi, s, night);
    expect(a.nextIsSehri, isTrue);
    expect(a.nextTime, a.today.sehriEnds);
    expect(a.countdown(night), startsWith('Sehri ends in '));

    final noon = tz.TZDateTime(loc, 2027, 2, 10, 12);
    final b = FastTimes.compute(karachi, s, noon);
    expect(b.nextIsSehri, isFalse);
    expect(b.nextTime, b.today.iftar);
    expect(b.nextLabel, 'Iftar');
    expect(b.countdown(noon), matches(RegExp(r'^Iftar in \d\d:\d\d:\d\d$')));

    final late = tz.TZDateTime(loc, 2027, 2, 10, 22);
    final c = FastTimes.compute(karachi, s, late);
    expect(c.nextIsSehri, isTrue);
    expect(c.nextTime.day, 11);
    expect(c.today.date, DateTime(2027, 2, 10));
  });
}
