import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One dhikr counter.
class TasbeehCounter {
  final String id;
  String name;

  /// Arabic text of the dhikr; empty when none.
  String arabic;

  /// Count of one round; 0 means no target (counts without end).
  int target;

  /// Count in the current round.
  int count;

  /// Every count ever made on this counter.
  int total;

  /// Rounds completed (each time [count] reached [target]).
  int rounds;
  DateTime updated;

  /// Built-in counters can't be edited or deleted.
  final bool preset;

  TasbeehCounter({
    required this.id,
    required this.name,
    this.arabic = '',
    this.target = 0,
    this.count = 0,
    this.total = 0,
    this.rounds = 0,
    DateTime? updated,
    this.preset = false,
  }) : updated = updated ?? DateTime.fromMillisecondsSinceEpoch(0);

  bool get hasTarget => target > 0;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'arabic': arabic,
        'target': target,
        'count': count,
        'total': total,
        'rounds': rounds,
        'updated': updated.millisecondsSinceEpoch,
        'preset': preset,
      };

  factory TasbeehCounter.fromJson(Map<String, dynamic> j) => TasbeehCounter(
        id: j['id'] as String,
        name: j['name'] as String,
        arabic: (j['arabic'] as String?) ?? '',
        target: _nonNeg(j['target']),
        count: _nonNeg(j['count']),
        total: _nonNeg(j['total']),
        rounds: _nonNeg(j['rounds']),
        updated: DateTime.fromMillisecondsSinceEpoch(_nonNeg(j['updated'])),
        preset: j['preset'] == true,
      );

  static int _nonNeg(Object? v) => v is int && v > 0 ? v : 0;
}

/// What a tap did.
enum TapResult {
  /// Counted one.
  counted,

  /// Counted one and completed a round (count went back to 0).
  roundComplete,

  /// Tasbeeh-e-Fatima: completed the whole 33/33/34 sequence.
  sequenceComplete,
}

/// The built-in counters, in order. The first three make Tasbeeh-e-Fatima.
List<TasbeehCounter> presetCounters() => [
      TasbeehCounter(
          id: 'subhanallah',
          name: 'SubhanAllah',
          arabic: 'سُبْحَانَ اللّٰهِ',
          target: 33,
          preset: true),
      TasbeehCounter(
          id: 'alhamdulillah',
          name: 'Alhamdulillah',
          arabic: 'اَلْحَمْدُ لِلّٰهِ',
          target: 33,
          preset: true),
      TasbeehCounter(
          id: 'allahu_akbar',
          name: 'Allahu Akbar',
          arabic: 'اَللّٰهُ اَكْبَرُ',
          target: 34,
          preset: true),
      TasbeehCounter(
          id: 'la_ilaha_illallah',
          name: 'La ilaha illallah',
          arabic: 'لَا اِلٰهَ اِلَّا اللّٰهُ',
          target: 100,
          preset: true),
      TasbeehCounter(
          id: 'astaghfirullah',
          name: 'Astaghfirullah',
          arabic: 'اَسْتَغْفِرُ اللّٰهَ',
          target: 100,
          preset: true),
      TasbeehCounter(
          id: 'durood',
          name: 'Durood Sharif',
          arabic: 'صَلَّى اللّٰهُ عَلَيْهِ وَاٰلِهٖ وَسَلَّم',
          target: 100,
          preset: true),
    ];

/// Tasbeeh-e-Fatima: counter ids and their counts, in order.
const kFatimaSequence = [
  ('subhanallah', 33),
  ('alhamdulillah', 33),
  ('allahu_akbar', 34),
];

String _dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The digital tasbeeh: counters, the active one, Tasbeeh-e-Fatima mode and
/// today's total. Saved on the device after every change.
class TasbeehStore extends ChangeNotifier {
  TasbeehStore._();
  static final TasbeehStore instance = TasbeehStore._();

  static const kCounters = 'tasbeeh.counters';
  static const kActive = 'tasbeeh.active';
  static const kFatima = 'tasbeeh.fatima';
  static const kFatimaStep = 'tasbeeh.fatimaStep';
  static const kVibrate = 'tasbeeh.vibrate';
  static const kToday = 'tasbeeh.today';

  SharedPreferences? _p;
  List<TasbeehCounter> _counters = presetCounters();
  String _activeId = 'subhanallah';
  bool _fatima = false;
  int _fatimaStep = 0;
  bool _vibrate = true;
  String _todayKey = '';
  int _todayCount = 0;

  /// Now; replaceable in tests.
  DateTime Function() now = DateTime.now;

  List<TasbeehCounter> get counters => List.unmodifiable(_counters);
  bool get fatimaMode => _fatima;

  /// 0, 1 or 2: the current step of Tasbeeh-e-Fatima.
  int get fatimaStep => _fatimaStep;
  bool get vibrate => _vibrate;

  TasbeehCounter get active {
    if (_fatima) {
      final c = byId(kFatimaSequence[_fatimaStep].$1);
      if (c != null) return c;
    }
    return byId(_activeId) ?? _counters.first;
  }

  /// Target of the active counter in the current mode (0 = none).
  int get activeTarget =>
      _fatima ? kFatimaSequence[_fatimaStep].$2 : active.target;

