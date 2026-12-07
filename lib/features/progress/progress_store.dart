import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Pages of the 13-line Indo-Pak Mushaf (every juz is 28 pages).
const int kMushafPages = 846;
const int kPagesPerJuz = 28;

/// Daily goal choices, in pages per day (0 = no goal).
const List<int> kGoalPresets = [0, 1, 2, 4, 5, 10, 20, 28];

/// "4 pages a day · 1 juz in 7 days · khatam in 212 days".
String goalLabel(int pages) {
  if (pages <= 0) return 'No daily goal';
  final juzDays = kPagesPerJuz / pages;
  final juz = juzDays == 1
      ? '1 juz a day'
      : juzDays < 1
      ? '${(pages / kPagesPerJuz).toStringAsFixed(1)} juz a day'
      : '1 juz in ${juzDays % 1 == 0 ? juzDays.toInt() : juzDays.toStringAsFixed(1)} days';
  final khatam = (kMushafPages / pages).ceil();
  return '$pages page${pages == 1 ? '' : 's'} a day · $juz · khatam in $khatam days';
}

/// Where the user left off in the Translation.
class LastRead {
  final int surah, ayah;
  final String language;

  /// Milliseconds since epoch.
  final int time;
  const LastRead(this.surah, this.ayah, this.language, this.time);

  Map<String, dynamic> toJson() => {
    's': surah,
    'a': ayah,
    'l': language,
    't': time,
  };
  static LastRead fromJson(Map<String, dynamic> j) => LastRead(
    j['s'] as int,
    j['a'] as int,
    (j['l'] as String?) ?? 'en',
    (j['t'] as int?) ?? 0,
  );
}

/// A bookmarked verse of the Translation.
class VerseBookmark {
  final int surah, ayah;
  final String? note;
  final int createdAt;
  const VerseBookmark(
    this.surah,
    this.ayah, {
    this.note,
    required this.createdAt,
  });

  VerseBookmark withNote(String? n) => VerseBookmark(
    surah,
    ayah,
    note: (n == null || n.trim().isEmpty) ? null : n.trim(),
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    's': surah,
    'a': ayah,
    if (note != null) 'n': note,
    'c': createdAt,
  };
  static VerseBookmark fromJson(Map<String, dynamic> j) => VerseBookmark(
    j['s'] as int,
    j['a'] as int,
    note: j['n'] as String?,
    createdAt: (j['c'] as int?) ?? 0,
  );
}

/// Reading progress: the Translation's last-read verse and verse bookmarks,
/// the Mushaf pages read per day, a daily goal with its streak, and the
/// khatam tracker. Saved under keys starting with `progress.`; it never
/// touches [AppState]'s keys (`lastPage`, `bookmarks`).
///
/// [load] is idempotent; screens call it on first use, so the store also works
/// when the app did not load it at start-up. Changes made before loading has
/// finished are applied once it has.
class ReadingProgressStore extends ChangeNotifier {
  ReadingProgressStore._();
  static final ReadingProgressStore instance = ReadingProgressStore._();

  static const kLastRead = 'progress.last_read';
  static const kMushafAt = 'progress.mushaf_at';
  static const kBookmarks = 'progress.verse_bookmarks';
  static const kLog = 'progress.page_log';
  static const kGoal = 'progress.goal';
  static const kKhatam = 'progress.khatam';

  /// Days of page log kept.
  static const _keepDays = 400;

  /// The clock; tests replace it.
  DateTime Function() now = DateTime.now;

  SharedPreferences? _p;
  Future<void>? _loading;
  bool _loaded = false;
  bool get loaded => _loaded;

  LastRead? lastRead;

  /// Last time the Mushaf reader was used (ms since epoch).
  int? mushafAt;
  List<VerseBookmark> bookmarks = [];

  /// Distinct pages read per day, by date key `yyyy-mm-dd`.
  Map<String, Set<int>> _log = {};
  int dailyGoal = 0;

  Set<int> _khatamPages = {};
  String _khatamStart = '';
  int khatamsCompleted = 0;

  /// When the last khatam was completed (ms since epoch).
  int? lastKhatamAt;

