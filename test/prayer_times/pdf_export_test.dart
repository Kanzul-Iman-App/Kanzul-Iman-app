import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/prayer_calc.dart';
import 'package:holy_quran/features/prayer_times/timetable_pdf.dart';

const karachi = City(
  name: 'Karachi',
  countryCode: 'PK',
  countryName: 'Pakistan',
  state: 'Sindh',
  lat: 24.8607,
  lng: 67.0011,
  timeZone: 'Asia/Karachi',
);

void main() {
  test('builds a PDF for a month', () async {
    final bytes = await buildTimetablePdf(
        karachi, 2026, 12, const PrayerSettings(),
        today: DateTime(2026, 12, 6));
    expect(bytes.length, greaterThan(1000));
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });

  test('handles non-Latin-1 city names and 24-hour times', () async {
    const lodz = City(
      name: 'Łódź',
      countryCode: 'PL',
      countryName: 'Poland',
      state: 'Łódź Voivodeship',
      lat: 51.7592,
      lng: 19.4560,
      timeZone: 'Europe/Warsaw',
    );
    final bytes = await buildTimetablePdf(
        lodz, 2027, 2, const PrayerSettings(hanafiAsr: false),
        use24h: true);
    expect(ascii.decode(bytes.sublist(0, 4)), '%PDF');
  });

  test('pdfSafeText and filename', () {
    expect(pdfSafeText('Łódź – İstanbul “x”'), 'Lódz - Istanbul "x"');
    expect(pdfSafeText('Zürich'), 'Zürich');
    expect(pdfSafeText('東京'), '??');
    expect(timetablePdfFilename(karachi, 2026, 3),
        'prayer-times-karachi-2026-03.pdf');
    const sp = City(
        name: 'São Paulo',
        countryCode: 'BR',
        countryName: 'Brazil',
        state: '',
        lat: 0,
        lng: 0,
        timeZone: 'UTC');
    expect(timetablePdfFilename(sp, 2026, 12),
        'prayer-times-sao-paulo-2026-12.pdf');
  });
}
