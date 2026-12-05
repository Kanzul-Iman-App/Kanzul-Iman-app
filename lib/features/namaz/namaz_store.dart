import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum Prayer {
  fajr('Fajr', 'فجر'),
  zuhr('Zuhr', 'ظہر'),
  asr('Asr', 'عصر'),
  maghrib('Maghrib', 'مغرب'),
  isha('Isha', 'عشاء');

  final String nameEn;
  final String nameAr;
  const Prayer(this.nameEn, this.nameAr);
}

enum PrayerStatus {
  none('Not marked'),
  onTime('Prayed on time'),
  qaza('Prayed as qaza'),
  missed('Missed');

  final String label;
  const PrayerStatus(this.label);

  bool get prayed => this == onTime || this == qaza;
}

/// Date-only key, e.g. 2026-12-05.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

class MonthStats {
  final int onTime, qaza, missed, days;
  const MonthStats(this.onTime, this.qaza, this.missed, this.days);

  /// Share of the month's prayers (so far) prayed on time, 0..1.
  double get onTimeRate => days == 0 ? 0 : onTime / (days * Prayer.values.length);
}

/// The prayer log: for every day, one status per prayer. Kept on the device.
class NamazStore extends ChangeNotifier {
  NamazStore._();
  static final NamazStore instance = NamazStore._();

  static const _key = 'namaz.days';
  SharedPreferences? _p;
  Map<String, List<int>> _days = {};

  /// Today; replaceable in tests.
  DateTime Function() now = DateTime.now;
  DateTime get today => dateOnly(now());

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    final raw = p.getString(_key);
    if (raw == null) return;
    try {
      _days = {
        for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
          e.key: (e.value as List).cast<int>(),
      };
    } catch (_) {
      _days = {};
    }
  }

  PrayerStatus status(DateTime day, Prayer p) {
    final v = _days[dayKey(day)];
    if (v == null || p.index >= v.length) return PrayerStatus.none;
    return PrayerStatus.values[v[p.index].clamp(0, PrayerStatus.values.length - 1)];
  }

  void set(DateTime day, Prayer p, PrayerStatus s) {
    final k = dayKey(day);
    final v = [...(_days[k] ?? List.filled(Prayer.values.length, 0))];
    v[p.index] = s.index;
    if (v.every((x) => x == 0)) {
      _days.remove(k);
    } else {
      _days[k] = v;
    }
    _p?.setString(_key, jsonEncode(_days));
    notifyListeners();
  }

  void clear() {
    _days = {};
    _p?.remove(_key);
    notifyListeners();
  }

  int prayedCount(DateTime day) =>
      Prayer.values.where((p) => status(day, p).prayed).length;

  bool complete(DateTime day) => prayedCount(day) == Prayer.values.length;

  /// Days in a row with all five prayers prayed, ending today (or yesterday,
  /// while today is still in progress).
  int get streak {
    var d = today;
    if (!complete(d)) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (complete(d)) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  /// Prayers marked missed that still need to be made up.
  int get qazaPending =>
      _days.values.expand((v) => v).where((x) => x == PrayerStatus.missed.index).length;

  MonthStats month(int year, int month) {
    var onTime = 0, qaza = 0, missed = 0, days = 0;
    final last = DateTime(year, month + 1, 0).day;
    for (var day = 1; day <= last; day++) {
      final d = DateTime(year, month, day);
      if (d.isAfter(today)) break;
      days++;
      for (final p in Prayer.values) {
        switch (status(d, p)) {
          case PrayerStatus.onTime:
            onTime++;
          case PrayerStatus.qaza:
            qaza++;
          case PrayerStatus.missed:
            missed++;
          case PrayerStatus.none:
        }
      }
    }
    return MonthStats(onTime, qaza, missed, days);
  }
}
