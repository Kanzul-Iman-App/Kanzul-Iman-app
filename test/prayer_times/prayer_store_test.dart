import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/prayer_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const lahore = City(
  name: 'Lahore',
  countryCode: 'PK',
  countryName: 'Pakistan',
  state: 'Punjab',
  lat: 31.558,
  lng: 74.3507,
  timeZone: 'Asia/Karachi',
  population: 6310888,
);

void main() {
  final store = PrayerStore.instance;

  test('starts empty with default settings', () async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    expect(store.city, isNull);
    expect(store.settings, const PrayerSettings());
  });

  test('saves and reloads city and settings', () async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    var notified = 0;
    void listener() => notified++;
    store.addListener(listener);
    await store.setCity(lahore);
    await store.updateSettings(store.settings
        .copyWith(method: CalcMethodChoice.muslimWorldLeague, hijriAdjust: 1)
        .withOffset(PrayerSlot.isha, 7));
    store.removeListener(listener);
    expect(notified, 2);

    final p = await SharedPreferences.getInstance();
    expect(p.getString('prayer.city'), isNotNull);
    expect(p.getString('prayer.settings'), isNotNull);

    await store.load();
    expect(store.city!.name, 'Lahore');
    expect(store.city!.timeZone, 'Asia/Karachi');
    expect(store.city!.lat, closeTo(31.558, 1e-9));
    expect(store.settings.method, CalcMethodChoice.muslimWorldLeague);
    expect(store.settings.hijriAdjust, 1);
    expect(store.settings.offsetOf(PrayerSlot.isha), 7);
    expect(store.settings.hanafiAsr, isTrue);
  });

  test('ignores corrupt saved data', () async {
    SharedPreferences.setMockInitialValues(
        {'prayer.city': '{not json', 'prayer.settings': '[1,2]'});
    await store.load();
    expect(store.city, isNull);
    expect(store.settings, const PrayerSettings());
  });
}
