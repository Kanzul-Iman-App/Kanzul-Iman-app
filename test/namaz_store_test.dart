import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/namaz/namaz_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final store = NamazStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store
      ..clear()
      ..now = () => DateTime(2026, 12, 5, 21);
  });

  void allPrayed(DateTime d) {
    for (final p in Prayer.values) {
      store.set(d, p, PrayerStatus.onTime);
    }
  }

  test('marks and clears a prayer', () {
    final d = DateTime(2026, 12, 5);
    store.set(d, Prayer.asr, PrayerStatus.qaza);
    expect(store.status(d, Prayer.asr), PrayerStatus.qaza);
    expect(store.prayedCount(d), 1);
    store.set(d, Prayer.asr, PrayerStatus.none);
    expect(store.status(d, Prayer.asr), PrayerStatus.none);
  });

  test('streak counts complete days, ignoring an unfinished today', () {
    allPrayed(DateTime(2026, 12, 2));
    allPrayed(DateTime(2026, 12, 3));
    allPrayed(DateTime(2026, 12, 4));
    store.set(DateTime(2026, 12, 5), Prayer.fajr, PrayerStatus.onTime);
    expect(store.streak, 3);
    allPrayed(DateTime(2026, 12, 5));
    expect(store.streak, 4);
  });

  test('qaza pending and month stats', () {
    store.set(DateTime(2026, 11, 30), Prayer.isha, PrayerStatus.missed);
    store.set(DateTime(2026, 12, 1), Prayer.fajr, PrayerStatus.missed);
    store.set(DateTime(2026, 12, 1), Prayer.zuhr, PrayerStatus.qaza);
    allPrayed(DateTime(2026, 12, 2));
    expect(store.qazaPending, 2);
    final m = store.month(2026, 12);
    expect((m.onTime, m.qaza, m.missed, m.days), (5, 1, 1, 5));
  });

  test('entries survive a reload', () async {
    store.set(DateTime(2026, 12, 5), Prayer.maghrib, PrayerStatus.onTime);
    await store.load();
    expect(store.status(DateTime(2026, 12, 5), Prayer.maghrib), PrayerStatus.onTime);
  });
}
