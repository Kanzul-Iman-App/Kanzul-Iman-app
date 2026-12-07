import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../translation/translation_data.dart';
import 'duas_data.dart';

String _dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// Favourite duas, today's repeat counts and the transliteration switch.
/// Saved on the device after every change. Counts start again each day.
class DuasStore extends ChangeNotifier {
  DuasStore({DateTime Function()? now}) : now = now ?? DateTime.now;
  static final DuasStore instance = DuasStore();

  static const kFavourites = 'duas.favourites';
  static const kCounts = 'duas.counts';
  static const kTranslit = 'duas.translit';

  /// Now; replaceable in tests.
  DateTime Function() now;

  /// Loads the Kanzul Iman text for Quranic duas; replaceable in tests.
  static Future<TranslationText?> Function(TranslationInfo info)
      loadTranslation = TranslationStore.instance.text;

  SharedPreferences? _p;
  final List<String> _favourites = [];
  String _countsDay = '';
  final Map<String, int> _counts = {};
  bool _showTransliteration = true;

  bool get showTransliteration => _showTransliteration;

  /// Favourite entries, most recently added last.
  List<Dua> get favourites =>
      [for (final id in _favourites) ?duaById(id)];

  bool isFavourite(String id) => _favourites.contains(id);

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    _favourites
      ..clear()
      ..addAll((p.getStringList(kFavourites) ?? const <String>[])
          .where((id) => duaById(id) != null));
    _showTransliteration = p.getBool(kTranslit) ?? true;
    _countsDay = '';
    _counts.clear();
    try {
      final j = jsonDecode(p.getString(kCounts) ?? '{}') as Map<String, dynamic>;
      _countsDay = (j['date'] as String?) ?? '';
      final c = (j['counts'] as Map<String, dynamic>?) ?? const {};
      for (final e in c.entries) {
        final v = e.value;
        if (v is int && v > 0) _counts[e.key] = v;
      }
    } catch (_) {}
    notifyListeners();
  }

  void toggleFavourite(String id) {
    if (!_favourites.remove(id)) _favourites.add(id);
    _p?.setStringList(kFavourites, List.of(_favourites));
    notifyListeners();
  }

  void setShowTransliteration(bool v) {
    _showTransliteration = v;
    _p?.setBool(kTranslit, v);
    notifyListeners();
  }

  /// Drops the counts of an earlier day.
  void _rollDay() {
    final k = _dayKey(now());
    if (_countsDay != k) {
      _countsDay = k;
      _counts.clear();
    }
  }

  /// Times [dua] has been recited today.
  int countToday(Dua dua) =>
      _countsDay == _dayKey(now()) ? (_counts[dua.id] ?? 0) : 0;

  bool isDone(Dua dua) => countToday(dua) >= dua.count;

  /// Counts one recitation, up to the dua's count. True when this tap
  /// completed it.
  bool tap(Dua dua) {
    _rollDay();
    final c = _counts[dua.id] ?? 0;
    if (c >= dua.count) return false;
    _counts[dua.id] = c + 1;
    _saveCounts();
    return c + 1 >= dua.count;
  }

  /// Sets today's count of [dua] back to 0.
  void resetCount(Dua dua) {
    _rollDay();
    _counts.remove(dua.id);
    _saveCounts();
  }

  /// (done, total) entries of [duas] for today.
  (int, int) progress(List<Dua> duas) =>
      (duas.where(isDone).length, duas.length);

  void _saveCounts() {
    _p?.setString(kCounts, jsonEncode({'date': _countsDay, 'counts': _counts}));
    notifyListeners();
  }
}
