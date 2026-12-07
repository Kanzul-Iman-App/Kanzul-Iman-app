import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/app_state.dart';
import 'package:holy_quran/features/progress/page_read_tracker.dart';
import 'package:holy_quran/features/progress/progress_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = ReadingProgressStore.instance;
  var clock = DateTime(2026, 12, 7, 10);

  Future<void> fresh([Map<String, Object> prefs = const {}]) async {
    SharedPreferences.setMockInitialValues(prefs);
    store.resetForTest();
    clock = DateTime(2026, 12, 7, 10);
    store.now = () => clock;
    await store.load();
  }

  /// Reloads from storage, as on the next app start.
  Future<void> reload() async {
    store.resetForTest();
    store.now = () => clock;
    await store.load();
  }

  test('starts empty', () async {
    await fresh();
    expect(store.loaded, isTrue);
    expect(store.lastRead, isNull);
    expect(store.bookmarks, isEmpty);
    expect(store.dailyGoal, 0);
    expect(store.todayPages, 0);
    expect(store.streak, 0);
    expect(store.khatamRead, 0);
    expect(store.pagesLeft, kMushafPages);
    expect(store.estimatedFinish, isNull);
    expect(store.translationIsMostRecent, isFalse);
  });

  test('load is idempotent', () async {
    await fresh();
    expect(identical(store.load(), store.load()), isTrue);
  });

  test('verse bookmarks: toggle, notes, restore, persistence', () async {
    await fresh();
    store.toggleBookmark(2, 255);
    expect(store.isBookmarked(2, 255), isTrue);
    store.addBookmark(18, 10, note: '  Cave  ');
    expect(store.bookmarks.first.surah, 18); // newest first
    expect(store.bookmarkOf(18, 10)!.note, 'Cave');
    store.setNote(2, 255, 'Ayat al-Kursi');
    store.addBookmark(18, 10, note: ''); // existing: clears the note only
    expect(store.bookmarks.length, 2);
    expect(store.bookmarkOf(18, 10)!.note, isNull);

    await reload();
    expect(store.isBookmarked(2, 255), isTrue);
    expect(store.bookmarkOf(2, 255)!.note, 'Ayat al-Kursi');
    expect(store.bookmarks.map((b) => '${b.surah}:${b.ayah}'), [
      '18:10',
      '2:255',
    ]);

    final b = store.bookmarkOf(2, 255)!;
    store.toggleBookmark(2, 255);
    expect(store.isBookmarked(2, 255), isFalse);
    store.restoreBookmark(1, b);
    expect(store.bookmarks[1].note, 'Ayat al-Kursi');
    store.restoreBookmark(0, b); // no duplicate
    expect(store.bookmarks.length, 2);
  });

  test('last read and most recent activity', () async {
    await fresh();
    store.setLastRead(2, 255, 'en');
    expect(store.lastRead!.surah, 2);
    expect(store.translationIsMostRecent, isTrue);
    clock = clock.add(const Duration(minutes: 1));
    store.noteMushafActivity();
    expect(store.translationIsMostRecent, isFalse);
    clock = clock.add(const Duration(minutes: 1));
    store.setLastRead(3, 7, 'hi');
    expect(store.translationIsMostRecent, isTrue);
    await reload();
    expect(store.lastRead!.ayah, 7);
    expect(store.lastRead!.language, 'hi');
    expect(store.translationIsMostRecent, isTrue);
  });

  test('page log: distinct pages per day, last 7 days', () async {
    await fresh();
    store
      ..recordPage(1)
      ..recordPage(2)
      ..recordPage(2)
      ..recordPage(0) // ignored
      ..recordPage(kMushafPages + 1); // ignored
    expect(store.todayPages, 2);
    clock = DateTime(2026, 12, 8, 9);
    store.recordPage(3);
    expect(store.todayPages, 1);
    expect(store.pagesOn(DateTime(2026, 12, 7)), 2);
    final week = store.lastDays(7);
    expect(week.length, 7);
    expect(week.last.$1, DateTime(2026, 12, 8));
    expect(week.last.$2, 1);
    expect(week[5].$2, 2);
    expect(store.translationIsMostRecent, isFalse);
    await reload();
    expect(store.pagesOn(DateTime(2026, 12, 7)), 2);
    expect(store.khatamRead, 3);
  });

  test('goal and streak across days', () async {
    await fresh();
    store.setDailyGoal(2);
    expect(store.dailyGoal, 2);
    // Dec 5: 2 pages, Dec 6: 3 pages, Dec 7: 1 page so far.
    var page = 1;
    for (final (day, n) in [(5, 2), (6, 3), (7, 1)]) {
      clock = DateTime(2026, 12, day, 20);
      for (var i = 0; i < n; i++) {
        store.recordPage(page++);
      }
    }
    expect(store.goalMetToday, isFalse);
    expect(store.streak, 2); // today not met yet: the streak still stands
    store.recordPage(page++);
    expect(store.goalMetToday, isTrue);
    expect(store.streak, 3);
    // A missed day breaks it.
    clock = DateTime(2026, 12, 9, 8);
    expect(store.streak, 0);
    // Goal off: any page counts.
    store.setDailyGoal(0);
    store.recordPage(page++);
    expect(store.streak, 1);
    await reload();
    expect(store.dailyGoal, 0);
  });

  test('goal labels', () {
    expect(goalLabel(28), contains('1 juz a day'));
    expect(goalLabel(28), contains('khatam in 31 days'));
    expect(goalLabel(4), contains('1 juz in 7 days'));
    expect(goalLabel(4), contains('khatam in 212 days'));
    expect(goalLabel(0), 'No daily goal');
    expect(kGoalPresets, containsAll([0, 1, 2, 4, 5, 10, 20, 28]));
  });

  test('khatam: percentage, estimate, complete, reset', () async {
    await fresh();
    expect(store.khatamStarted, DateTime(2026, 12, 7));
    for (var p = 1; p <= 10; p++) {
      store.recordPage(p);
    }
    clock = DateTime(2026, 12, 8, 10);
    for (var p = 11; p <= 20; p++) {
      store.recordPage(p);
    }
    expect(store.khatamRead, 20);
    expect(store.khatamFraction, closeTo(20 / 846, 1e-9));
    expect(store.pagesLeft, 826);
    expect(store.dailyAverage, 10); // 20 pages over 2 days
    expect(store.estimatedFinish, DateTime(2026, 12, 8 + 83));

    store.completeKhatam();
    expect(store.khatamsCompleted, 1);
    expect(store.khatamRead, 0);
    expect(store.khatamStarted, DateTime(2026, 12, 8));

    store.recordPage(5);
    store.resetKhatam();
    expect(store.khatamRead, 0);
    expect(store.khatamsCompleted, 1);

    // Reading every page completes it on its own.
    for (var p = 1; p <= kMushafPages; p++) {
      store.recordPage(p);
    }
    expect(store.khatamsCompleted, 2);
    expect(store.khatamRead, 0);
    expect(store.lastKhatamAt, isNotNull);
    await reload();
    expect(store.khatamsCompleted, 2);
  });

  test('corrupt data is ignored, key by key', () async {
    await fresh({
      ReadingProgressStore.kLastRead: '{not json',
      ReadingProgressStore.kBookmarks: '[{"s":"x"}]',
      ReadingProgressStore.kLog: '[1,2]',
      ReadingProgressStore.kKhatam: '"oops"',
      ReadingProgressStore.kGoal: 'five', // wrong type
      ReadingProgressStore.kMushafAt: 'yesterday',
    });
    expect(store.loaded, isTrue);
    expect(store.lastRead, isNull);
    expect(store.bookmarks, isEmpty);
    expect(store.todayPages, 0);
    expect(store.khatamRead, 0);
    expect(store.dailyGoal, 0);
    expect(store.mushafAt, isNull);
    store.recordPage(1);
    expect(store.todayPages, 1);

    await fresh({
      ReadingProgressStore.kKhatam: jsonEncode({
        'p': [1, 2, 0, 9999],
        's': '2026-12-01',
        'n': 4,
      }),
      ReadingProgressStore.kBookmarks: jsonEncode([
        {'s': 2, 'a': 255, 'c': 1},
      ]),
    });
    expect(store.khatamRead, 2);
    expect(store.khatamsCompleted, 4);
    expect(store.khatamStarted, DateTime(2026, 12, 1));
    expect(store.isBookmarked(2, 255), isTrue);
  });

  test('changes before loading are applied after it', () async {
    SharedPreferences.setMockInitialValues({});
    store.resetForTest();
    store.now = () => DateTime(2026, 12, 7);
    store.addBookmark(1, 1);
    await store.load();
    await Future<void>.delayed(Duration.zero);
    expect(store.isBookmarked(1, 1), isTrue);
  });

  test('backward compatible: AppState data is untouched', () async {
    final old = {
      'lastPage': 123,
      'bookmarks': jsonEncode([
        {'p': 5, 't': 'Surah Al-Baqarah', 'c': 1},
        {'p': 300, 't': 'Page 300'},
      ]),
      'nightMode': true,
    };
    await fresh(old);
    await AppState.instance.load();
    store
      ..recordPage(10)
      ..addBookmark(2, 255, note: 'x')
      ..setLastRead(2, 255, 'en')
      ..setDailyGoal(5);
    final p = await SharedPreferences.getInstance();
    expect(p.getInt('lastPage'), 123);
    expect(p.getString('bookmarks'), old['bookmarks']);
    expect(p.getBool('nightMode'), isTrue);
    for (final k in p.getKeys()) {
      expect(
        old.containsKey(k) || k.startsWith('progress.'),
        isTrue,
        reason: 'unexpected key $k',
      );
    }
    await AppState.instance.load();
    expect(AppState.instance.lastPage, 123);
    expect(AppState.instance.bookmarks.map((b) => b.page), [5, 300]);
  });

  group('PageReadTracker', () {
    testWidgets('counts a page after 3 s on screen', (tester) async {
      var t = DateTime(2026, 12, 7);
      Future<void> wait(Duration d) async {
        t = t.add(d);
        await tester.pump(d);
      }

      final read = <int>[];
      final tr = PageReadTracker(onRead: read.add, now: () => t);
      tr.show(10);
      await wait(const Duration(seconds: 2));
      expect(read, isEmpty);
      await wait(const Duration(seconds: 1));
      expect(read, [10]);
      tr.show(11);
      expect(read, [10]); // already counted
      tr.dispose();
      await wait(const Duration(seconds: 5));
      expect(read, [10]);
    });

    testWidgets('counts a page turned past after 1 s, not a quick flick', (
      tester,
    ) async {
      var t = DateTime(2026, 12, 7);
      Future<void> wait(Duration d) async {
        t = t.add(d);
        await tester.pump(d);
      }

      final read = <int>[];
      final tr = PageReadTracker(onRead: read.add, now: () => t);
      tr.show(10);
      await wait(const Duration(milliseconds: 300));
      tr.show(11); // flicked past
      expect(read, isEmpty);
      await wait(const Duration(milliseconds: 1500));
      tr.show(12); // turned past after reading a while
      expect(read, [11]);
      await wait(const Duration(milliseconds: 1500));
      tr.show(5); // jumped elsewhere: not a turn
      expect(read, [11]);
      tr.dispose();
    });
  });
}