  TasbeehCounter? byId(String id) {
    for (final c in _counters) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Counts made today across all counters.
  int get todayCount => _todayKey == _dayKey(now()) ? _todayCount : 0;

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    _counters = _readCounters(p.getString(kCounters));
    _activeId = p.getString(kActive) ?? _counters.first.id;
    if (byId(_activeId) == null) _activeId = _counters.first.id;
    _fatima = p.getBool(kFatima) ?? false;
    _fatimaStep = (p.getInt(kFatimaStep) ?? 0).clamp(0, kFatimaSequence.length - 1);
    _vibrate = p.getBool(kVibrate) ?? true;
    _todayKey = '';
    _todayCount = 0;
    try {
      final t = jsonDecode(p.getString(kToday) ?? '{}') as Map<String, dynamic>;
      _todayKey = (t['date'] as String?) ?? '';
      _todayCount = TasbeehCounter._nonNeg(t['count']);
    } catch (_) {}
    notifyListeners();
  }

  /// Saved counters, with any missing preset put back; presets when the data
  /// is missing or unreadable.
  static List<TasbeehCounter> _readCounters(String? raw) {
    if (raw == null) return presetCounters();
    try {
      final list = [
        for (final e in jsonDecode(raw) as List)
          TasbeehCounter.fromJson(e as Map<String, dynamic>)
      ];
      if (list.isEmpty) return presetCounters();
      final ids = list.map((c) => c.id).toSet();
      final missing = presetCounters().where((c) => !ids.contains(c.id));
      return [...missing, ...list];
    } catch (_) {
      return presetCounters();
    }
  }

  void _save() {
    final p = _p;
    if (p != null) {
      p.setString(kCounters, jsonEncode([for (final c in _counters) c.toJson()]));
      p.setString(kActive, _activeId);
      p.setBool(kFatima, _fatima);
      p.setInt(kFatimaStep, _fatimaStep);
      p.setBool(kVibrate, _vibrate);
      p.setString(kToday, jsonEncode({'date': _todayKey, 'count': _todayCount}));
    }
    notifyListeners();
  }

  void _addToday(int n) {
    final k = _dayKey(now());
    if (_todayKey != k) {
      _todayKey = k;
      _todayCount = 0;
    }
    _todayCount = (_todayCount + n).clamp(0, 1 << 31);
  }

  /// Counts one on the active counter.
  TapResult increment() {
    final c = active;
    final target = activeTarget;
    c.count++;
    c.total++;
    c.updated = now();
    _addToday(1);
    var result = TapResult.counted;
    if (target > 0 && c.count >= target) {
      c.count = 0;
      c.rounds++;
      result = TapResult.roundComplete;
      if (_fatima) {
        _fatimaStep++;
        if (_fatimaStep >= kFatimaSequence.length) {
          _fatimaStep = 0;
          result = TapResult.sequenceComplete;
        }
      }
    }
    _save();
    return result;
  }

  /// Takes back one count of the current round; nothing below 0.
  void decrement() {
    final c = active;
    if (c.count == 0) return;
    c.count--;
    if (c.total > 0) c.total--;
    c.updated = now();
    _addToday(-1);
    _save();
  }

  /// Sets the current round of the active counter back to 0. In
  /// Tasbeeh-e-Fatima mode the whole sequence starts again.
  void resetCurrent() {
    if (_fatima) {
      for (final (id, _) in kFatimaSequence) {
        byId(id)?.count = 0;
      }
      _fatimaStep = 0;
    } else {
      active.count = 0;
    }
    active.updated = now();
    _save();
  }

  void select(String id) {
    if (byId(id) == null) return;
    _activeId = id;
    _fatima = false;
    _save();
  }

  void setFatimaMode(bool on) {
    if (on == _fatima) return;
    _fatima = on;
    if (on) {
      _fatimaStep = 0;
      for (final (id, _) in kFatimaSequence) {
        byId(id)?.count = 0;
      }
    }
    _save();
  }

  void setVibrate(bool on) {
    _vibrate = on;
    _save();
  }

  /// Adds a custom counter, makes it active and returns it.
  TasbeehCounter add({required String name, String arabic = '', int target = 0}) {
    final c = TasbeehCounter(
      id: 'c${now().microsecondsSinceEpoch}_${_counters.length}',
      name: name.trim(),
      arabic: arabic.trim(),
      target: target < 0 ? 0 : target,
      updated: now(),
    );
    _counters.add(c);
    _activeId = c.id;
    _fatima = false;
    _save();
    return c;
  }

  /// Changes a custom counter. Presets can't be changed.
  void edit(String id, {required String name, String arabic = '', int target = 0}) {
    final c = byId(id);
    if (c == null || c.preset) return;
    c
      ..name = name.trim()
      ..arabic = arabic.trim()
      ..target = target < 0 ? 0 : target
      ..updated = now();
    if (c.hasTarget && c.count >= c.target) c.count = 0;
    _save();
  }

  /// Deletes a custom counter. Presets can't be deleted.
  void delete(String id) {
    final c = byId(id);
    if (c == null || c.preset) return;
    _counters.remove(c);
    if (_activeId == id) _activeId = _counters.first.id;
    _save();
  }
}
