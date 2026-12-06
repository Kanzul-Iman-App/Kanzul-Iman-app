import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'city_db.dart';
import 'prayer_calc.dart';

// The settings types live in prayer_calc.dart (pure Dart); re-exported so
// importing the store is enough.
export 'prayer_calc.dart'
    show PrayerSettings, CalcMethodChoice, HighLatRule, PrayerSlot;

/// The chosen city and the calculation settings. Kept on the device under
/// keys starting with `prayer.`.
class PrayerStore extends ChangeNotifier {
  PrayerStore._();
  static final PrayerStore instance = PrayerStore._();

  static const kCityKey = 'prayer.city';
  static const kSettingsKey = 'prayer.settings';

  SharedPreferences? _p;
  City? _city;
  PrayerSettings _settings = const PrayerSettings();

  /// The chosen city; null until the user picks one.
  City? get city => _city;
  PrayerSettings get settings => _settings;

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    _city = null;
    _settings = const PrayerSettings();
    final c = p.getString(kCityKey);
    if (c != null) {
      try {
        _city = City.fromJson(jsonDecode(c) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('PrayerStore: bad saved city: $e');
      }
    }
    final s = p.getString(kSettingsKey);
    if (s != null) {
      try {
        _settings =
            PrayerSettings.fromJson(jsonDecode(s) as Map<String, dynamic>);
      } catch (e) {
        debugPrint('PrayerStore: bad saved settings: $e');
      }
    }
    notifyListeners();
  }

  Future<void> setCity(City c) async {
    _city = c;
    notifyListeners();
    final p = _p ??= await SharedPreferences.getInstance();
    await p.setString(kCityKey, jsonEncode(c.toJson()));
  }

  Future<void> updateSettings(PrayerSettings s) async {
    if (s == _settings) return;
    _settings = s;
    notifyListeners();
    final p = _p ??= await SharedPreferences.getInstance();
    await p.setString(kSettingsKey, jsonEncode(s.toJson()));
  }
}
