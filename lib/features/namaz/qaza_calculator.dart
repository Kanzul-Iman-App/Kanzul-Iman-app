/// Qaza Umri (lifetime missed prayers) estimate, following the Hanafi way.
///
/// Pure Dart: no Flutter, no storage. The screen in `qaza_form.dart` collects
/// the inputs and `QazaStore` keeps the resulting plan.
///
/// Rules used:
/// * Salah becomes fard at bulugh (adulthood). If the signs of bulugh are not
///   known, the Hanafi maximum age of 15 is used for both boys and girls.
///   With known signs it can be as early as 12 for boys and 9 for girls; the
///   user picks the age. These ages are lunar (Hijri) years of about
///   354.367 days each: pass `lunarYears: true` (the app does). The default
///   `false` counts solar years and is kept for older callers.
/// * Each missed day owes six prayers: the five fard (Fajr, Zuhr, Asr,
///   Maghrib, Isha) plus Witr, which is wajib.
/// * A woman owes no salah during haiz (menstruation, 3 to 10 days a month)
///   or nifas (bleeding after childbirth, at most 40 days), so those days are
///   taken out. Bleeding during pregnancy is istihada, not haiz, so with
///   [QazaWomanInfo.excludePregnancy] about 270 days per birth are not
///   counted for haiz (the app turns this on). Missed fasts are still owed after haiz, so fasts are not
///   reduced.
///
/// This is an estimate only. The screen advises asking a scholar.
library;

/// The six prayers a Hanafi makes up for each missed day.
enum QazaPrayer {
  fajr('Fajr', 'فجر'),
  zuhr('Zuhr', 'ظہر'),
  asr('Asr', 'عصر'),
  maghrib('Maghrib', 'مغرب'),
  isha('Isha', 'عشاء'),
  witr('Witr', 'وتر');

  final String nameEn;
  final String nameAr;
  const QazaPrayer(this.nameEn, this.nameAr);
}

enum QazaGender { male, female }

/// Bounds and defaults used by the calculator and its form.
class QazaRules {
  QazaRules._();

  /// Hanafi maximum age of bulugh when no sign has appeared.
  static const maxBulughAge = 15;
  static const minBulughAgeMale = 12;
  static const minBulughAgeFemale = 9;

  static const minHaizDays = 3;
  static const maxHaizDays = 10;
  static const defaultHaizDays = 7;

  static const maxNifasDays = 40;

  /// Days of pregnancy per birth, during which there is no haiz.
  static const pregnancyDays = 270;

  /// Mean lunar (Hijri) year: 12 × 29.530589 days.
  static const lunarYearDays = 354.367;

  /// Days counted for one missed Ramadan.
  static const daysPerRamadan = 30;

  /// Average Gregorian month (365.2425 / 12), used to spread haiz over time.
  static const avgMonthDays = 30.436875;

  /// Average Gregorian year, used for "years missed" in direct entry.
  static const avgYearDays = 365.2425;

  /// Days counted for one month in direct entry.
  static const monthDays = 30;

  static int minBulughAge(QazaGender g) =>
      g == QazaGender.male ? minBulughAgeMale : minBulughAgeFemale;
}

/// The result: days of salah owed, the count per prayer, and fasts owed.
class QazaEstimate {
  /// Days of salah owed, after haiz and nifas are taken out.
  final int days;

  /// Ramadan fasts owed.
  final int fasts;

  /// Calendar days in the missed period, before haiz and nifas.
  final int periodDays;

  /// Days taken out for haiz and for nifas (zero for men).
  final int haizDays, nifasDays;

  const QazaEstimate({
    required this.days,
    this.fasts = 0,
    int? periodDays,
    this.haizDays = 0,
    this.nifasDays = 0,
  }) : periodDays = periodDays ?? days;

  static const zero = QazaEstimate(days: 0);

  /// One of each of the six prayers is owed for every day.
  int count(QazaPrayer p) => days;

  Map<QazaPrayer, int> get counts => {
    for (final p in QazaPrayer.values) p: days,
  };

  int get totalPrayers => days * QazaPrayer.values.length;

  @override
  String toString() =>
      'QazaEstimate(days: $days, fasts: $fasts, period: $periodDays, '
      'haiz: $haizDays, nifas: $nifasDays)';
}

/// Inputs shared by both methods for a woman: haiz and nifas.
class QazaWomanInfo {
  /// Usual days of haiz per month, 3..10 (clamped).
  final int haizDaysPerMonth;

  /// Number of childbirths within the missed period.
  final int births;

  /// Days of nifas per birth, 0..40 (clamped).
  final int nifasDaysPerBirth;

  /// Leave about [QazaRules.pregnancyDays] per birth out of the time haiz is
  /// spread over: bleeding in pregnancy is istihada. Defaults to `false` for
  /// older callers; the app passes `true`.
  final bool excludePregnancy;

