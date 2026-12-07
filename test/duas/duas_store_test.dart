import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/duas/duas_data.dart';
import 'package:holy_quran/features/duas/duas_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late DateTime clock;
  DuasStore make() => DuasStore(now: () => clock);

  setUp(() {
    clock = DateTime(2026, 12, 7, 6);
    SharedPreferences.setMockInitialValues({});
  });

  test('favourites are saved and read back', () async {
    final a = make();
    await a.load();
    expect(a.favourites, isEmpty);
    a.toggleFavourite('m_asbahna');
    a.toggleFavourite('q_2_201');
    expect(a.isFavourite('m_asbahna'), isTrue);
    final p = await SharedPreferences.getInstance();
    expect(p.getStringList(DuasStore.kFavourites), ['m_asbahna', 'q_2_201']);

    final b = make();
    await b.load();
    expect(b.favourites.map((d) => d.id), ['m_asbahna', 'q_2_201']);
    b.toggleFavourite('m_asbahna');
    expect(b.isFavourite('m_asbahna'), isFalse);
    expect(p.getStringList(DuasStore.kFavourites), ['q_2_201']);
  });

  test('unknown favourite ids are dropped', () async {
    SharedPreferences.setMockInitialValues({
      DuasStore.kFavourites: ['gone', 'd_rain'],
    });
    final s = make();
    await s.load();
    expect(s.favourites.map((d) => d.id), ['d_rain']);
  });

  test('counts stop at the target and persist the same day', () async {
    final s = make();
    await s.load();
    final d = duaById('m_bismillah')!; // ×3
    expect(s.tap(d), isFalse);
    expect(s.tap(d), isFalse);
    expect(s.tap(d), isTrue);
    expect(s.tap(d), isFalse);
    expect(s.countToday(d), 3);
    expect(s.isDone(d), isTrue);

    clock = DateTime(2026, 12, 7, 20);
    final again = make();
    await again.load();
    expect(again.countToday(d), 3);
    again.resetCount(d);
    expect(again.countToday(d), 0);
  });

  test('counts reset the next day', () async {
    final s = make();
    await s.load();
    final d = duaById('m_subhan')!;
    final once = duaById('m_asbahna')!;
    s.tap(d);
    s.tap(once);
    expect(s.progress(duasIn(DuaCategory.morning)).$1, 1);

    clock = DateTime(2026, 12, 8, 0, 1);
    expect(s.countToday(d), 0);
    expect(s.progress(duasIn(DuaCategory.morning)).$1, 0);
    s.tap(d);
    expect(s.countToday(d), 1);

    final later = make();
    await later.load();
    expect(later.countToday(d), 1);
    expect(later.countToday(once), 0);
  });

  test('transliteration switch is saved', () async {
    final s = make();
    await s.load();
    expect(s.showTransliteration, isTrue);
    s.setShowTransliteration(false);
    final t = make();
    await t.load();
    expect(t.showTransliteration, isFalse);
  });
}
