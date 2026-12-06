// Prayer time calculation: pure Dart (no Flutter), so it can be used by the
// screens, notifications, the home widget and PDF export alike.
import 'package:adhan/adhan.dart' as adhan;
import 'package:hijri/hijri_calendar.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'city_db.dart';

/// The six daily times, in order.
enum PrayerSlot {
  fajr('Fajr', 'فجر'),
  sunrise('Sunrise', 'طلوع'),
  dhuhr('Zuhr', 'ظہر'),
  asr('Asr', 'عصر'),
  maghrib('Maghrib', 'مغرب'),
  isha('Isha', 'عشاء');

  final String label;
  final String labelUr;
  const PrayerSlot(this.label, this.labelUr);

  /// False for sunrise, which is not a prayer.
  bool get isPrayer => this != sunrise;
}

/// The calculation methods offered in the settings (all of adhan's).
enum CalcMethodChoice {
  karachi(
    'University of Islamic Sciences, Karachi',
    adhan.CalculationMethod.karachi,
  ),
  muslimWorldLeague(
    'Muslim World League',
    adhan.CalculationMethod.muslim_world_league,
  ),
  egyptian(
    'Egyptian General Authority of Survey',
    adhan.CalculationMethod.egyptian,
  ),
  ummAlQura('Umm al-Qura, Makkah', adhan.CalculationMethod.umm_al_qura),
  northAmerica('ISNA (North America)', adhan.CalculationMethod.north_america),
  dubai('Dubai (Gulf region)', adhan.CalculationMethod.dubai),
  qatar('Qatar', adhan.CalculationMethod.qatar),
  kuwait('Kuwait', adhan.CalculationMethod.kuwait),
  singapore('Singapore', adhan.CalculationMethod.singapore),
  turkey('Diyanet (Turkey)', adhan.CalculationMethod.turkey),
  tehran('Institute of Geophysics, Tehran', adhan.CalculationMethod.tehran),
  moonsightingCommittee(
    'Moonsighting Committee',
    adhan.CalculationMethod.moon_sighting_committee,
  );

  final String label;
  final adhan.CalculationMethod adhanMethod;
  const CalcMethodChoice(this.label, this.adhanMethod);
}

/// How Fajr and Isha are bounded where twilight lasts all night.
enum HighLatRule {
  middleOfTheNight(
    'Middle of the night',
    adhan.HighLatitudeRule.middle_of_the_night,
  ),
  seventhOfTheNight(
    'One-seventh of the night',
    adhan.HighLatitudeRule.seventh_of_the_night,
  ),
  twilightAngle('Twilight angle', adhan.HighLatitudeRule.twilight_angle);

  final String label;
  final adhan.HighLatitudeRule adhanRule;
  const HighLatRule(this.label, this.adhanRule);
}

T _byName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

/// The user's calculation settings. Immutable; saved by PrayerStore.
class PrayerSettings {
  final CalcMethodChoice method;

  /// Hanafi Asr (shadow twice the length) instead of Shafi'i.
  final bool hanafiAsr;
  final HighLatRule highLatitudeRule;

  /// Minutes added to each time (−30..+30). Missing slots count as 0.
  final Map<PrayerSlot, int> offsetMinutes;

  /// Days added to the Hijri date (−2..+2); local moon sighting often differs
  /// from the Umm al-Qura calendar by a day.
  final int hijriAdjust;

  const PrayerSettings({
    this.method = CalcMethodChoice.karachi,
    this.hanafiAsr = true,
    this.highLatitudeRule = HighLatRule.middleOfTheNight,
    this.offsetMinutes = const {},
    this.hijriAdjust = 0,
  });

  int offsetOf(PrayerSlot s) => offsetMinutes[s] ?? 0;

  PrayerSettings copyWith({
    CalcMethodChoice? method,
    bool? hanafiAsr,
    HighLatRule? highLatitudeRule,
    Map<PrayerSlot, int>? offsetMinutes,
    int? hijriAdjust,
  }) => PrayerSettings(
    method: method ?? this.method,
    hanafiAsr: hanafiAsr ?? this.hanafiAsr,
    highLatitudeRule: highLatitudeRule ?? this.highLatitudeRule,
    offsetMinutes: offsetMinutes ?? this.offsetMinutes,
    hijriAdjust: hijriAdjust ?? this.hijriAdjust,
  );

  /// A copy with one slot's offset changed.
  PrayerSettings withOffset(PrayerSlot slot, int minutes) =>
      copyWith(offsetMinutes: {...offsetMinutes, slot: minutes});

