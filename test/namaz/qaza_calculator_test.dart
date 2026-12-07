import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/namaz/qaza_calculator.dart';

void main() {
  group('estimateFromDates', () {
    test('counts days from bulugh (15) to the start of regular prayer', () {
      final e = estimateFromDates(
        birth: DateTime(1990, 6, 1),
        startedPraying: DateTime(2006, 6, 1),
        gender: QazaGender.male,
      );
      // 2005-06-01 .. 2006-06-01: one common year.
      expect(e.days, 365);
      expect(e.periodDays, 365);
      for (final p in QazaPrayer.values) {
        expect(e.count(p), 365);
      }
      expect(e.counts.length, 6);
      expect(e.totalPrayers, 365 * 6);
      expect(e.fasts, 0);
    });

    test('starting before bulugh gives zero', () {
      final e = estimateFromDates(
        birth: DateTime(2000, 1, 1),
        startedPraying: DateTime(2013, 1, 1),
        gender: QazaGender.male,
      );
      expect(e.days, 0);
      expect(e.totalPrayers, 0);
      // Exactly at bulugh is zero too.
      expect(
        estimateFromDates(
          birth: DateTime(2000, 1, 1),
          startedPraying: DateTime(2015, 1, 1),
          gender: QazaGender.female,
        ).days,
        0,
      );
    });

    test('leap years are counted', () {
      // Bulugh at 12 on 2000-03-01; four years to 2004-03-01 include 29 Feb 2004.
      final e = estimateFromDates(
        birth: DateTime(1988, 3, 1),
        startedPraying: DateTime(2004, 3, 1),
        gender: QazaGender.male,
        bulughAge: 12,
      );
      expect(e.days, 1461);
    });

    test('29 February birthday reaches bulugh on 1 March of a common year', () {
      expect(bulughDate(DateTime(2004, 2, 29), 15), DateTime(2019, 3, 1));
    });

    test('bulugh age is clamped to the Hanafi range', () {
      final birth = DateTime(2000, 1, 1);
      final start = DateTime(2020, 1, 1);
      final boy7 = estimateFromDates(
        birth: birth,
        startedPraying: start,
        gender: QazaGender.male,
        bulughAge: 7,
      );
      final boy12 = estimateFromDates(
        birth: birth,
        startedPraying: start,
        gender: QazaGender.male,
        bulughAge: 12,
      );
      expect(boy7.days, boy12.days);
      final over = estimateFromDates(
        birth: birth,
        startedPraying: start,
        gender: QazaGender.male,
        bulughAge: 20,
      );
      final fifteen = estimateFromDates(
        birth: birth,
        startedPraying: start,
        gender: QazaGender.male,
      );
      expect(over.days, fifteen.days);
      // Girls may go down to 9.
      final girl9 = estimateFromDates(
        birth: birth,
        startedPraying: DateTime(2010, 1, 1),
        gender: QazaGender.female,
        bulughAge: 9,
        woman: const QazaWomanInfo(haizDaysPerMonth: 3),
      );
      expect(girl9.periodDays, 365);
    });

    test('haiz is taken out for women', () {
      final e = estimateFromDates(
        birth: DateTime(1990, 1, 1),
        startedPraying: DateTime(2015, 1, 1),
        gender: QazaGender.female,
      );
      // Ten years (two leap days) with 7 days a month: about 840 haiz days.
      expect(e.periodDays, 3652);
      expect(e.haizDays, (3652 / QazaRules.avgMonthDays * 7).round());
      expect(e.days, e.periodDays - e.haizDays);
      expect(e.nifasDays, 0);
    });

    test('haiz days per month are clamped to 3..10', () {
      DateTime b() => DateTime(1990, 1, 1);
      QazaEstimate est(int h) => estimateFromDates(
        birth: b(),
        startedPraying: DateTime(2010, 1, 1),
        gender: QazaGender.female,
        woman: QazaWomanInfo(haizDaysPerMonth: h),
      );
      expect(est(1).haizDays, est(3).haizDays);
      expect(est(30).haizDays, est(10).haizDays);
    });

    test('men have no haiz or nifas taken out', () {
      final e = estimateFromDates(
        birth: DateTime(1990, 1, 1),
        startedPraying: DateTime(2015, 1, 1),
        gender: QazaGender.male,
        woman: const QazaWomanInfo(births: 3),
      );
      expect(e.days, e.periodDays);
    });
  });

  group('estimateFromDuration', () {
    test('years, months and days', () {
      expect(estimateFromDuration(years: 1).days, 365);
      expect(estimateFromDuration(years: 4).days, 1461);
      expect(estimateFromDuration(months: 2, days: 5).days, 65);
      expect(estimateFromDuration().days, 0);
      expect(estimateFromDuration(years: -3, days: -1).days, 0);
    });

    test('nifas is taken out per birth, at most 40 days each', () {
      final e = estimateFromDuration(
        days: 1000,
        gender: QazaGender.female,
        woman: const QazaWomanInfo(
          haizDaysPerMonth: 3,
          births: 2,
          nifasDaysPerBirth: 60,
        ),
      );
      expect(e.nifasDays, 80);
      expect(e.haizDays, ((1000 - 80) / QazaRules.avgMonthDays * 3).round());
      expect(e.days, 1000 - 80 - e.haizDays);
    });

    test('haiz and nifas never make the count negative', () {
      final e = estimateFromDuration(
        days: 30,
        gender: QazaGender.female,
        woman: const QazaWomanInfo(births: 5, nifasDaysPerBirth: 40),
      );
      expect(e.days, 0);
      expect(e.nifasDays, 30);
      expect(e.haizDays, 0);

      final small = estimateFromDuration(
        days: 1,
        gender: QazaGender.female,
        woman: const QazaWomanInfo(haizDaysPerMonth: 10, births: -2),
      );
      expect(small.days, greaterThanOrEqualTo(0));
      expect(small.haizDays + small.nifasDays, lessThanOrEqualTo(1));
    });
  });

  group('fasts', () {
    test('Ramadans × 30, or an exact count', () {
      expect(estimateFasts(), 0);
      expect(estimateFasts(ramadansMissed: 3), 90);
      expect(estimateFasts(ramadansMissed: 3, fastsMissed: 45), 45);
      expect(estimateFasts(ramadansMissed: -2), 0);
      expect(estimateFasts(fastsMissed: -5), 0);
    });

    test('fasts are not reduced for haiz', () {
      final e = estimateFromDuration(
        years: 2,
        gender: QazaGender.female,
        fasts: estimateFasts(ramadansMissed: 2),
      );
      expect(e.fasts, 60);
    });

    test('fasts are kept even when no prayers are owed', () {
      final e = estimateFromDates(
        birth: DateTime(2000, 1, 1),
        startedPraying: DateTime(2010, 1, 1),
        gender: QazaGender.male,
        fasts: 30,
      );
      expect(e.days, 0);
      expect(e.fasts, 30);
    });
  });

  test('daysBetween uses dates only', () {
    expect(daysBetween(DateTime(2024, 2, 28, 23), DateTime(2024, 3, 1, 1)), 2);
    expect(daysBetween(DateTime(2024, 3, 1), DateTime(2024, 2, 1)), -29);
  });
}
