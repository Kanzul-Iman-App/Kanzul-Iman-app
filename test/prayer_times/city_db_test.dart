import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = CityDb.instance;

  setUpAll(() async {
    await db.load();
  });

  test('loads countries sorted by name', () {
    expect(db.loaded, isTrue);
    final names = db.countries.map((c) => c.name).toList();
    expect(names.length, greaterThan(200));
    expect(names, orderedEquals([...names]..sort()));
  });

  test('Pakistan > Sindh > Karachi', () {
    expect(db.countries.any((c) => c.code == 'PK' && c.name == 'Pakistan'),
        isTrue);
    expect(db.statesOf('PK'), contains('Sindh'));
    final cities = db.citiesOf('PK', 'Sindh');
    expect(cities.first.name, 'Karachi');
    expect(cities.first.timeZone, 'Asia/Karachi');
    expect(cities.first.label, 'Karachi, Sindh, Pakistan');
    for (var i = 1; i < cities.length; i++) {
      expect(cities[i - 1].population >= cities[i].population, isTrue);
    }
  });

  test('search finds Bareilly, folds case and accents', () {
    final hits = db.search('bareil');
    expect(hits.any((c) => c.name == 'Bareilly' && c.countryCode == 'IN'),
        isTrue);
    expect(db.search('SÃO PAULO').first.name, 'São Paulo');
    expect(db.search('karachi', countryCode: 'IN'), isEmpty);
    expect(db.search('a', limit: 5).length, 5);
  });

  test('important places are present', () {
    for (final n in ['Makkah', 'Madinah', 'Lahore', 'Mumbai', 'Dhaka',
        'London', 'Dubai']) {
      expect(db.search(n).any((c) => c.name == n), isTrue, reason: n);
    }
  });

  test('nearest to the Kaaba is Makkah', () {
    final c = db.nearest(21.4225, 39.8262);
    expect(c.name, 'Makkah');
    expect(c.countryCode, 'SA');
    expect(c.timeZone, 'Asia/Riyadh');
  });

  test('City JSON round-trip', () {
    final c = db.search('Karachi').first;
    final back = City.fromJson(
        jsonDecode(jsonEncode(c.toJson())) as Map<String, dynamic>);
    expect(back.name, c.name);
    expect(back.countryCode, c.countryCode);
    expect(back.countryName, c.countryName);
    expect(back.state, c.state);
    expect(back.lat, c.lat);
    expect(back.lng, c.lng);
    expect(back.timeZone, c.timeZone);
    expect(back.population, c.population);
  });
}
