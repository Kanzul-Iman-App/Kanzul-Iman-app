/// Hijri month helpers for the Islamic Calendar (pure Dart).
///
/// Dates follow the Umm al-Qura calendar of the `hijri` package, shifted by
/// the user's Hijri adjustment (−2..+2 days, from the Prayer Times settings).
/// The adjustment works like `PrayerCalc.hijriOf`: the Hijri date of a
/// Gregorian day D is the Umm al-Qura date of D + adjust.
library;

import 'package:hijri/hijri_calendar.dart';

import 'islamic_events.dart';

const kHijriMonthNames = [
  'Muharram', 'Safar', 'Rabi-ul-Awwal', 'Rabi-ul-Akhir', //
  'Jumada-al-Ula', 'Jumada-al-Akhirah', 'Rajab', 'Sha\'ban', //
  'Ramadan', 'Shawwal', 'Dhul-Qa\'dah', 'Dhul-Hijjah',
];

const kHijriMonthNamesArabic = [
  'مُحَرَّم', 'صَفَر', 'رَبِيع الأَوَّل', 'رَبِيع الآخِر', //
  'جُمَادَى الأُولَى', 'جُمَادَى الآخِرَة', 'رَجَب', 'شَعْبَان', //
  'رَمَضَان', 'شَوَّال', 'ذُو القَعْدَة', 'ذُو الحِجَّة',
];

/// A Hijri calendar date.
class HijriDate implements Comparable<HijriDate> {
  final int year, month, day;
  const HijriDate(this.year, this.month, this.day);

  String get monthName => kHijriMonthNames[month - 1];
  String get monthNameArabic => kHijriMonthNamesArabic[month - 1];

  /// "12 Rabi-ul-Awwal 1448 AH".
  String get label => '$day $monthName $year AH';

  @override
  int compareTo(HijriDate o) => year != o.year
      ? year - o.year
      : month != o.month
          ? month - o.month
          : day - o.day;

  @override
  bool operator ==(Object other) =>
      other is HijriDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() => '$day/$month/$year AH';
}

/// One day of a Hijri month with its Gregorian date and events.
class HijriDay {
  final HijriDate hijri;

  /// Midnight, local, of the Gregorian day this Hijri day falls on (its
  /// evening before belongs to it too, as Islamic days begin at Maghrib).
  final DateTime gregorian;
  final List<IslamicEvent> events;
  const HijriDay(this.hijri, this.gregorian, this.events);

  bool get hasMajor => events.any((e) => e.isMajor);
  bool get hasNormal => events.any((e) => e.importance == EventImportance.normal);
  bool get hasOnlyMinor => events.isNotEmpty && events.every((e) => e.isMinor);
}

/// An event on its next date, with the days left from today.
class UpcomingEvent {
  final IslamicEvent event;
  final HijriDate hijri;
  final DateTime gregorian;
  final int daysLeft;
  const UpcomingEvent(this.event, this.hijri, this.gregorian, this.daysLeft);

  /// "Today", "Tonight" (a night event starting this evening), "Tomorrow" or
  /// "in N days".
  String get countdown {
    if (daysLeft == 0) return 'Today';
    if (daysLeft == 1) return event.nightBefore ? 'Tonight' : 'Tomorrow';
    return 'in $daysLeft days';
  }
}

DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

/// Days between two dates (ignoring the time of day and DST).
int daysBetween(DateTime from, DateTime to) =>
    DateTime.utc(to.year, to.month, to.day)
        .difference(DateTime.utc(from.year, from.month, from.day))
        .inDays;

class HijriMonths {
  HijriMonths._();

  /// The range of the hijri package's Umm al-Qura table.
  static const minYear = 1356;
  static const maxYear = 1500;

  static bool inRange(int year, int month) =>
      month >= 1 && month <= 12 && year >= minYear && year <= maxYear;

  /// 29 or 30 days.
  static int daysIn(int year, int month) {
    if (!inRange(year, month)) {
      throw RangeError('Hijri $month/$year is outside $minYear–$maxYear AH');
    }
    return HijriCalendar().getDaysInMonth(year, month);
  }

  /// The year and month [n] months after (or before) [year]/[month].
  static (int, int) shift(int year, int month, int n) {
    final i = year * 12 + (month - 1) + n;
    return (i ~/ 12, i % 12 + 1);
  }

  /// Whether the month [n] months away is still in the supported range.
  static bool canShift(int year, int month, int n) {
    final (y, m) = shift(year, month, n);
    return inRange(y, m);
  }

  /// The Hijri date of a Gregorian day; null outside the supported range.
  static HijriDate? fromGregorian(DateTime date, {int adjust = 0}) {
    try {
      final h = HijriCalendar.fromDate(_addDays(date, adjust));
      return HijriDate(h.hYear, h.hMonth, h.hDay);
    } catch (_) {
      return null;
    }
  }

  /// The Gregorian day of a Hijri date.
  static DateTime toGregorian(HijriDate h, {int adjust = 0}) {
    if (h.day < 1 || h.day > daysIn(h.year, h.month)) {
      throw RangeError('No day ${h.day} in Hijri ${h.month}/${h.year}');
    }
    final g = HijriCalendar().hijriToGregorian(h.year, h.month, h.day);
    return _addDays(g, -adjust);
  }

  /// Every day of a Hijri month with its Gregorian date and events.
  static List<HijriDay> monthDays(int year, int month, {int adjust = 0}) {
    final n = daysIn(year, month);
    final first = toGregorian(HijriDate(year, month, 1), adjust: adjust);
    return [
      for (var d = 1; d <= n; d++)
        HijriDay(HijriDate(year, month, d), _addDays(first, d - 1),
            eventsOn(month, d)),
    ];
  }

  /// The next [count] events from [today] (included), in date order.
  static List<UpcomingEvent> upcoming(DateTime today,
      {int count = 10, int adjust = 0, bool includeMinor = false}) {
    final start = _dateOnly(today);
    final out = <UpcomingEvent>[];
    var h = fromGregorian(start, adjust: adjust);
    if (h == null) return out;
    var g = start;
    // A year and a bit covers every yearly event.
    for (var i = 0; i < 400 && out.length < count; i++) {
      for (final e in eventsOn(h!.month, h.day, includeMinor: includeMinor)) {
        if (out.length == count) break;
        out.add(UpcomingEvent(e, h, g, daysBetween(start, g)));
      }
      // Next day.
      final len = daysIn(h.year, h.month);
      if (h.day < len) {
        h = HijriDate(h.year, h.month, h.day + 1);
      } else {
        final (y, m) = shift(h.year, h.month, 1);
        if (!inRange(y, m)) break;
        h = HijriDate(y, m, 1);
      }
      g = _addDays(g, 1);
    }
    return out;
  }
}
