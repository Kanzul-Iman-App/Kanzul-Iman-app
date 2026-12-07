/// Ramadan helpers (pure Dart): where today falls relative to Ramadan, and
/// today's Sehri / Iftar with the next of them for a countdown.
///
/// Dates follow the Umm al-Qura calendar with the user's Hijri adjustment,
/// like the Islamic Calendar module (see hijri_month.dart).
library;

import 'package:timezone/timezone.dart' as tz;

import '../calendar/hijri_month.dart';
import '../prayer_times/city_db.dart';
import '../prayer_times/prayer_calc.dart';

/// The Hijri month of Ramadan.
const kRamadanMonth = 9;

/// The current time; replaceable in tests.
class RamadanClock {
  RamadanClock._();

  static DateTime Function() now = DateTime.now;

  /// The current time at [city] (its own time zone).
  static tz.TZDateTime nowIn(City city) =>
      tz.TZDateTime.from(now(), PrayerCalc.locationOf(city));

  /// Today's date (date only): at [city] when given, else on the phone.
  static DateTime today([City? city]) {
    final n = city == null ? now() : nowIn(city);
    return DateTime(n.year, n.month, n.day);
  }
}

/// Where a day falls relative to Ramadan.
class RamadanInfo {
  /// The Hijri date of the day.
  final HijriDate hijri;

  /// The Ramadan this day belongs to (if in Ramadan) or the next one.
  final int year;

  /// The Gregorian day of 1 Ramadan of [year].
  final DateTime start;

  /// Days from the day to [start]; 0 or less once Ramadan has begun.
  final int daysUntil;

  /// 29 or 30.
  final int length;

  const RamadanInfo({
    required this.hijri,
    required this.year,
    required this.start,
    required this.daysUntil,
    required this.length,
  });

  bool get isRamadan => hijri.month == kRamadanMonth;

  /// Day 1..30 of Ramadan; 0 outside it.
  int get day => isRamadan ? hijri.day : 0;

  /// The last 3 days of Sha'ban (Ramadan begins in 1–3 days).
  bool get isLastDaysOfShaban => !isRamadan && daysUntil >= 1 && daysUntil <= 3;

  /// Ramadan, or just before it: when the dashboard shows the Sehri/Iftar
  /// card.
  bool get showDashboardCard => isRamadan || isLastDaysOfShaban;

  /// The latest Ramadan whose record can be edited: this one in Ramadan,
  /// else the last one that has ended.
  int get lastRecordYear => isRamadan ? year : year - 1;

  /// The Ramadan in effect or still to come, computed for [today] with the
  /// Hijri [adjust]. Null outside the supported Hijri range.
  static RamadanInfo? of(DateTime today, {int adjust = 0}) {
    final day = DateTime(today.year, today.month, today.day);
    final h = HijriMonths.fromGregorian(day, adjust: adjust);
    if (h == null) return null;
    final year = h.month <= kRamadanMonth ? h.year : h.year + 1;
    if (!HijriMonths.inRange(year, kRamadanMonth)) return null;
    try {
      final start = HijriMonths.toGregorian(
        HijriDate(year, kRamadanMonth, 1),
        adjust: adjust,
      );
      return RamadanInfo(
        hijri: h,
        year: year,
        start: start,
        daysUntil: daysBetween(day, start),
        length: HijriMonths.daysIn(year, kRamadanMonth),
      );
    } catch (_) {
      return null;
    }
  }
}

/// Today's Sehri and Iftar and the next of them after "now".
class FastTimes {
  /// Today's times (the day of "now" at the city).
  final DayTimes today;

  /// True when the next event is the end of Sehri; false for Iftar.
  final bool nextIsSehri;

  /// When the next event happens (tomorrow's Sehri after today's Iftar).
  final tz.TZDateTime nextTime;

  const FastTimes(this.today, this.nextIsSehri, this.nextTime);

  /// 'Sehri ends' or 'Iftar'.
  String get nextLabel => nextIsSehri ? 'Sehri ends' : 'Iftar';

  /// "Iftar in 02:13:05" / "Sehri ends in 05:00:00".
  String countdown(tz.TZDateTime now) =>
      '$nextLabel in ${formatCountdown(nextTime.difference(now))}';

  static DayTimes? _cache;

  /// Times for [now] at [city]. Today's times are kept between calls, so a
  /// once-a-second ticker does not recompute them.
  static FastTimes compute(
    City city,
    PrayerSettings settings,
    tz.TZDateTime now,
  ) {
    final day = DateTime(now.year, now.month, now.day);
    var t = _cache;
    if (t == null ||
        !identical(t.city, city) ||
        t.date != day ||
        t.settings != settings) {
      t = _cache = PrayerCalc.forDay(city, day, settings);
    }
    if (t.sehriEnds.isAfter(now)) return FastTimes(t, true, t.sehriEnds);
    if (t.iftar.isAfter(now)) return FastTimes(t, false, t.iftar);
    final tomorrow = PrayerCalc.forDay(
      city,
      DateTime(day.year, day.month, day.day + 1),
      settings,
    );
    return FastTimes(t, true, tomorrow.sehriEnds);
  }
}

const _monthsShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "8 Feb 2027".
String shortDate(DateTime d) =>
    '${d.day} ${_monthsShort[d.month - 1]} ${d.year}';
