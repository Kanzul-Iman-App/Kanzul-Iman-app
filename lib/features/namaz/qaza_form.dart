import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'qaza_calculator.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String qazaFormatDate(DateTime d) =>
    '${d.day} ${_months[d.month - 1]} ${d.year}';

/// 12345 -> "12,345".
String qazaFormatCount(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

int? _parse(TextEditingController c) => int.tryParse(c.text.trim());

/// A white card with a heading, used by the Qaza forms and screen.
class QazaCard extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  const QazaCard({super.key, this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(3),
          side: const BorderSide(color: AppColors.tileBorder),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (title != null) ...[
                Text(
                  title!,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
              ],
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

const _hint = TextStyle(color: Colors.black54, fontSize: 13);

Widget _numberField(
  String key,
  TextEditingController c,
  String label, {
  String? helper,
  ValueChanged<String>? onChanged,
}) => TextField(
  key: ValueKey(key),
  controller: c,
  keyboardType: TextInputType.number,
  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
  onChanged: onChanged,
  decoration: InputDecoration(
    labelText: label,
    helperText: helper,
    isDense: true,
  ),
);

/// The Qaza Umri calculator. Pops with a [QazaEstimate] when saved.
class QazaCalculatorScreen extends StatefulWidget {
  /// Today; replaceable in tests.
  final DateTime? today;
  /// Count the bulugh age in lunar (Hijri) years, as Hanafi fiqh does. The
  /// app's Qaza screen passes `true`; the default is kept for older callers.
  final bool lunarYears;

  const QazaCalculatorScreen({super.key, this.today, this.lunarYears = false});

  @override
  State<QazaCalculatorScreen> createState() => _QazaCalculatorScreenState();
}

class _QazaCalculatorScreenState extends State<QazaCalculatorScreen> {
  late final DateTime today = () {
    final t = widget.today ?? DateTime.now();
    return DateTime(t.year, t.month, t.day);
  }();

  bool byDates = true;
  DateTime? birth;
  late DateTime started = today;
  QazaGender gender = QazaGender.male;
  int bulughAge = QazaRules.maxBulughAge;
  int haiz = QazaRules.defaultHaizDays;

  final births = TextEditingController();
  final nifas = TextEditingController(text: '${QazaRules.maxNifasDays}');
  final years = TextEditingController();
  final months = TextEditingController();
  final days = TextEditingController();
  final ramadans = TextEditingController();
  final fastsExact = TextEditingController();

  @override
  void dispose() {
    for (final c in [
      births,
      nifas,
      years,
      months,
      days,
      ramadans,
      fastsExact,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  QazaEstimate? get estimate {
    final woman = QazaWomanInfo(
      haizDaysPerMonth: haiz,
      births: _parse(births) ?? 0,
      nifasDaysPerBirth: _parse(nifas) ?? QazaRules.maxNifasDays,
      excludePregnancy: true,
    );
    final fasts = estimateFasts(
      ramadansMissed: _parse(ramadans) ?? 0,
      fastsMissed: _parse(fastsExact),
    );
    if (byDates) {
      final b = birth;
      if (b == null) return null;
      return estimateFromDates(
        birth: b,
        startedPraying: started,
        gender: gender,
        bulughAge: bulughAge,
        woman: woman,
        fasts: fasts,
        lunarYears: widget.lunarYears,
      );
    }
    return estimateFromDuration(
      years: _parse(years) ?? 0,
      months: _parse(months) ?? 0,
      days: _parse(days) ?? 0,
      gender: gender,
      woman: woman,
      fasts: fasts,
    );
  }

  Future<void> _pickBirth() async {
    final d = await showDatePicker(
      context: context,
      initialDate: birth ?? DateTime(today.year - 25, 1, 1),
      firstDate: DateTime(1900),
      lastDate: today,
      helpText: 'Date of birth',
    );
    if (d == null) return;
    setState(() {
      birth = d;
      if (started.isBefore(d)) started = today;
    });
  }

  Future<void> _pickStarted() async {
    final d = await showDatePicker(
      context: context,
      initialDate: started,
      firstDate: birth ?? DateTime(1900),
      lastDate: today,
      helpText: 'Started praying regularly',
    );
    if (d != null) setState(() => started = d);
  }

  Widget _chips<T>(
    List<(T, String)> options,
    T value,
    ValueChanged<T> onPick, {
    String keyPrefix = '',
  }) => Wrap(
    spacing: 8,
    children: [
      for (final (v, label) in options)
        ChoiceChip(
          key: ValueKey('$keyPrefix$v'),
          label: Text(label),
          selected: v == value,
          selectedColor: AppColors.light,
          onSelected: (_) => setState(() => onPick(v)),
        ),
    ],
  );

  Widget _dateTile(
    String key,
    String title,
    String value,
    VoidCallback onTap,
  ) => ListTile(
    key: ValueKey(key),
    contentPadding: EdgeInsets.zero,
    dense: true,
    title: Text(title),
    subtitle: Text(
      value,
      style: const TextStyle(
        color: AppColors.primaryDark,
        fontWeight: FontWeight.w600,
      ),
    ),
    trailing: const Icon(Icons.edit_calendar, color: AppColors.primary),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context) {
    final female = gender == QazaGender.female;
    final minAge = QazaRules.minBulughAge(gender);
    if (bulughAge < minAge) bulughAge = minAge;
    final e = estimate;
    void changed(String _) => setState(() {});

    return FramedScaffold(
      title: 'Qaza calculator',
      showBanner: false,
      child: ListView(
        padding: const EdgeInsets.all(4),
        children: [
          QazaCard(
            title: 'Method',
            children: [
              _chips(
                [(true, 'From dates'), (false, 'Enter time missed')],
                byDates,
                (v) => byDates = v,
                keyPrefix: 'qaza-method-',
              ),
            ],
          ),
          QazaCard(
            title: 'Gender',
            children: [
              _chips(
                [(QazaGender.male, 'Male'), (QazaGender.female, 'Female')],
                gender,
                (v) => gender = v,
                keyPrefix: 'qaza-gender-',
              ),
            ],
          ),
          if (byDates)
            QazaCard(
              title: 'Dates',
              children: [
                _dateTile(
                  'qaza-birth',
                  'Date of birth',
                  birth == null ? 'Tap to choose' : qazaFormatDate(birth!),
                  _pickBirth,
                ),
                Row(
                  children: [
                    const Expanded(child: Text('Age of bulugh (adulthood)')),
                    DropdownButton<int>(
                      key: const ValueKey('qaza-bulugh'),
                      value: bulughAge,
                      items: [
                        for (var a = minAge; a <= QazaRules.maxBulughAge; a++)
                          DropdownMenuItem(value: a, child: Text('$a years')),
                      ],
                      onChanged: (v) =>
                          setState(() => bulughAge = v ?? bulughAge),
                    ),
                  ],
                ),
                Text(
                  'Salah becomes fard at bulugh. If you do not know when the signs '
                  'of adulthood appeared, the Hanafi maximum of 15 '
                  '${widget.lunarYears ? 'lunar (Hijri) ' : ''}years is used. '
                  'With known signs it can be earlier: from 12 for boys, from 9 '
                  'for girls.',
                  style: _hint,
                ),
                const SizedBox(height: 4),
                _dateTile(
                  'qaza-started',
                  'Started praying regularly',
                  started == today
                      ? 'Today (not yet regular)'
                      : qazaFormatDate(started),
                  _pickStarted,
                ),
              ],
            )
          else
            QazaCard(
              title: 'Time missed',
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _numberField(
                        'qaza-years',
                        years,
                        'Years',
                        onChanged: changed,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _numberField(
                        'qaza-months',
                        months,
                        'Months',
                        onChanged: changed,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _numberField(
                        'qaza-days',
                        days,
                        'Days',
                        onChanged: changed,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Count only the time after bulugh (adulthood).',
                  style: _hint,
                ),
              ],
            ),
          if (female)
            QazaCard(
              title: 'Haiz and nifas',
              children: [
                const Text(
                  'No salah is owed during haiz or nifas, so those days are taken '
                  'out. (Missed fasts are still owed.)',
                  style: _hint,
                ),
                Row(
                  children: [
                    const Expanded(child: Text('Usual haiz days per month')),
                    DropdownButton<int>(
                      key: const ValueKey('qaza-haiz'),
                      value: haiz,
                      items: [
                        for (
                          var d = QazaRules.minHaizDays;
                          d <= QazaRules.maxHaizDays;
                          d++
                        )
                          DropdownMenuItem(value: d, child: Text('$d days')),
                      ],
                      onChanged: (v) => setState(() => haiz = v ?? haiz),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: _numberField(
                        'qaza-births',
                        births,
                        'Childbirths in that time',
                        onChanged: changed,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _numberField(
                        'qaza-nifas',
                        nifas,
                        'Nifas days each',
                        helper: 'Up to 40',
                        onChanged: changed,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          QazaCard(
            title: 'Ramadan fasts (optional)',
            children: [
              Row(
                children: [
                  Expanded(
                    child: _numberField(
                      'qaza-ramadans',
                      ramadans,
                      'Ramadans missed',
                      helper: '30 fasts each',
                      onChanged: changed,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _numberField(
                      'qaza-fasts',
                      fastsExact,
                      'Or exact fasts',
                      helper: 'Used if filled',
                      onChanged: changed,
                    ),
                  ),
                ],
              ),
            ],
          ),
          QazaCard(
            title: 'Estimate',
            children: [
              if (e == null)
                const Text(
                  'Choose your date of birth to see the estimate.',
                  style: _hint,
                )
              else ...[
                Text(
                  '${qazaFormatCount(e.days)} days of salah',
                  key: const ValueKey('qaza-estimate-days'),
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (e.haizDays + e.nifasDays > 0)
                  Text(
                    '${qazaFormatCount(e.periodDays)} days, less '
                    '${qazaFormatCount(e.haizDays)} haiz and '
                    '${qazaFormatCount(e.nifasDays)} nifas days',
                    style: _hint,
                  ),
                const SizedBox(height: 4),
                Text(
                  '${qazaFormatCount(e.days)} each of Fajr, Zuhr, Asr, Maghrib, '
                  'Isha and Witr (${qazaFormatCount(e.totalPrayers)} prayers)',
                ),
                Text(
                  '${qazaFormatCount(e.fasts)} fasts',
                  key: const ValueKey('qaza-estimate-fasts'),
                ),
                const SizedBox(height: 4),
                const Text(
                  'This is an estimate. If unsure, count more rather than less. '
                  'Ask a scholar for your specific case.',
                  style: _hint,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    key: const ValueKey('qaza-save'),
                    onPressed: e.days == 0 && e.fasts == 0
                        ? null
                        : () => Navigator.of(context).pop(e),
                    child: const Text('SAVE AS MY PLAN'),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Counts entered by hand (or edited). Pops with a [QazaManualPlan].
class QazaManualPlan {
  final Map<QazaPrayer, int> counts;
  final int fasts;
  const QazaManualPlan(this.counts, this.fasts);
}

class QazaEditScreen extends StatefulWidget {
  final Map<QazaPrayer, int> counts;
  final int fasts;
  final String title;
  const QazaEditScreen({
    super.key,
    this.counts = const {},
    this.fasts = 0,
    this.title = 'Qaza counts',
  });

  @override
  State<QazaEditScreen> createState() => _QazaEditScreenState();
}

class _QazaEditScreenState extends State<QazaEditScreen> {
  late final ctl = {
    for (final p in QazaPrayer.values)
      p: TextEditingController(text: '${widget.counts[p] ?? 0}'),
  };
  late final fasts = TextEditingController(text: '${widget.fasts}');
  final all = TextEditingController();

  @override
  void dispose() {
    for (final c in [...ctl.values, fasts, all]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    Navigator.of(context).pop(
      QazaManualPlan({
        for (final p in QazaPrayer.values) p: _parse(ctl[p]!) ?? 0,
      }, _parse(fasts) ?? 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FramedScaffold(
      title: widget.title,
      showBanner: false,
      child: ListView(
        padding: const EdgeInsets.all(4),
        children: [
          QazaCard(
            title: 'Same number for all six',
            children: [
              Row(
                children: [
                  Expanded(
                    child: _numberField(
                      'qaza-edit-all',
                      all,
                      'Prayers of each',
                    ),
                  ),
                  const SizedBox(width: 10),
                  TextButton(
                    key: const ValueKey('qaza-edit-apply'),
                    onPressed: () {
                      final n = _parse(all);
                      if (n == null) return;
                      for (final c in ctl.values) {
                        c.text = '$n';
                      }
                    },
                    child: const Text('APPLY'),
                  ),
                ],
              ),
            ],
          ),
          QazaCard(
            title: 'Prayers owed',
            children: [
              for (final p in QazaPrayer.values)
                _numberField(
                  'qaza-edit-${p.name}',
                  ctl[p]!,
                  p == QazaPrayer.witr ? 'Witr (wajib)' : p.nameEn,
                ),
            ],
          ),
          QazaCard(
            title: 'Fasts owed',
            children: [_numberField('qaza-edit-fasts', fasts, 'Ramadan fasts')],
          ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              key: const ValueKey('qaza-edit-save'),
              onPressed: _save,
              child: const Text('SAVE'),
            ),
          ),
        ],
      ),
    );
  }
}
