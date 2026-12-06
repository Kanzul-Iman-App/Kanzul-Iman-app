import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:timezone/timezone.dart' as tz;

import 'city_db.dart';
import 'prayer_calc.dart';
import 'prayer_store.dart';

/// Feeds the Android home-screen widget (`PrayerWidgetProvider` in
/// `android/app/src/main/kotlin/com/kanzuliman/holy_quran/`).
///
/// The widget gets the times for the next [kDays] (30) days, so it can pick
/// the next prayer by itself (from the current time) for weeks without the
/// app running.
///
/// Saved keys (all strings, in home_widget's shared preferences):
/// - `pw_city`: the city label ('' when no city is chosen);
/// - `pw_hijri`: today's Hijri date;
/// - `pw_data`: JSON from [PrayerWidgetService.buildPayload].
class PrayerWidgetService {
  PrayerWidgetService._();
  static final PrayerWidgetService instance = PrayerWidgetService._();

  /// The Kotlin AppWidgetProvider class.
  static const kAndroidProvider =
      'com.kanzuliman.holy_quran.PrayerWidgetProvider';

  static const kCityKey = 'pw_city';
  static const kHijriKey = 'pw_hijri';
  static const kDataKey = 'pw_data';

  /// Days of times handed to the widget.
  static const kDays = 30;

  bool _started = false;
  Timer? _debounce;

  /// Starts following [PrayerStore] (city and settings changes) and pushes
  /// the current times to the widget once.
  Future<void> init() async {
    if (_started) return;
    _started = true;
    PrayerStore.instance.addListener(_onStoreChanged);
    await update();
  }

  void _onStoreChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () => update());
  }

  /// Recomputes the times and refreshes the widget. Never throws.
  Future<void> update() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final store = PrayerStore.instance;
      final city = store.city;
      if (city == null) {
        await HomeWidget.saveWidgetData<String>(kCityKey, '');
        await HomeWidget.saveWidgetData<String>(kHijriKey, '');
        await HomeWidget.saveWidgetData<String>(kDataKey, '');
      } else {
        final payload =
            buildPayload(city, store.settings, PrayerCalc.nowIn(city));
        final days = payload['days'] as List;
        await HomeWidget.saveWidgetData<String>(kCityKey, city.label);
        await HomeWidget.saveWidgetData<String>(kHijriKey,
            days.isEmpty ? '' : (days.first as Map)['hijri'] as String);
        await HomeWidget.saveWidgetData<String>(kDataKey, jsonEncode(payload));
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: kAndroidProvider);
    } catch (e) {
      debugPrint('PrayerWidgetService: update failed: $e');
    }
  }

  /// The widget's data for [days] days starting on [now]'s date:
  ///
  /// ```json
  /// {"city": "Karachi, Sindh, Pakistan", "name": "Karachi", "tz": "Asia/Karachi", "generated": 1765000000000,
  ///  "days": [{"date": "2026-12-06", "weekday": "Sun", "hijri": "...", "off": 300,
  ///            "times": [{"k": "fajr", "l": "Fajr", "t": 1765...}, ...]}]}
  /// ```
  ///
  /// Only the five prayers are listed (no sunrise). `t` is epoch
  /// milliseconds; the widget formats it itself in the city's zone and the
  /// phone's 12/24-hour style. `off` is the city's UTC offset in minutes on
  /// that day (at Zuhr): the widget uses it when the phone does not know the
  /// zone id `tz` (older phones and newer ids such as Europe/Kyiv).
  /// A day whose times cannot be calculated is left out.
  static Map<String, dynamic> buildPayload(
      City city, PrayerSettings s, tz.TZDateTime now,
      {int days = kDays}) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    String two(int n) => n.toString().padLeft(2, '0');
    final out = <Map<String, dynamic>>[];
    for (var i = 0; i < days; i++) {
      final date = DateTime(now.year, now.month, now.day + i);
      final DayTimes t;
      try {
        t = PrayerCalc.forDay(city, date, s);
      } catch (_) {
        continue; // e.g. no Fajr/Isha this far north
      }
      out.add({
        'date': '${date.year}-${two(date.month)}-${two(date.day)}',
        'weekday': weekdays[date.weekday - 1],
        'hijri': PrayerCalc.hijriString(date, adjust: s.hijriAdjust),
        'off': t.dhuhr.timeZoneOffset.inMinutes,
        'times': [
          for (final slot in PrayerSlot.values)
            if (slot.isPrayer)
              {
                'k': slot.name,
                'l': slot.label,
                't': t.timeOf(slot).millisecondsSinceEpoch,
              },
        ],
      });
    }
    return {
      'city': city.label,
      'name': city.name,
      'tz': city.timeZone,
      'generated': now.millisecondsSinceEpoch,
      'days': out,
    };
  }
}
