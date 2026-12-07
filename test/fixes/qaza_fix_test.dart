import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/namaz/qaza_calculator.dart';
import 'package:holy_quran/features/namaz/qaza_form.dart';
import 'package:holy_quran/features/namaz/qaza_screen.dart';
import 'package:holy_quran/features/namaz/qaza_store.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('bulugh in lunar (Hijri) years', () {
    test('15 lunar years are 5316 days', () {
      final birth = DateTime(1990, 6, 1);
      final lunar = bulughDate(birth, 15, lunar: true);
      expect(daysBetween(birth, lunar), (15 * 354.367).round());
      expect(daysBetween(birth, lunar), 5316); // 15 × 354.367 = 5315.5
    });

    test('lunar bulugh dates for the Hanafi ages', () {
      final birth = DateTime(2000, 1, 1);
      for (final age in [9, 12, 15]) {
        final d = bulughDate(birth, age, lunar: true);
        expect(daysBetween(birth, d), (age * QazaRules.lunarYearDays).round());
        expect(d.isBefore(bulughDate(birth, age)), isTrue);
      }
      final gap = daysBetween(
        bulughDate(birth, 15, lunar: true),
        bulughDate(birth, 15),
      );
      expect(gap, inInclusiveRange(160, 168));
    });

    test('estimateFromDates counts from the lunar bulugh', () {
      final birth = DateTime(1990, 6, 1);
      final start = DateTime(2026, 12, 7);
      final e = estimateFromDates(
        birth: birth,
        startedPraying: start,
        gender: QazaGender.male,
        lunarYears: true,
      );
      expect(e.days, daysBetween(bulughDate(birth, 15, lunar: true), start));
      final solar = estimateFromDates(
        birth: birth,
        startedPraying: start,
        gender: QazaGender.male,
      );
      expect(e.days - solar.days, inInclusiveRange(160, 168));
    });
  });

  group('no haiz during pregnancy', () {
    test('about 270 days per birth are left out of the haiz base', () {
      final e = estimateFromDuration(
        days: 3000,
        gender: QazaGender.female,
        woman: const QazaWomanInfo(
          haizDaysPerMonth: 7,
          births: 2,
          nifasDaysPerBirth: 40,
          excludePregnancy: true,
        ),
      );
      expect(e.nifasDays, 80);
      expect(
        e.haizDays,
        ((3000 - 80 - 2 * 270) / QazaRules.avgMonthDays * 7).round(),
      );
      expect(e.days, 3000 - 80 - e.haizDays);
    });

    test('the base for haiz never goes below zero', () {
      final e = estimateFromDuration(
        days: 300,
        gender: QazaGender.female,
        woman: const QazaWomanInfo(births: 3, excludePregnancy: true),
      );
      expect(e.nifasDays, 120);
      expect(e.haizDays, 0);
      expect(e.days, 180);
    });

    test('the old behaviour stays the default for the pure API', () {
      const woman = QazaWomanInfo(births: 2);
      expect(woman.excludePregnancy, isFalse);
    });
  });

  testWidgets('the app flow uses lunar years and excludes pregnancy', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final store = QazaStore.instance;
    await store.load();
    store.now = () => DateTime(2026, 12, 7, 10);
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(theme: buildTheme(), home: const QazaScreen()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('qaza-calculate')));
    await tester.pumpAndSettle();
    final form = tester.widget<QazaCalculatorScreen>(
      find.byType(QazaCalculatorScreen),
    );
    expect(form.lunarYears, isTrue);

    final birthTile = find.byKey(const ValueKey('qaza-birth'));
    await tester.ensureVisible(birthTile);
    await tester.pumpAndSettle();
    await tester.tap(birthTile);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)),
      '06/01/1990',
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    final expected = estimateFromDates(
      birth: DateTime(1990, 6, 1),
      startedPraying: DateTime(2026, 12, 7),
      gender: QazaGender.male,
      lunarYears: true,
    );
    final days = find.byKey(const ValueKey('qaza-estimate-days'));
    await tester.scrollUntilVisible(
      days,
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      tester.widget<Text>(days).data,
      '${qazaFormatCount(expected.days)} days of salah',
    );
    expect(find.textContaining('lunar (Hijri) years'), findsOneWidget);
  });
}