  // ------------------------------------------------------------ loading

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      _p = await SharedPreferences.getInstance();
    } catch (e) {
      debugPrint('Reading progress: no storage ($e)');
    }
    final p = _p;
    if (p != null) {
      T? read<T>(String key, T Function(dynamic) parse) {
        final raw = p.getString(key);
        if (raw == null) return null;
        try {
          return parse(jsonDecode(raw));
        } catch (e) {
          debugPrint('Reading progress: ignoring bad $key ($e)');
          return null;
        }
      }

      lastRead = read(
        kLastRead,
        (j) => LastRead.fromJson(j as Map<String, dynamic>),
      );
      mushafAt = _safe(() => p.getInt(kMushafAt));
      bookmarks =
          read(
            kBookmarks,
            (j) => [
              for (final b in j as List)
                VerseBookmark.fromJson(b as Map<String, dynamic>),
            ],
          ) ??
          [];
      _log =
          read(
            kLog,
            (j) => {
              for (final MapEntry(:key, :value)
                  in (j as Map<String, dynamic>).entries)
                key: {for (final x in value as List) x as int},
            },
          ) ??
          {};
      dailyGoal = (_safe(() => p.getInt(kGoal)) ?? 0).clamp(0, kMushafPages);
      read(kKhatam, (j) {
        final m = j as Map<String, dynamic>;
        _khatamPages = {for (final x in (m['p'] as List? ?? const [])) x as int}
          ..removeWhere((x) => x < 1 || x > kMushafPages);
        _khatamStart = (m['s'] as String?) ?? '';
        khatamsCompleted = (m['n'] as int?) ?? 0;
        lastKhatamAt = m['l'] as int?;
        return true;
      });
    }
    if (_khatamStart.isEmpty) _khatamStart = dayKey(now());
    _loaded = true;
    notifyListeners();
  }

  static T? _safe<T>(T? Function() f) {
    try {
      return f();
    } catch (_) {
      return null;
    }
  }

  /// Forgets everything in memory so the next [load] reads storage again.
  @visibleForTesting
  void resetForTest() {
    _p = null;
    _loading = null;
    _loaded = false;
    lastRead = null;
    mushafAt = null;
    bookmarks = [];
    _log = {};
    dailyGoal = 0;
    _khatamPages = {};
    _khatamStart = '';
    khatamsCompleted = 0;
    lastKhatamAt = null;
    now = DateTime.now;
  }

  void _mutate(void Function() change) {
    void apply() {
      change();
      _save();
      notifyListeners();
    }

    if (_loaded) {
      apply();
    } else {
      load().then((_) => apply());
    }
  }

  void _save() {
    final p = _p;
    if (p == null) return;
    final lr = lastRead;
    if (lr != null) p.setString(kLastRead, jsonEncode(lr.toJson()));
    if (mushafAt != null) p.setInt(kMushafAt, mushafAt!);
    p.setString(
      kBookmarks,
      jsonEncode([for (final b in bookmarks) b.toJson()]),
    );
    p.setString(
      kLog,
      jsonEncode({
        for (final MapEntry(:key, :value) in _log.entries)
          key: (value.toList()..sort()),
      }),
    );
    p.setInt(kGoal, dailyGoal);
    p.setString(
      kKhatam,
      jsonEncode({
        'p': _khatamPages.toList()..sort(),
        's': _khatamStart,
        'n': khatamsCompleted,
        if (lastKhatamAt != null) 'l': lastKhatamAt,
      }),
    );
  }

  // ------------------------------------------------------------ dates

  static String dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime get today => _day(now());

  static DateTime? _parseDay(String key) {
    final parts = key.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]),
        m = int.tryParse(parts[1]),
        d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    return DateTime(y, m, d);
  }

  // ------------------------------------------------------------ translation

  /// Saves the Translation position (the top-most visible verse).
  void setLastRead(int surah, int ayah, String language) => _mutate(() {
    lastRead = LastRead(surah, ayah, language, now().millisecondsSinceEpoch);
  });

  /// Notes that the Mushaf reader is in use (for "continue reading").
  void noteMushafActivity() => _mutate(() {
    mushafAt = now().millisecondsSinceEpoch;
  });

  /// Whether the most recent reading was in the Translation.
  bool get translationIsMostRecent {
    final lr = lastRead;
    if (lr == null) return false;
    final m = mushafAt;
    return m == null || lr.time > m;
  }

  bool isBookmarked(int surah, int ayah) =>
      bookmarks.any((b) => b.surah == surah && b.ayah == ayah);

  VerseBookmark? bookmarkOf(int surah, int ayah) {
    for (final b in bookmarks) {
      if (b.surah == surah && b.ayah == ayah) return b;
    }
    return null;
  }

  /// Adds a bookmark (newest first), or updates the note of an existing one.
  void addBookmark(int surah, int ayah, {String? note}) => _mutate(() {
    final old = bookmarkOf(surah, ayah);
    if (old != null) {
      bookmarks = [
        for (final b in bookmarks) identical(b, old) ? b.withNote(note) : b,
      ];
    } else {
      bookmarks = [
        VerseBookmark(
          surah,
          ayah,
          createdAt: now().millisecondsSinceEpoch,
        ).withNote(note),
        ...bookmarks,
      ];
    }
  });

  void removeBookmark(int surah, int ayah) => _mutate(() {
    bookmarks = [
      for (final b in bookmarks)
        if (b.surah != surah || b.ayah != ayah) b,
    ];
  });

  /// Adds or removes the bookmark of a verse.
  void toggleBookmark(int surah, int ayah) => isBookmarked(surah, ayah)
      ? removeBookmark(surah, ayah)
      : addBookmark(surah, ayah);

  void setNote(int surah, int ayah, String? note) => _mutate(() {
    bookmarks = [
      for (final b in bookmarks)
        b.surah == surah && b.ayah == ayah ? b.withNote(note) : b,
    ];
  });

  /// Puts a removed bookmark back at [index] (undo).
  void restoreBookmark(int index, VerseBookmark b) => _mutate(() {
    if (isBookmarked(b.surah, b.ayah)) return;
    bookmarks = [...bookmarks]..insert(index.clamp(0, bookmarks.length), b);
  });

  // ------------------------------------------------------------ Mushaf log

  /// Records [page] as read today (and in the current khatam).
  void recordPage(int page) {
    if (page < 1 || page > kMushafPages) return;
    _mutate(() {
      final t = now();
      mushafAt = t.millisecondsSinceEpoch;
      (_log[dayKey(t)] ??= <int>{}).add(page);
      _prune(t);
      _khatamPages.add(page);
      if (_khatamPages.length >= kMushafPages) _completeKhatam();
    });
  }

  void _prune(DateTime t) {
    if (_log.length <= _keepDays) return;
    final cutoff = DateTime(t.year, t.month, t.day - _keepDays);
    _log.removeWhere((k, _) {
      final d = _parseDay(k);
      return d == null || d.isBefore(cutoff);
    });
  }

  int pagesOn(DateTime day) => _log[dayKey(day)]?.length ?? 0;
  int get todayPages => pagesOn(today);

  /// Pages read on each of the last [days] days, oldest first, ending today.
  List<(DateTime, int)> lastDays([int days = 7]) {
    final t = today;
    return [
      for (var i = days - 1; i >= 0; i--)
        (
          DateTime(t.year, t.month, t.day - i),
          pagesOn(DateTime(t.year, t.month, t.day - i)),
        ),
    ];
  }

  void setDailyGoal(int pages) => _mutate(() {
    dailyGoal = pages.clamp(0, kMushafPages);
  });

  bool get goalMetToday => todayPages >= (dailyGoal > 0 ? dailyGoal : 1);

  /// Consecutive days meeting the goal (at least one page when there is no
  /// goal), up to today. Today counts once met; until then the streak still
  /// stands from yesterday.
  int get streak {
    final need = dailyGoal > 0 ? dailyGoal : 1;
    var d = today;
    if (pagesOn(d) < need) d = DateTime(d.year, d.month, d.day - 1);
    var n = 0;
    while (pagesOn(d) >= need) {
      n++;
      d = DateTime(d.year, d.month, d.day - 1);
    }
    return n;
  }

  // ------------------------------------------------------------ khatam

  Set<int> get khatamPages => Set.unmodifiable(_khatamPages);
  int get khatamRead => _khatamPages.length;
  int get pagesLeft => kMushafPages - _khatamPages.length;
  double get khatamFraction => _khatamPages.length / kMushafPages;
  DateTime get khatamStarted => _parseDay(_khatamStart) ?? today;

  /// Pages a day since the current khatam started (today included).
  double get dailyAverage {
    final days = today.difference(khatamStarted).inHours / 24;
    return _khatamPages.length / (days.round() + 1).clamp(1, 1 << 30);
  }

  /// When the khatam would finish at [dailyAverage]; null with no pages read.
  DateTime? get estimatedFinish {
    final avg = dailyAverage;
    if (avg <= 0) return null;
    final t = today;
    return DateTime(t.year, t.month, t.day + (pagesLeft / avg).ceil());
  }

  void _completeKhatam() {
    khatamsCompleted++;
    lastKhatamAt = now().millisecondsSinceEpoch;
    _khatamPages = {};
    _khatamStart = dayKey(now());
  }

  /// Counts the current khatam as complete and starts a new one.
  void completeKhatam() => _mutate(_completeKhatam);

  /// Starts the current khatam over, without counting it.
  void resetKhatam() => _mutate(() {
    _khatamPages = {};
    _khatamStart = dayKey(now());
  });
}
