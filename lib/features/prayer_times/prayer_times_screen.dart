import 'dart:async';

import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../namaz/namaz_tracker_screen.dart'
    show BlueListPanel, kMonthNames, kWeekdayShort;
import 'city_db.dart';
import 'city_picker_screen.dart';
import 'monthly_timetable_screen.dart';
import 'prayer_calc.dart';
import 'prayer_settings_screen.dart';
import 'prayer_store.dart';
import 'qibla_screen.dart';

const kWeekdayLong = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
  'Sunday',
];

/// Formats a prayer time in the device's 12/24-hour style.
String clockText(BuildContext context, DateTime t) =>
    formatClock(t, use24h: MediaQuery.alwaysUse24HourFormatOf(context));

/// The note shown when [DayTimes.approximate] (polar day or night).
/// [when] is e.g. 'today' or 'on this day'.
String approximateNote(double? latitude, {String when = 'today'}) {
  final lat = (latitude ?? PrayerCalc.approximationLatitude).abs().round();
  return 'Times estimated: the sun does not rise or set here $when; '
      'based on latitude $lat°';
}

/// A small italic note, e.g. [approximateNote].
class PrayerNote extends StatelessWidget {
  final String text;
  const PrayerNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline, size: 16, color: AppColors.primary),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              key: const ValueKey('prayer-approximate-note'),
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 12.5,
                fontStyle: FontStyle.italic,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Today's prayer times for the chosen city, with a countdown to the next.
class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  final store = PrayerStore.instance;

  /// The day shown; null means today (follows midnight automatically).
  DateTime? _day;
  Timer? _ticker;

  // Cache of the last calculation, so the 1-second ticks don't recompute.
  // DayTimes keeps the neighbouring days it computes for current()/next()
  // (e.g. tomorrow's Fajr after Isha), so they are cached along with it and
  // dropped when the city, settings or date change.
  DayTimes? _cached;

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

  DayTimes _timesFor(City city, DateTime day) {
    final c = _cached;
    if (c != null &&
        identical(c.city, city) &&
        c.date == day &&
        c.settings == store.settings) {
      return c;
    }
    return _cached = PrayerCalc.forDay(city, day, store.settings);
  }

  void _shift(City city, int days) {
    final d = _day ?? PrayerCalc.todayIn(city);
    setState(() => _day = DateTime(d.year, d.month, d.day + days));
  }

  Future<void> _pickDate(City city) async {
    final d = await showDatePicker(
      context: context,
      initialDate: _day ?? PrayerCalc.todayIn(city),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
    );
    if (d != null) setState(() => _day = DateTime(d.year, d.month, d.day));
  }

  void _openMonthly(City city) {
    final d = _day ?? PrayerCalc.todayIn(city);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MonthlyTimetableScreen(year: d.year, month: d.month),
      ),
    );
  }

  void _openSettings() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const PrayerSettingsScreen()),
  );

  void _changeCity() => Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => const CityPickerScreen()),
  );

  /// App bar buttons. HOOK: later phases add buttons here (e.g. Qibla);
  /// append to this list.
  List<Widget> _appBarActions(City? city) => [
    if (city != null)
      IconButton(
        tooltip: 'Monthly timetable',
        icon: const Icon(Icons.calendar_month),
        onPressed: () => _openMonthly(city),
      ),
    if (city != null)
      IconButton(
        tooltip: 'Qibla direction',
        icon: const Icon(Icons.explore),
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const QiblaScreen()),
        ),
      ),
    IconButton(
      tooltip: 'Settings',
      icon: const Icon(Icons.tune),
      onPressed: _openSettings,
    ),
    if (city != null)
      IconButton(
        tooltip: 'Change city',
        icon: const Icon(Icons.location_city),
        onPressed: _changeCity,
      ),
  ];

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final city = store.city;
        return FramedScaffold(
          title: 'Prayer Times',
          showBanner: false,
          actions: _appBarActions(city),
          child: city == null ? _empty() : _body(city),
        );
      },
    );
  }

  Widget _empty() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.mosque, size: 64, color: AppColors.primary),
            const SizedBox(height: 12),
            const Text(
              'Where are you?',
              style: TextStyle(
                color: AppColors.primaryDark,
                fontSize: 20,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Prayer times depend on your location. Use your phone\'s location '
              'or choose your city from the list.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.primaryDark, fontSize: 15),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.my_location),
                label: const Text('Use my location'),
                onPressed: () => useMyLocation(context),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppColors.primary,
                ),
                icon: const Icon(Icons.location_city),
                label: const Text('Choose city'),
                onPressed: _changeCity,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body(City city) {
    final now = PrayerCalc.nowIn(city);
    final today = DateTime(now.year, now.month, now.day);
    final day = _day ?? today;
    final isToday = day == today;

    DayTimes t;
    try {
      t = _timesFor(city, day);
    } catch (e) {
      return Center(
        child: Text(
          'Prayer times cannot be calculated for this place '
          'and date.\n($e)',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.primaryDark),
        ),
      );
    }
    PrayerSlot? current;
    if (isToday) {
      try {
        current = t.current(now);
      } catch (_) {
        current = null;
      }
    }
    final hijri = PrayerCalc.hijriString(
      day,
      adjust: store.settings.hijriAdjust,
    );

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _CityHeader(city: city, onTap: _changeCity),
        const SizedBox(height: 8),
        _DayBar(
          title: isToday ? 'Today' : kWeekdayLong[day.weekday - 1],
          date:
              '${isToday ? '${kWeekdayShort[day.weekday - 1]}, ' : ''}'
              '${day.day} ${kMonthNames[day.month - 1]} ${day.year}',
          hijri: hijri,
          onPrev: () => _shift(city, -1),
          onNext: () => _shift(city, 1),
          onTap: () => _pickDate(city),
        ),
        if (!isToday)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.today, size: 18),
              label: const Text('Today'),
              onPressed: () => setState(() => _day = null),
            ),
          ),
        const SizedBox(height: 8),
        if (isToday) ...[
          _NextCard(times: t, now: now),
          const SizedBox(height: 10),
        ],
        if (t.approximate) ...[
          PrayerNote(
            approximateNote(
              t.approximateLatitude,
              when: isToday ? 'today' : 'on this day',
            ),
          ),
          const SizedBox(height: 6),
        ],
        BlueListPanel(
          children: [
            for (final s in PrayerSlot.values)
              _TimeRow(
                slot: s,
                time: clockText(context, t.timeOf(s)),
                highlighted: s == current,
              ),
          ],
        ),
        const SizedBox(height: 12),
        _Extras(times: t),
        const SizedBox(height: 8),
        Text(
          '${store.settings.method.label} · '
          'Asr ${store.settings.hanafiAsr ? 'Hanafi' : 'Shafi\'i'}',
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: AppColors.primaryDark,
            fontSize: 12.5,
            fontStyle: FontStyle.italic,
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _CityHeader extends StatelessWidget {
  final City city;
  final VoidCallback onTap;
  const _CityHeader({required this.city, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            const Icon(Icons.place, color: AppColors.primary, size: 22),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                city.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.primaryDark,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            const Icon(
              Icons.edit_location_alt,
              color: AppColors.primary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}

class _DayBar extends StatelessWidget {
  final String title, date, hijri;
  final VoidCallback onPrev, onNext, onTap;
  const _DayBar({
    required this.title,
    required this.date,
    required this.hijri,
    required this.onPrev,
    required this.onNext,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      elevation: 2,
      borderRadius: BorderRadius.circular(3),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous day',
            onPressed: onPrev,
            icon: const Icon(Icons.chevron_left, color: Colors.white),
          ),
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      date,
                      style: const TextStyle(
                        color: AppColors.subtitle,
                        fontSize: 13.5,
                      ),
                    ),
                    if (hijri.isNotEmpty)
                      Text(
                        hijri,
                        style: const TextStyle(
                          color: AppColors.subtitle,
                          fontSize: 13.5,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next day',
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right, color: Colors.white),
          ),
        ],
      ),
    );
  }
}

