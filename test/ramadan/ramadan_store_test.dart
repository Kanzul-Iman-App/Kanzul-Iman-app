import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/ramadan/ramadan_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final store = RamadanStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
  });

  test('statuses and stats', () {
    store.setFast(1447, 1, FastStatus.fasted);
    store.setFast(1447, 2, FastStatus.fasted);
    store.setFast(1447, 3, FastStatus.missed);
    store.setFast(1447, 4, FastStatus.travel);
    store.setFast(1447, 5, FastStatus.illness);
    store.setFast(1447, 6, FastStatus.haiz);
    store.setFast(1447, 7, FastStatus.madeUp);
    expect(store.fast(1447, 3), FastStatus.missed);
    expect(store.fast(1447, 8), FastStatus.none);
    var s = store.stats(1447);
    expect(s.kept, 2);
    expect(s.missed, 1);
    expect(s.excused, 3);
    expect(s.owed, 4);
    expect(s.madeUp, 1);

    // Making up a missed fast: no longer owed.
    store.setFast(1447, 3, FastStatus.madeUp);
    s = store.stats(1447);
    expect(s.owed, 3);
    expect(s.madeUp, 2);

    store.setFast(1447, 1, FastStatus.none);
    expect(store.stats(1447).kept, 1);
    // Out of range days are ignored.
    store.setFast(1447, 0, FastStatus.fasted);
    store.setFast(1447, 31, FastStatus.fasted);
    expect(store.stats(1447).kept, 1);
  });

  test('taraweeh: tick is 20, 8 and 12 allowed, other values ignored', () {
    store.toggleTaraweeh(1447, 1);
    expect(store.taraweeh(1447, 1), 20);
    store.setTaraweeh(1447, 2, 8);
    store.setTaraweeh(1447, 3, 12);
    store.setTaraweeh(1447, 4, 10);
    expect(store.taraweeh(1447, 4), 0);
    var s = store.stats(1447);
    expect(s.taraweehNights, 3);
    expect(s.taraweehRakats, 40);
    store.toggleTaraweeh(1447, 1);
    expect(store.taraweeh(1447, 1), 0);
    expect(store.stats(1447).taraweehNights, 2);
  });

  test('years are kept apart', () {
    store.setFast(1446, 1, FastStatus.missed);
    store.setFast(1447, 1, FastStatus.fasted);
    store.toggleTaraweeh(1447, 1);
    expect(store.fast(1446, 1), FastStatus.missed);
    expect(store.fast(1447, 1), FastStatus.fasted);
    expect(store.taraweeh(1446, 1), 0);
    expect(store.stats(1446).owed, 1);
    expect(store.stats(1447).owed, 0);
    expect(store.years, [1447, 1446]);
    // A year with nothing left is dropped.
    store.setFast(1446, 1, FastStatus.none);
    expect(store.years, [1447]);
  });

  test('persists across loads', () async {
    store.setFast(1447, 10, FastStatus.haiz);
    store.setTaraweeh(1447, 10, 8);
    store.setFast(1448, 2, FastStatus.fasted);
    await store.load();
    expect(store.fast(1447, 10), FastStatus.haiz);
    expect(store.taraweeh(1447, 10), 8);
    expect(store.fast(1448, 2), FastStatus.fasted);
    final p = await SharedPreferences.getInstance();
    expect(p.getString(RamadanStore.kYearsKey), isNotNull);
  });

  test('corrupt data gives an empty record', () async {
    for (final raw in ['not json', '[1,2]', '{"1447": 5}', '"x"']) {
      SharedPreferences.setMockInitialValues({RamadanStore.kYearsKey: raw});
      await store.load();
      expect(store.years, isEmpty, reason: raw);
    }
    // Bad entries inside a good record are skipped.
    SharedPreferences.setMockInitialValues({
      RamadanStore.kYearsKey:
          '{"1447": {"fasts": {"1": "fasted", "2": "bogus",'
          ' "40": "fasted", "x": "missed"}, "taraweeh": {"1": 20, "2": 7,'
          ' "3": "20"}}, "abc": {"fasts": {"1": "fasted"}}}',
    });
    await store.load();
    expect(store.years, [1447]);
    expect(store.fast(1447, 1), FastStatus.fasted);
    expect(store.fast(1447, 2), FastStatus.none);
    expect(store.stats(1447).kept, 1);
    expect(store.stats(1447).taraweehNights, 1);
  });
}
