import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// What happened to one day's fast.
enum FastStatus {
  none('Not marked', ''),
  fasted('Fasted', 'Kept'),
  missed('Missed', 'Missed'),
  travel('Excused: travel', 'Travel'),
  illness('Excused: illness', 'Illness'),
  haiz('Excused: haiz', 'Haiz'),
  madeUp('Qaza made up', 'Made up');

  final String label;

  /// Short label for the day grid.
  final String short;
  const FastStatus(this.label, this.short);

  bool get isExcused => this == travel || this == illness || this == haiz;

  /// A fast still owed (qaza roza): missed or excused, not yet made up.
  bool get isOwed => this == missed || isExcused;
}

/// Rakats a Taraweeh night can be logged with. Hanafi sunnah is 20.
const kTaraweehRakats = [0, 8, 12, 20];

/// Rakats logged when a night is simply ticked.
const kDefaultTaraweeh = 20;

/// Totals of one Ramadan.
class RamadanStats {
  /// Fasts kept on their day.
  final int kept;

  /// Missed or excused fasts not yet made up (qaza roza owed).
  final int owed;

  /// Of [owed], the missed ones (no excuse).
  final int missed;

  /// Of [owed], the excused ones (travel, illness, haiz).
  final int excused;

  /// Qaza fasts made up later.
  final int madeUp;

  /// Nights with Taraweeh prayed.
  final int taraweehNights;

  /// All Taraweeh rakats prayed.
  final int taraweehRakats;

  const RamadanStats({
    this.kept = 0,
    this.owed = 0,
    this.missed = 0,
    this.excused = 0,
    this.madeUp = 0,
    this.taraweehNights = 0,
    this.taraweehRakats = 0,
  });
}

/// One Hijri year's Ramadan record.
class _YearRecord {
  final Map<int, FastStatus> fasts = {};
  final Map<int, int> taraweeh = {};

  bool get isEmpty => fasts.isEmpty && taraweeh.isEmpty;

  Map<String, dynamic> toJson() => {
    'fasts': {for (final e in fasts.entries) '${e.key}': e.value.name},
    'taraweeh': {for (final e in taraweeh.entries) '${e.key}': e.value},
  };

  static _YearRecord fromJson(Map<String, dynamic> j) {
    final r = _YearRecord();
    final f = j['fasts'];
    if (f is Map) {
      for (final e in f.entries) {
        final day = int.tryParse('${e.key}');
        if (day == null || !RamadanStore.validDay(day)) continue;
        for (final s in FastStatus.values) {
          if (s.name == e.value && s != FastStatus.none) r.fasts[day] = s;
        }
      }
    }
    final t = j['taraweeh'];
    if (t is Map) {
      for (final e in t.entries) {
        final night = int.tryParse('${e.key}');
        final v = e.value;
        if (night == null || !RamadanStore.validDay(night)) continue;
        if (v is int && v > 0 && kTaraweehRakats.contains(v)) {
          r.taraweeh[night] = v;
        }
      }
    }
    return r;
  }
}

/// The fasts and Taraweeh of each Ramadan, by Hijri year. Saved on the
/// device under keys starting with `ramadan.` after every change.
class RamadanStore extends ChangeNotifier {
  RamadanStore._();
  static final RamadanStore instance = RamadanStore._();

  static const kYearsKey = 'ramadan.years';

  SharedPreferences? _p;
  final Map<int, _YearRecord> _years = {};

  static bool validDay(int d) => d >= 1 && d <= 30;

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    _years.clear();
    final raw = p.getString(kYearsKey);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        for (final e in j.entries) {
          final y = int.tryParse(e.key);
          if (y == null || e.value is! Map) continue;
          final r = _YearRecord.fromJson(
            Map<String, dynamic>.from(e.value as Map),
          );
          if (!r.isEmpty) _years[y] = r;
        }
      } catch (e) {
        debugPrint('RamadanStore: bad saved data: $e');
        _years.clear();
      }
    }
    notifyListeners();
  }

  void _save() {
    _years.removeWhere((_, r) => r.isEmpty);
    final p = _p;
    if (p != null) {
      p.setString(
        kYearsKey,
        jsonEncode({
          for (final e in _years.entries) '${e.key}': e.value.toJson(),
        }),
      );
    }
    notifyListeners();
  }

  /// Hijri years with something saved, newest first.
  List<int> get years => _years.keys.toList()..sort((a, b) => b - a);

  FastStatus fast(int year, int day) =>
      _years[year]?.fasts[day] ?? FastStatus.none;

  void setFast(int year, int day, FastStatus s) {
    if (!validDay(day)) return;
    final r = _years.putIfAbsent(year, _YearRecord.new);
    if (s == FastStatus.none) {
      r.fasts.remove(day);
    } else {
      r.fasts[day] = s;
    }
    _save();
  }

  /// Rakats of Taraweeh logged for a night (0 = not prayed). Night N is the
  /// night before fast N.
  int taraweeh(int year, int night) => _years[year]?.taraweeh[night] ?? 0;

  void setTaraweeh(int year, int night, int rakats) {
    if (!validDay(night) || !kTaraweehRakats.contains(rakats)) return;
    final r = _years.putIfAbsent(year, _YearRecord.new);
    if (rakats == 0) {
      r.taraweeh.remove(night);
    } else {
      r.taraweeh[night] = rakats;
    }
    _save();
  }

  /// Ticks a night as prayed (20 rakats) or clears it.
  void toggleTaraweeh(int year, int night) => setTaraweeh(
    year,
    night,
    taraweeh(year, night) == 0 ? kDefaultTaraweeh : 0,
  );

  RamadanStats stats(int year) {
    final r = _years[year];
    if (r == null) return const RamadanStats();
    var kept = 0, missed = 0, excused = 0, madeUp = 0;
    for (final s in r.fasts.values) {
      if (s == FastStatus.fasted) kept++;
      if (s == FastStatus.missed) missed++;
      if (s.isExcused) excused++;
      if (s == FastStatus.madeUp) madeUp++;
    }
    return RamadanStats(
      kept: kept,
      owed: missed + excused,
      missed: missed,
      excused: excused,
      madeUp: madeUp,
      taraweehNights: r.taraweeh.length,
      taraweehRakats: r.taraweeh.values.fold(0, (a, b) => a + b),
    );
  }

  /// Removes everything (for tests).
  void clear() {
    _years.clear();
    _save();
  }
}