  const QazaWomanInfo({
    this.haizDaysPerMonth = QazaRules.defaultHaizDays,
    this.births = 0,
    this.nifasDaysPerBirth = QazaRules.maxNifasDays,
    this.excludePregnancy = false,
  });
}

/// Fasts owed: an exact count wins over "Ramadans missed × 30".
int estimateFasts({int ramadansMissed = 0, int? fastsMissed}) {
  if (fastsMissed != null) return fastsMissed < 0 ? 0 : fastsMissed;
  return ramadansMissed <= 0 ? 0 : ramadansMissed * QazaRules.daysPerRamadan;
}

/// Calendar days from [from] up to (not including) [to], by date only.
/// Uses UTC dates, so leap days count and daylight saving does not.
int daysBetween(DateTime from, DateTime to) {
  final a = DateTime.utc(from.year, from.month, from.day);
  final b = DateTime.utc(to.year, to.month, to.day);
  return b.difference(a).inDays;
}

/// The date bulugh is reached: [birth] plus [age] years.
///
/// With [lunar] the years are lunar (Hijri) years of
/// [QazaRules.lunarYearDays] days, as the Hanafi ages are; 15 lunar years are
/// about 164 days fewer than 15 solar years. Without it (the default, kept for
/// older callers) solar years are added and a 29 February birthday falls on
/// 1 March in a common year.
DateTime bulughDate(DateTime birth, int age, {bool lunar = false}) {
  if (!lunar) return DateTime(birth.year + age, birth.month, birth.day);
  final days = (age * QazaRules.lunarYearDays).round();
  return DateTime(birth.year, birth.month, birth.day + days);
}

/// Takes haiz and nifas out of [periodDays] for a woman. Never negative.
QazaEstimate _finish(
  int periodDays,
  QazaGender gender,
  QazaWomanInfo woman,
  int fasts,
) {
  if (periodDays <= 0) {
    return QazaEstimate(days: 0, fasts: fasts, periodDays: 0);
  }
  var haiz = 0, nifas = 0;
  if (gender == QazaGender.female) {
    final perMonth = woman.haizDaysPerMonth.clamp(
      QazaRules.minHaizDays,
      QazaRules.maxHaizDays,
    );
    final perBirth = woman.nifasDaysPerBirth.clamp(0, QazaRules.maxNifasDays);
    final births = woman.births < 0 ? 0 : woman.births;
    nifas = births * perBirth;
    if (nifas > periodDays) nifas = periodDays;
    // Haiz does not occur during nifas, nor during pregnancy (bleeding then
    // is istihada), so spread it over the rest.
    var base = periodDays - nifas;
    if (woman.excludePregnancy) base -= births * QazaRules.pregnancyDays;
    if (base < 0) base = 0;
    haiz = (base / QazaRules.avgMonthDays * perMonth).round();
    if (haiz + nifas > periodDays) haiz = periodDays - nifas;
  }
  return QazaEstimate(
    days: periodDays - haiz - nifas,
    fasts: fasts,
    periodDays: periodDays,
    haizDays: haiz,
    nifasDays: nifas,
  );
}

/// Method (a): from the date of birth.
///
/// Prayers are owed from the day bulugh was reached ([birth] + [bulughAge]
/// years, lunar when [lunarYears]) up to, not including, [startedPraying]:
/// the day regular prayer began (today, if not yet). Starting before bulugh
/// gives zero.
QazaEstimate estimateFromDates({
  required DateTime birth,
  required DateTime startedPraying,
  required QazaGender gender,
  int bulughAge = QazaRules.maxBulughAge,
  QazaWomanInfo woman = const QazaWomanInfo(),
  int fasts = 0,
  bool lunarYears = false,
}) {
  final age = bulughAge.clamp(
    QazaRules.minBulughAge(gender),
    QazaRules.maxBulughAge,
  );
  final period = daysBetween(
    bulughDate(birth, age, lunar: lunarYears),
    startedPraying,
  );
  return _finish(period, gender, woman, fasts);
}

/// Method (b): the time missed entered directly. A year counts 365.2425
/// days (so leap days are included on average) and a month 30 days.
QazaEstimate estimateFromDuration({
  int years = 0,
  int months = 0,
  int days = 0,
  QazaGender gender = QazaGender.male,
  QazaWomanInfo woman = const QazaWomanInfo(),
  int fasts = 0,
}) {
  final y = years < 0 ? 0 : years;
  final m = months < 0 ? 0 : months;
  final d = days < 0 ? 0 : days;
  final period =
      (y * QazaRules.avgYearDays).round() + m * QazaRules.monthDays + d;
  return _finish(period, gender, woman, fasts);
}
