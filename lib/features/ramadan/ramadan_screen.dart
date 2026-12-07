import 'dart:async';

import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../calendar/hijri_month.dart';
import '../prayer_times/city_db.dart';
import '../prayer_times/city_picker_screen.dart';
import '../prayer_times/prayer_store.dart';
import '../prayer_times/prayer_times_screen.dart'
    show approximateNote, clockText;
import 'ramadan_calc.dart';
import 'ramadan_store.dart';

const kRamadanNote =
    'Start of Ramadan follows the Umm al-Qura calendar with your Hijri '
    'adjustment; follow your local moon sighting.';

Color fastColor(FastStatus s) => switch (s) {
  FastStatus.none => Colors.white,
  FastStatus.fasted => const Color(0xFF2E7D32),
  FastStatus.missed => const Color(0xFFC62828),
  FastStatus.travel ||
  FastStatus.illness ||
  FastStatus.haiz => const Color(0xFFEF6C00),
  FastStatus.madeUp => const Color(0xFF00838F),
};

/// Ramadan mode: today's Sehri and Iftar with a countdown, the fasts and
/// Taraweeh of each night, and the qaza fasts still owed.
class RamadanScreen extends StatefulWidget {
  const RamadanScreen({super.key});

  @override
  State<RamadanScreen> createState() => _RamadanScreenState();
}

class _RamadanScreenState extends State<RamadanScreen> {
  final prayer = PrayerStore.instance;
  final store = RamadanStore.instance;
  Timer? _ticker;

  /// The Ramadan whose record is shown; null means the latest one.
  int? _year;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _chooseCity() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const CityPickerScreen()),
  );

  Future<void> _chooseFast(int year, int day) async {
    final cur = store.fast(year, day);
    final s = await showModalBottomSheet<FastStatus>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                'Fast of Ramadan $day, $year AH',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            for (final o in FastStatus.values)
              ListTile(
                leading: Icon(
                  o == cur
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: o == FastStatus.none ? Colors.grey : fastColor(o),
                ),
                title: Text(o.label),
                onTap: () => Navigator.pop(context, o),
              ),
          ],
        ),
      ),
    );
    if (s != null) store.setFast(year, day, s);
  }

  Future<void> _chooseRakats(int year, int night) async {
    final cur = store.taraweeh(year, night);
    final r = await showModalBottomSheet<int>(
      context: context,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text(
                'Taraweeh, night $night',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
            for (final o in kTaraweehRakats)
              ListTile(
                leading: Icon(
                  o == cur
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                ),
                title: Text(
                  o == 0
                      ? 'Not prayed'
                      : o == 20
                      ? '20 rakats (Hanafi sunnah)'
                      : '$o rakats',
                ),
                onTap: () => Navigator.pop(context, o),
              ),
          ],
        ),
      ),
    );
    if (r != null) store.setTaraweeh(year, night, r);
  }

  @override
  Widget build(BuildContext context) {
    return FramedScaffold(
      title: 'Ramadan',
      showBanner: false,
      child: ListenableBuilder(
        listenable: Listenable.merge([prayer, store]),
        builder: (context, _) => _body(context),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final city = prayer.city;
    final adjust = prayer.settings.hijriAdjust;
    final today = RamadanClock.today(city);
    final info = RamadanInfo.of(today, adjust: adjust);
    final children = <Widget>[
      city == null
          ? _NoCityCard(onChoose: _chooseCity)
          : _TimesCard(city: city, settings: prayer.settings),
      const SizedBox(height: 12),
    ];
    if (info == null) {
      children.add(
        const _Panel(
          child: Text('The Hijri date is outside the supported range.'),
        ),
      );
    } else {
      children.addAll(_record(context, info));
    }
    children.addAll([
      const SizedBox(height: 12),
      const Text(
        kRamadanNote,
        key: ValueKey('ramadan-note'),
        style: TextStyle(
          color: AppColors.primaryDark,
          fontSize: 13,
          fontStyle: FontStyle.italic,
        ),
      ),
      const SizedBox(height: 8),
    ]);
    return ListView(padding: EdgeInsets.zero, children: children);
  }

  List<Widget> _record(BuildContext context, RamadanInfo info) {
    final latest = info.lastRecordYear;
    final years = {
      latest,
      // On the eve the last Ramadan's record stays one tap away.
      if (info.isEve) latest - 1,
      ...store.years.where((y) => y <= latest),
    }.toList()
      ..sort((a, b) => b - a);
    final year = years.contains(_year) ? _year! : latest;
    int length;
    try {
      length = HijriMonths.daysIn(year, kRamadanMonth);
    } catch (_) {
      length = 30;
    }
    final todayDay = info.isRamadan && year == info.year ? info.day : 0;
    final stats = store.stats(year);

    final header = info.isRamadan
        ? 'Ramadan day ${info.day}'
        : info.daysUntil == 1
        ? 'Ramadan ${info.year} begins tomorrow (≈ ${shortDate(info.start)})'
        : 'Ramadan ${info.year} begins in ${info.daysUntil} days '
              '(≈ ${shortDate(info.start)})';

    return [
      _Panel(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              header,
              key: const ValueKey('ramadan-header'),
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 19,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              info.hijri.label,
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 13.5,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: Text(
              (info.isRamadan || info.isEve) && year == info.year
                  ? 'This Ramadan ($year AH)'
                  : 'Record of Ramadan $year AH',
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 16,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (years.length > 1)
            DropdownButton<int>(
              key: const ValueKey('ramadan-year'),
              value: year,
              items: [
                for (final y in years)
                  DropdownMenuItem(value: y, child: Text('$y AH')),
              ],
              onChanged: (y) => setState(() => _year = y),
            ),
        ],
      ),
      const SizedBox(height: 6),
      const _SectionTitle('Fasts (tap a day to mark it)'),
      _DayGrid(
        length: length,
        today: todayDay,
        cell: (d) {
          final s = store.fast(year, d);
          return _Cell(
            key: ValueKey('fast-$d'),
            number: d,
            label: s.short,
            color: fastColor(s),
            highlighted: d == todayDay,
            onTap: info.canMarkFast(year, d) ? () => _chooseFast(year, d) : null,
          );
        },
      ),
      const SizedBox(height: 12),
      const _SectionTitle('Taraweeh (tap to tick 20, hold for 8 or 12)'),
      _DayGrid(
        length: length,
        today: todayDay,
        cell: (n) {
          final r = store.taraweeh(year, n);
          return _Cell(
            key: ValueKey('taraweeh-$n'),
            number: n,
            label: r == 0 ? '' : '$r',
            color: r == 0 ? Colors.white : AppColors.primary,
            highlighted: n == todayDay,
            onTap: info.canMarkTaraweeh(year, n)
                ? () => store.toggleTaraweeh(year, n)
                : null,
            onLongPress: info.canMarkTaraweeh(year, n)
                ? () => _chooseRakats(year, n)
                : null,
          );
        },
      ),
      const SizedBox(height: 12),
      _Panel(
        child: Wrap(
          spacing: 16,
          runSpacing: 6,
          children: [
            _Stat(
              'Fasts kept',
              '${stats.kept}',
              textKey: const ValueKey('stat-kept'),
            ),
            _Stat(
              'Qaza owed',
              '${stats.owed}',
              textKey: const ValueKey('stat-owed'),
            ),
            _Stat(
              'Made up',
              '${stats.madeUp}',
              textKey: const ValueKey('stat-madeup'),
            ),
            _Stat(
              'Taraweeh nights',
              '${stats.taraweehNights}',
              textKey: const ValueKey('stat-taraweeh'),
            ),
          ],
        ),
      ),
    ];
  }
}

class _Panel extends StatelessWidget {
  final Widget child;
  const _Panel({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(3),
      border: Border.all(color: AppColors.tileBorder),
    ),
    child: child,
  );
}

class _NoCityCard extends StatelessWidget {
  final VoidCallback onChoose;
  const _NoCityCard({required this.onChoose});

  @override
  Widget build(BuildContext context) => _Panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choose your city to see Sehri and Iftar times.',
          style: TextStyle(color: AppColors.primaryDark, fontSize: 15),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: onChoose,
          icon: const Icon(Icons.location_city),
          label: const Text('Choose city'),
        ),
      ],
    ),
  );
}