  Map<String, dynamic> toJson() => {
    'method': method.name,
    'hanafiAsr': hanafiAsr,
    'highLatitudeRule': highLatitudeRule.name,
    'offsets': {
      for (final e in offsetMinutes.entries)
        if (e.value != 0) e.key.name: e.value,
    },
    'hijriAdjust': hijriAdjust,
  };

  factory PrayerSettings.fromJson(Map<String, dynamic> j) {
    final offsets = j['offsets'];
    return PrayerSettings(
      method: _byName(
        CalcMethodChoice.values,
        j['method'],
        CalcMethodChoice.karachi,
      ),
      hanafiAsr: j['hanafiAsr'] is bool ? j['hanafiAsr'] as bool : true,
      highLatitudeRule: _byName(
        HighLatRule.values,
        j['highLatitudeRule'],
        HighLatRule.middleOfTheNight,
      ),
      offsetMinutes: {
        if (offsets is Map)
          for (final e in offsets.entries)
            if (e.value is num)
              _byName(PrayerSlot.values, e.key, PrayerSlot.fajr):
                  (e.value as num).toInt().clamp(-30, 30),
      },
      hijriAdjust: j['hijriAdjust'] is num
          ? (j['hijriAdjust'] as num).toInt().clamp(-2, 2)
          : 0,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PrayerSettings &&
      other.method == method &&
      other.hanafiAsr == hanafiAsr &&
      other.highLatitudeRule == highLatitudeRule &&
      other.hijriAdjust == hijriAdjust &&
      PrayerSlot.values.every((s) => other.offsetOf(s) == offsetOf(s));

  @override
  int get hashCode => Object.hash(
    method,
    hanafiAsr,
    highLatitudeRule,
    hijriAdjust,
    Object.hashAll(PrayerSlot.values.map(offsetOf)),
  );
}

/// A period of the day, e.g. a makruh (disliked) time for prayer.
class TimeWindow {
  final String label;
  final tz.TZDateTime start;
  final tz.TZDateTime end;
  const TimeWindow(this.label, this.start, this.end);
}

/// One day's times at one city, in the city's own time zone.
class DayTimes {
  final City city;
  final PrayerSettings settings;

  /// The calendar day (date only, no time zone).
  final DateTime date;
  final tz.TZDateTime fajr, sunrise, dhuhr, asr, maghrib, isha;

  /// True when the sun does not rise or set at the city on this day (polar
  /// day or night), so the times were computed for [approximateLatitude]
  /// (same longitude) instead and are only an estimate.
  final bool approximate;

  /// The latitude actually used when [approximate]; null otherwise.
  final double? approximateLatitude;

  DayTimes({
    required this.city,
    required this.settings,
    required this.date,
    required this.fajr,
    required this.sunrise,
    required this.dhuhr,
    required this.asr,
    required this.maghrib,
    required this.isha,
    this.approximate = false,
    this.approximateLatitude,
  });

  // The neighbouring days, computed on first use and then kept, so a screen
  // that keeps this object does not recompute them every second.
  late final DayTimes _yesterday = PrayerCalc.forDay(
    city,
    DateTime(date.year, date.month, date.day - 1),
    settings,
  );
  late final DayTimes _tomorrow = PrayerCalc.forDay(
    city,
    DateTime(date.year, date.month, date.day + 1),
    settings,
  );

  tz.TZDateTime timeOf(PrayerSlot slot) => switch (slot) {
    PrayerSlot.fajr => fajr,
    PrayerSlot.sunrise => sunrise,
    PrayerSlot.dhuhr => dhuhr,
    PrayerSlot.asr => asr,
    PrayerSlot.maghrib => maghrib,
    PrayerSlot.isha => isha,
  };

  // Extras found in Indo-Pak timetables.

  /// End of sehri (the fast begins) = Fajr.
  tz.TZDateTime get sehriEnds => fajr;

  /// Iftar = Maghrib.
  tz.TZDateTime get iftar => maghrib;

  /// Ishraq: 20 minutes after sunrise.
  tz.TZDateTime get ishraq => sunrise.add(const Duration(minutes: 20));

  /// Chasht (Duha) begins: a quarter of the day (sunrise to sunset) after
  /// sunrise.
  tz.TZDateTime get chasht => sunrise.add(
    Duration(seconds: maghrib.difference(sunrise).inSeconds ~/ 4),
  );

  /// Zawal (the sun at its height, makruh): about 5 minutes before Zuhr.
  tz.TZDateTime get zawalStart => dhuhr.subtract(const Duration(minutes: 5));
  tz.TZDateTime get zawalEnd => dhuhr;

  /// The three makruh windows: sunrise, zawal and sunset.
  List<TimeWindow> get makruhWindows => [
    TimeWindow('Sunrise', sunrise, ishraq),
    TimeWindow('Zawal', zawalStart, zawalEnd),
    TimeWindow(
      'Before sunset',
      maghrib.subtract(const Duration(minutes: 20)),
      maghrib,
    ),
  ];

  /// The slot whose time has begun and not yet been followed by the next
  /// one. Includes sunrise (Fajr's time is over).
  ///
  /// Before this day's Fajr the previous day's times decide: Isha lasts
  /// until Fajr, so this is [PrayerSlot.isha] once yesterday's Isha has
  /// begun. In high-latitude summers yesterday's Isha can fall after
  /// midnight; until it begins this is [PrayerSlot.maghrib], and null if
  /// [now] is before yesterday's Maghrib.
  PrayerSlot? current(tz.TZDateTime now) {
    if (fajr.isAfter(now)) {
      final y = _yesterday;
      if (!y.isha.isAfter(now)) return PrayerSlot.isha;
      if (!y.maghrib.isAfter(now)) return PrayerSlot.maghrib;
      return null;
    }
    PrayerSlot? cur;
    for (final s in PrayerSlot.values) {
      if (!timeOf(s).isAfter(now)) cur = s;
    }
    return cur;
  }

  /// The next time after [now]; after Isha, tomorrow's Fajr. Before Fajr,
  /// yesterday's Isha if it is still to come (it can fall after midnight in
  /// high-latitude summers).
  ({PrayerSlot slot, tz.TZDateTime time}) next(
    tz.TZDateTime now, {
    bool includeSunrise = true,
  }) {
    if (fajr.isAfter(now) && _yesterday.isha.isAfter(now)) {
      return (slot: PrayerSlot.isha, time: _yesterday.isha);
    }
    for (final s in PrayerSlot.values) {
      if (!includeSunrise && s == PrayerSlot.sunrise) continue;
      final t = timeOf(s);
      if (t.isAfter(now)) return (slot: s, time: t);
    }
    return (slot: PrayerSlot.fajr, time: _tomorrow.fajr);
  }
}

class PrayerCalc {
  PrayerCalc._();

  static bool _tzReady = false;

  /// Loads the time zone database once. Called by every method below.
  static void ensureTimeZones() {
    if (_tzReady) return;
    tzdata.initializeTimeZones();
    _tzReady = true;
  }

  /// The city's time zone; UTC if the id is unknown.
  static tz.Location locationOf(City city) {
    ensureTimeZones();
    try {
      return tz.getLocation(city.timeZone);
    } catch (_) {
      return tz.UTC;
    }
  }

  /// The current time at the city.
  static tz.TZDateTime nowIn(City city) => tz.TZDateTime.now(locationOf(city));

  /// Today's date (date only) at the city.
  static DateTime todayIn(City city) {
    final n = nowIn(city);
    return DateTime(n.year, n.month, n.day);
  }

  static adhan.CalculationParameters parametersFor(PrayerSettings s) {
    final p = s.method.adhanMethod.getParameters();
    p.madhab = s.hanafiAsr ? adhan.Madhab.hanafi : adhan.Madhab.shafi;
    p.highLatitudeRule = s.highLatitudeRule.adhanRule;
    // Methods with a fixed Isha interval (Umm al-Qura, Qatar) have no Isha
    // angle, and adhan's twilight-angle rule then throws. The angle only
    // sets that rule's Isha portion, which an interval method never uses.
    if (p.ishaInterval > 0) p.ishaAngle ??= p.fajrAngle;
    return p;
  }

  /// The latitude used instead of the city's when the sun does not rise or
  /// set there (see [DayTimes.approximate]).
  static const approximationLatitude = 65.0;

  static bool _ordered(adhan.PrayerTimes pt) {
    final t = [pt.fajr, pt.sunrise, pt.dhuhr, pt.asr, pt.maghrib, pt.isha];
    for (var i = 1; i < t.length; i++) {
      if (!t[i].isAfter(t[i - 1])) return false;
    }
    return true;
  }

  /// adhan's times for the UTC day [d]. Where adhan cannot compute them
  /// (the sun does not rise or set: it throws, or the times come out of
  /// order) the latitude is clamped to ±65°, then lowered a degree at a time
  /// (down to 48°), keeping the longitude.
  static ({adhan.PrayerTimes pt, double? usedLat}) _adhanTimes(
    City city,
    DateTime d,
    adhan.CalculationParameters p,
  ) {
    final dc = adhan.DateComponents(d.year, d.month, d.day);
    Object? error;
    try {
      final pt = adhan.PrayerTimes.utc(
        adhan.Coordinates(city.lat, city.lng),
        dc,
        p,
      );
      if (_ordered(pt)) return (pt: pt, usedLat: null);
    } on ArgumentError catch (e) {
      error = e;
    }
    final sign = city.lat < 0 ? -1.0 : 1.0;
    for (var lat = approximationLatitude; lat >= 48; lat--) {
      if (lat >= city.lat.abs()) continue;
      try {
        final pt = adhan.PrayerTimes.utc(
          adhan.Coordinates(sign * lat, city.lng),
          dc,
          p,
        );
        if (_ordered(pt)) return (pt: pt, usedLat: sign * lat);
      } on ArgumentError catch (_) {
        // Try a lower latitude.
      }
    }
    throw error ??
        StateError('Prayer times cannot be calculated for ${city.label}');
  }

  /// The times of one calendar day ([date]'s year, month and day are used).
  ///
  /// Never throws for polar days/nights: the result is then marked
  /// [DayTimes.approximate].
  static DayTimes forDay(City city, DateTime date, PrayerSettings s) {
    final loc = locationOf(city);
    final day = DateTime(date.year, date.month, date.day);
    final params = parametersFor(s);
    // adhan treats the date as a UTC day. Far from Greenwich (e.g. Apia,
    // UTC+13) that day's times fall on the neighbouring local day, so check
    // Zuhr's local date and shift the UTC day the other way if needed.
    var r = _adhanTimes(city, day, params);
    final z = tz.TZDateTime.from(r.pt.dhuhr, loc);
    final zDay = DateTime(z.year, z.month, z.day);
    if (zDay.isAfter(day)) {
      r = _adhanTimes(city, DateTime(day.year, day.month, day.day - 1), params);
    } else if (zDay.isBefore(day)) {
      r = _adhanTimes(city, DateTime(day.year, day.month, day.day + 1), params);
    }
    final pt = r.pt;
    tz.TZDateTime conv(DateTime utc, PrayerSlot slot) =>
        tz.TZDateTime.from(utc, loc).add(Duration(minutes: s.offsetOf(slot)));
    return DayTimes(
      city: city,
      settings: s,
      date: day,
      approximate: r.usedLat != null,
      approximateLatitude: r.usedLat,
      fajr: conv(pt.fajr, PrayerSlot.fajr),
      sunrise: conv(pt.sunrise, PrayerSlot.sunrise),
      dhuhr: conv(pt.dhuhr, PrayerSlot.dhuhr),
      asr: conv(pt.asr, PrayerSlot.asr),
      maghrib: conv(pt.maghrib, PrayerSlot.maghrib),
      isha: conv(pt.isha, PrayerSlot.isha),
    );
  }

  /// Every day of one month.
  static List<DayTimes> forMonth(
    City city,
    int year,
    int month,
    PrayerSettings s,
  ) {
    final days = DateTime(year, month + 1, 0).day;
    return [
      for (var d = 1; d <= days; d++) forDay(city, DateTime(year, month, d), s),
    ];
  }

  /// The Hijri (Umm al-Qura) date of a Gregorian day, shifted by [adjust]
  /// days. Null outside the supported range (1937–2077).
  static HijriCalendar? hijriOf(DateTime date, {int adjust = 0}) {
    try {
      return HijriCalendar.fromDate(
        DateTime(date.year, date.month, date.day + adjust),
      );
    } catch (_) {
      return null;
    }
  }

  /// "25 Jumada al-Akhirah 1448 AH", or '' outside the supported range.
  static String hijriString(DateTime date, {int adjust = 0}) {
    final h = hijriOf(date, adjust: adjust);
    if (h == null) return '';
    return '${h.hDay} ${h.longMonthName} ${h.hYear} AH';
  }
}

/// "5:07 am" (12-hour) or "05:07" (24-hour).
String formatClock(DateTime t, {bool use24h = false}) {
  final m = t.minute.toString().padLeft(2, '0');
  if (use24h) return '${t.hour.toString().padLeft(2, '0')}:$m';
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  return '$h:$m ${t.hour < 12 ? 'am' : 'pm'}';
}

/// "01:05:09" for a countdown.
String formatCountdown(Duration d) {
  if (d.isNegative) d = Duration.zero;
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.inHours)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
}