class _NextCard extends StatelessWidget {
  final DayTimes times;
  final tz.TZDateTime now;
  const _NextCard({required this.times, required this.now});

  @override
  Widget build(BuildContext context) {
    final ({PrayerSlot slot, tz.TZDateTime time}) next;
    try {
      next = times.next(now);
    } catch (_) {
      return const SizedBox.shrink();
    }
    final left = next.time.difference(now);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.tileBorder),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  next.slot == PrayerSlot.sunrise ? 'Next' : 'Next prayer',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text.rich(
                  TextSpan(
                    text: next.slot.label,
                    children: [
                      TextSpan(
                        text: '  ${next.slot.labelUr}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'at ${clockText(context, next.time)}',
                  style: const TextStyle(
                    color: AppColors.primaryDark,
                    fontSize: 14.5,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                'in',
                style: TextStyle(color: AppColors.primaryDark, fontSize: 13.5),
              ),
              Text(
                formatCountdown(left),
                key: const ValueKey('prayer-countdown'),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  final PrayerSlot slot;
  final String time;
  final bool highlighted;
  const _TimeRow({
    required this.slot,
    required this.time,
    required this.highlighted,
  });

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      color: slot.isPrayer ? Colors.white : AppColors.subtitle,
      fontSize: 17,
      fontWeight: highlighted ? FontWeight.w700 : FontWeight.normal,
    );
    return Container(
      color: highlighted ? AppColors.fab : AppColors.primary,
      padding: const EdgeInsets.fromLTRB(10, 11, 12, 11),
      child: Row(
        children: [
          Flexible(
            child: Text(
              '${slot.label}  ${slot.labelUr}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          if (highlighted) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'Now',
                style: TextStyle(color: Colors.white, fontSize: 12),
              ),
            ),
          ],
          const Spacer(),
          const SizedBox(width: 8),
          Text(time, style: style),
        ],
      ),
    );
  }
}

class _Extras extends StatelessWidget {
  final DayTimes times;
  const _Extras({required this.times});

  @override
  Widget build(BuildContext context) {
    String c(DateTime t) => clockText(context, t);
    Widget row(String label, String value, {String? ur}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text.rich(
              TextSpan(
                text: label,
                children: [if (ur != null) TextSpan(text: '  $ur')],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 15,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
    Widget heading(String s) => Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Text(
        s,
        style: const TextStyle(
          color: AppColors.primary,
          fontSize: 13,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.tileBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('MORE TIMES'),
          row('Sehri ends', c(times.sehriEnds), ur: 'سحری'),
          row('Iftar', c(times.iftar), ur: 'افطار'),
          row('Ishraq', c(times.ishraq), ur: 'اشراق'),
          row('Chasht', c(times.chasht), ur: 'چاشت'),
          row(
            'Zawal',
            '${c(times.zawalStart)} – ${c(times.zawalEnd)}',
            ur: 'زوال',
          ),
          const Divider(height: 14),
          heading('MAKRUH (NO PRAYER)'),
          for (final w in times.makruhWindows)
            row(w.label, '${c(w.start)} – ${c(w.end)}'),
        ],
      ),
    );
  }
}
