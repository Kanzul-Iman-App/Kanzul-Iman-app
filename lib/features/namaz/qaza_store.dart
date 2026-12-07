import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'namaz_store.dart' show dayKey, dateOnly;
import 'qaza_calculator.dart';

/// The Qaza Umri plan: how many of each prayer (and how many fasts) are owed,
/// and how many have been made up. Kept on the device under
/// `namaz.qaza_plan`, apart from the daily log in `namaz.days`.
///
/// Saved as JSON: `{"v":1, "initial":[6 ints], "done":[6 ints],
/// "fasts":n, "fastsDone":n, "history":{"yyyy-mm-dd": prayers made up}}`.
class QazaStore extends ChangeNotifier {
  QazaStore._();
  static final QazaStore instance = QazaStore._();

  static const key = 'namaz.qaza_plan';
  static final _n = QazaPrayer.values.length;

  SharedPreferences? _p;
  List<int>? _initial;
  List<int> _done = List.filled(_n, 0);
  int _fasts = 0, _fastsDone = 0;
  Map<String, int> _history = {};

  /// Today; replaceable in tests.
  DateTime Function() now = DateTime.now;
  DateTime get today => dateOnly(now());

  bool _loaded = false;

  /// Whether [load] has finished at least once.
  bool get loaded => _loaded;

  /// Loads once; the Qaza screen calls this, as the store is not loaded at
  /// app start.
  Future<void> ensureLoaded() async {
    if (!_loaded) await load();
  }

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    _loaded = true;
    _clearMemory();
    final raw = p.getString(key);
    if (raw == null) return;
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      List<int> six(Object? v) {
        final l = (v as List).map((e) => (e as num).toInt()).toList();
        if (l.length != _n) throw const FormatException('bad length');
        return [for (final x in l) x < 0 ? 0 : x];
      }

      final initial = six(m['initial']);
      final done = six(m['done']);
      final fasts = (m['fasts'] as num? ?? 0).toInt();
      final fastsDone = (m['fastsDone'] as num? ?? 0).toInt();
      final history = {
        for (final e
            in ((m['history'] as Map<String, dynamic>?) ?? const {}).entries)
          e.key: (e.value as num).toInt(),
      };
      _initial = initial;
      _done = done;
      _fasts = fasts < 0 ? 0 : fasts;
      _fastsDone = fastsDone < 0 ? 0 : fastsDone;
      _history = history;
    } catch (_) {
      _clearMemory();
    }
  }

  void _clearMemory() {
    _initial = null;
    _done = List.filled(_n, 0);
    _fasts = 0;
    _fastsDone = 0;
    _history = {};
  }

  void _save() {
    final p = _p;
    if (p != null) {
      if (_initial == null) {
        p.remove(key);
      } else {
        p.setString(
          key,
          jsonEncode({
            'v': 1,
            'initial': _initial,
            'done': _done,
            'fasts': _fasts,
            'fastsDone': _fastsDone,
            'history': _history,
          }),
        );
      }
    }
    notifyListeners();
  }

  bool get hasPlan => _initial != null;

  int initial(QazaPrayer p) => _initial?[p.index] ?? 0;
  int madeUp(QazaPrayer p) => _done[p.index];
  int remaining(QazaPrayer p) {
    final r = initial(p) - madeUp(p);
    return r < 0 ? 0 : r;
  }

  int get totalInitial => QazaPrayer.values.fold(0, (s, p) => s + initial(p));
  int get totalRemaining =>
      QazaPrayer.values.fold(0, (s, p) => s + remaining(p));

  /// Prayers made up that count against the plan (excess ignored).
  int get totalMadeUp => totalInitial - totalRemaining;

  /// Share of the plan made up, 0..1.
  double get progress => totalInitial == 0 ? 0 : totalMadeUp / totalInitial;

  int get fasts => _fasts;
  int get fastsMadeUp => _fastsDone;
  int get fastsRemaining => _fasts - _fastsDone < 0 ? 0 : _fasts - _fastsDone;

  /// Prayers made up on [day].
  int madeUpOn(DateTime day) => _history[dayKey(day)] ?? 0;

  /// Prayers made up in the seven days ending today.
  int get thisWeek {
    final t = today;
    var s = 0;
    for (var i = 0; i < 7; i++) {
      s += madeUpOn(DateTime(t.year, t.month, t.day - i));
    }
    return s;
  }

  /// Starts (or replaces) the plan from a calculator result. Made-up counts
  /// start again from zero.
  void setPlanFromEstimate(QazaEstimate e) => setPlan(
    {for (final p in QazaPrayer.values) p: e.count(p)},
    fasts: e.fasts,
    keepProgress: false,
  );

  /// Sets the owed counts. With [keepProgress] the made-up counts stay
  /// (for editing a plan); otherwise they reset.
  void setPlan(
    Map<QazaPrayer, int> counts, {
    int fasts = 0,
    bool keepProgress = true,
  }) {
    _initial = [
      for (final p in QazaPrayer.values)
        (counts[p] ?? 0) < 0 ? 0 : counts[p] ?? 0,
    ];
    _fasts = fasts < 0 ? 0 : fasts;
    if (!keepProgress) {
      _done = List.filled(_n, 0);
      _fastsDone = 0;
      _history = {};
    } else {
      // Made-up counts never exceed the plan.
      _done = [
        for (var i = 0; i < _n; i++) _done[i].clamp(0, _initial![i]).toInt(),
      ];
      _fastsDone = _fastsDone.clamp(0, _fasts).toInt();
    }
    _save();
  }

  void _addHistory(int delta) {
    final k = dayKey(today);
    final v = (_history[k] ?? 0) + delta;
    if (v <= 0) {
      _history.remove(k);
    } else {
      _history[k] = v;
    }
  }

  /// One [p] made up. Returns false when none remain.
  bool markMadeUp(QazaPrayer p) {
    if (remaining(p) == 0) return false;
    _done[p.index]++;
    _addHistory(1);
    _save();
    return true;
  }

  /// Takes back one made-up [p]. Returns false when there is none.
  bool undoMadeUp(QazaPrayer p) {
    if (_done[p.index] == 0) return false;
    _done[p.index]--;
    _addHistory(-1);
    _save();
    return true;
  }

  /// One full day made up: one of each prayer still remaining. Returns the
  /// prayers marked.
  List<QazaPrayer> markDayMadeUp() {
    final marked = [
      for (final p in QazaPrayer.values)
        if (remaining(p) > 0) p,
    ];
    if (marked.isEmpty) return marked;
    for (final p in marked) {
      _done[p.index]++;
    }
    _addHistory(marked.length);
    _save();
    return marked;
  }

  bool markFastMadeUp() {
    if (fastsRemaining == 0) return false;
    _fastsDone++;
    _save();
    return true;
  }

  bool undoFastMadeUp() {
    if (_fastsDone == 0) return false;
    _fastsDone--;
    _save();
    return true;
  }

  /// Removes the plan and all progress.
  void reset() {
    _clearMemory();
    _save();
  }
}