class _TimesCard extends StatelessWidget {
  final City city;
  final PrayerSettings settings;
  const _TimesCard({required this.city, required this.settings});

  @override
  Widget build(BuildContext context) {
    final now = RamadanClock.nowIn(city);
    final FastTimes t;
    try {
      t = FastTimes.compute(city, settings, now);
    } catch (_) {
      return const _Panel(
        child: Text('Times cannot be calculated for this city.'),
      );
    }
    Widget time(String label, DateTime at) => Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 13.5,
            ),
          ),
          Text(
            clockText(context, at),
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 22,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    return _Panel(
      child: Column(
        children: [
          Text(
            city.label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.primaryDark, fontSize: 14),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              time('Sehri ends', t.today.sehriEnds),
              time('Iftar', t.today.iftar),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            t.countdown(now),
            key: const ValueKey('ramadan-countdown'),
            style: const TextStyle(
              color: AppColors.primary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (t.today.approximate)
            Text(
              approximateNote(t.today.approximateLatitude),
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 12,
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(color: AppColors.primaryDark, fontSize: 14),
    ),
  );
}

class _DayGrid extends StatelessWidget {
  final int length;
  final int today;
  final Widget Function(int day) cell;
  const _DayGrid({
    required this.length,
    required this.today,
    required this.cell,
  });

  @override
  Widget build(BuildContext context) => GridView.count(
    crossAxisCount: 6,
    shrinkWrap: true,
    physics: const NeverScrollableScrollPhysics(),
    padding: EdgeInsets.zero,
    mainAxisSpacing: 4,
    crossAxisSpacing: 4,
    childAspectRatio: 1,
    children: [for (var d = 1; d <= length; d++) cell(d)],
  );
}

class _Cell extends StatelessWidget {
  final int number;
  final String label;
  final Color color;
  final bool highlighted;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  const _Cell({
    super.key,
    required this.number,
    required this.label,
    required this.color,
    required this.highlighted,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final filled = color != Colors.white;
    final fg = filled ? Colors.white : AppColors.primaryDark;
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(3),
        side: BorderSide(
          color: highlighted ? Colors.amber.shade700 : AppColors.tileBorder,
          width: highlighted ? 2.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$number',
                style: TextStyle(
                  color: fg,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (label.isNotEmpty)
                FittedBox(
                  child: Text(label, style: TextStyle(color: fg, fontSize: 10)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  final Key? textKey;
  const _Stat(this.label, this.value, {this.textKey});

  @override
  Widget build(BuildContext context) => Text.rich(
    key: textKey,
    TextSpan(
      text: '$label: ',
      children: [
        TextSpan(
          text: value,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
    style: const TextStyle(color: AppColors.primaryDark, fontSize: 14.5),
  );
}
