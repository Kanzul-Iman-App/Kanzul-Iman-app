import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../namaz/namaz_tracker_screen.dart' show BlueListPanel;
import '../prayer_times/prayer_store.dart';
import 'hijri_month.dart';
import 'islamic_events.dart';

const _gMonthShort = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _gMonthLong = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const _weekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdayLong = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday',
];

const _majorColor = Color(0xFFF9A825);
const _normalColor = Color(0xFF2E7D32);
const _minorColor = Color(0xFF86B3EA);
const _majorBg = Color(0xFFFFF3CD);

const kHijriAdjustNote =
    'Dates follow the Umm al-Qura calendar; the moon sighting in your country '
    'can differ by a day — adjust in Prayer Times settings (Hijri adjustment).';

/// "Mon 7 Dec 2026".
String _gShort(DateTime d, {bool year = true}) =>
    '${_weekdayShort[d.weekday - 1]} ${d.day} ${_gMonthShort[d.month - 1]}'
    '${year ? ' ${d.year}' : ''}';

/// "Monday, 7 December 2026".
String _gLong(DateTime d) =>
    '${_weekdayLong[d.weekday - 1]}, ${d.day} ${_gMonthLong[d.month - 1]} '
    '${d.year}';

int _readAdjust() {
  try {
    return PrayerStore.instance.settings.hijriAdjust;
  } catch (_) {
    return 0;
  }
}

/// Islamic (Hijri) month calendar with the days and nights of the year.
class IslamicCalendarScreen extends StatefulWidget {
  /// For tests: the current day. Defaults to now.
  final DateTime? today;

  /// For tests: the Hijri adjustment. Defaults to the Prayer Times setting.
  final int? adjust;

  const IslamicCalendarScreen({super.key, this.today, this.adjust});

  @override
  State<IslamicCalendarScreen> createState() => _IslamicCalendarScreenState();
}

class _IslamicCalendarScreenState extends State<IslamicCalendarScreen> {
  int? _year, _month;

  DateTime get _today {
    final t = widget.today ?? DateTime.now();
    return DateTime(t.year, t.month, t.day);
  }

  int get _adjust => widget.adjust ?? _readAdjust();

  HijriDate get _todayHijri =>
      HijriMonths.fromGregorian(_today, adjust: _adjust) ??
      const HijriDate(HijriMonths.maxYear, 12, 1);

  void _shift(int n) {
    final y = _year ?? _todayHijri.year, m = _month ?? _todayHijri.month;
    if (!HijriMonths.canShift(y, m, n)) return;
    final (ny, nm) = HijriMonths.shift(y, m, n);
    setState(() {
      _year = ny;
      _month = nm;
    });
  }

  void _goToday() => setState(() {
        _year = null;
        _month = null;
      });

  void _openUpcoming() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          UpcomingEventsScreen(today: widget.today, adjust: widget.adjust),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: PrayerStore.instance,
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final adjust = _adjust;
    final todayH = _todayHijri;
    final year = _year ?? todayH.year, month = _month ?? todayH.month;
    final days = HijriMonths.monthDays(year, month, adjust: adjust);
    final lead = days.first.gregorian.weekday - 1; // Monday first
    final canPrev = HijriMonths.canShift(year, month, -1);
    final canNext = HijriMonths.canShift(year, month, 1);
    final g1 = days.first.gregorian, g2 = days.last.gregorian;
    final gSpan = g1.month == g2.month
        ? '${_gMonthLong[g1.month - 1]} ${g1.year}'
        : g1.year == g2.year
            ? '${_gMonthShort[g1.month - 1]} – ${_gMonthShort[g2.month - 1]} ${g2.year}'
            : '${_gMonthShort[g1.month - 1]} ${g1.year} – ${_gMonthShort[g2.month - 1]} ${g2.year}';

    final eventDays = [
      for (final d in days)
        if (d.events.any((e) => !e.isMinor)) d,
    ];
    final bidDays = [
      for (final d in days)
        if (d.events.any((e) => e.isMinor)) d,
    ];
    final upcoming =
        HijriMonths.upcoming(_today, count: 5, adjust: adjust);

    return FramedScaffold(
      title: 'Islamic Calendar',
      showBanner: false,
      actions: [
        IconButton(
            tooltip: 'Today',
            onPressed: _goToday,
            icon: const Icon(Icons.today)),
        IconButton(
            tooltip: 'Upcoming events',
            onPressed: _openUpcoming,
            icon: const Icon(Icons.event_note)),
      ],
      child: ListView(padding: EdgeInsets.zero, children: [
        _TodayCard(hijri: todayH, today: _today, onTap: _goToday),
        const SizedBox(height: 10),
        Material(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(3),
          elevation: 2,
          child: Row(children: [
            IconButton(
                tooltip: 'Previous month',
                onPressed: canPrev ? () => _shift(-1) : null,
                icon: Icon(Icons.chevron_left,
                    color: canPrev ? Colors.white : Colors.white30)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  Text('${kHijriMonthNames[month - 1]} $year AH',
                      key: const ValueKey('calendar-month-title'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600)),
                  Text('${kHijriMonthNamesArabic[month - 1]} · $gSpan',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.subtitle,
                          fontSize: 13,
                          fontFamilyFallback: [kArabicFallbackFamily])),
                ]),
              ),
            ),
            IconButton(
                tooltip: 'Next month',
                onPressed: canNext ? () => _shift(1) : null,
                icon: Icon(Icons.chevron_right,
                    color: canNext ? Colors.white : Colors.white30)),
          ]),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: AppColors.tileBorder),
          ),
          child: Column(children: [
            Row(children: [
              for (final w in _weekdayShort)
                Expanded(
                  child: Text(w,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: w == 'Fri'
                              ? _normalColor
                              : AppColors.primaryDark,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600)),
                ),
            ]),
            const SizedBox(height: 6),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 4,
              crossAxisSpacing: 4,
              childAspectRatio: 0.9,
              children: [
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (final d in days)
                  _DayCell(
                    day: d,
                    isToday: d.gregorian == _today,
                    onTap: () => showDayDetails(context, d),
                  ),
              ],
            ),
          ]),
        ),
        const SizedBox(height: 10),
        const _Legend(),
        const SizedBox(height: 12),
        const _Heading('Events this month'),
        BlueListPanel(children: [
          for (final d in eventDays)
            for (final e in d.events.where((e) => !e.isMinor))
              _CalTile(
                title: e.title,
                subtitle:
                    '${d.hijri.day} ${d.hijri.monthName} · ${_gShort(d.gregorian, year: false)}',
                trailing: _EventDot(e.importance),
                onTap: () => showDayDetails(context, d),
              ),
          if (bidDays.isNotEmpty)
            _CalTile(
              title: 'Ayyam-ul-Bid (recommended fasts)',
              subtitle: '${bidDays.map((d) => d.hijri.day).join(', ')} '
                  '${kHijriMonthNames[month - 1]} · '
                  '${_gShort(bidDays.first.gregorian, year: false)} – '
                  '${_gShort(bidDays.last.gregorian, year: false)}',
              trailing: const _EventDot(EventImportance.minor),
              onTap: () => showDayDetails(context, bidDays.first),
            ),
          if (eventDays.isEmpty && bidDays.isEmpty)
            const _CalTile(
                title: 'No special days', subtitle: 'In this month'),
        ]),
        const SizedBox(height: 12),
        const _Heading('Upcoming'),
        BlueListPanel(children: [
          for (final u in upcoming) _UpcomingTile(u),
          _CalTile(
            title: 'All upcoming events',
            subtitle: 'The year ahead',
            trailing: const Icon(Icons.chevron_right, color: Colors.white),
            onTap: _openUpcoming,
          ),
        ]),
        const SizedBox(height: 12),
        _Note(adjust: adjust),
        const SizedBox(height: 8),
      ]),
    );
  }
}

/// The next events of the coming year, with the days left.
class UpcomingEventsScreen extends StatelessWidget {
  final DateTime? today;
  final int? adjust;
  final int count;
  const UpcomingEventsScreen(
      {super.key, this.today, this.adjust, this.count = 40});

  @override
  Widget build(BuildContext context) {
    final t = today ?? DateTime.now();
    final adj = adjust ?? _readAdjust();
    // The coming Hijri year, without repeats.
    final list = [
      for (final u in HijriMonths.upcoming(t, count: count, adjust: adj))
        if (u.daysLeft < 354) u,
    ];
    return FramedScaffold(
      title: 'Upcoming Events',
      showBanner: false,
      child: ListView(padding: EdgeInsets.zero, children: [
        BlueListPanel(children: [
          for (final u in list) _UpcomingTile(u),
          if (list.isEmpty)
            const _CalTile(
                title: 'No events', subtitle: 'Outside the calendar range'),
        ]),
        const SizedBox(height: 12),
        _Note(adjust: adj),
      ]),
    );
  }
}

/// Bottom sheet with a day's Hijri and Gregorian date and its events.
Future<void> showDayDetails(BuildContext context, HijriDay day) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(10))),
    builder: (context) {
      final eve = DateTime(day.gregorian.year, day.gregorian.month,
          day.gregorian.day - 1);
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.8),
          child: SingleChildScrollView(
            key: const ValueKey('day-details'),
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Expanded(
                    child: Text(day.hijri.label,
                        style: const TextStyle(
                            color: AppColors.primaryDark,
                            fontSize: 19,
                            fontWeight: FontWeight.w700)),
                  ),
                  Text(day.hijri.monthNameArabic,
                      textDirection: TextDirection.rtl,
                      style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 18,
                          fontFamilyFallback: [kArabicFallbackFamily])),
                ]),
                const SizedBox(height: 4),
                Text(_gLong(day.gregorian),
                    style: const TextStyle(
                        color: Colors.black87, fontSize: 15)),
                const SizedBox(height: 2),
                Text(
                    'The Islamic day begins at Maghrib on '
                    '${_gShort(eve, year: false)}.',
                    style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12.5,
                        fontStyle: FontStyle.italic)),
                const Divider(height: 22),
                if (day.events.isEmpty)
                  const Text('No special event on this day.',
                      style: TextStyle(color: Colors.black54, fontSize: 14)),
                for (final e in day.events)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 4, right: 10),
                          child: _EventDot(e.importance, size: 11),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(e.title,
                                  style: const TextStyle(
                                      color: AppColors.primaryDark,
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 2),
                              Text(e.description,
                                  style: const TextStyle(
                                      color: Colors.black87,
                                      fontSize: 13.5,
                                      height: 1.3)),
                              if (e.nightBefore)
                                Padding(
                                  padding: const EdgeInsets.only(top: 3),
                                  child: Text(
                                      'Night begins at Maghrib on '
                                      '${_gShort(eve)}.',
                                      style: const TextStyle(
                                          color: AppColors.primary,
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600)),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _TodayCard extends StatelessWidget {
  final HijriDate hijri;
  final DateTime today;
  final VoidCallback onTap;
  const _TodayCard(
      {required this.hijri, required this.today, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      borderRadius: BorderRadius.circular(3),
      elevation: 2,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(3),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(children: [
            const Icon(Icons.nightlight_round, color: Colors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hijri.label,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text('Today · ${_gShort(today)}',
                      style: const TextStyle(
                          color: AppColors.subtitle, fontSize: 13.5)),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final HijriDay day;
  final bool isToday;
  final VoidCallback onTap;
  const _DayCell(
      {required this.day, required this.isToday, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final major = day.hasMajor;
    final bg = isToday
        ? AppColors.primary
        : major
            ? _majorBg
            : const Color(0xFFEFF4FB);
    final fg = isToday ? Colors.white : AppColors.primaryDark;
    final g = day.gregorian;
    final dots = <EventImportance>{
      for (final e in day.events) e.importance,
    }.toList()
      ..sort((a, b) => a.index.compareTo(b.index));
    return Material(
      key: ValueKey('hday-${day.hijri.month}-${day.hijri.day}'),
      color: bg,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Container(
          decoration: major
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: _majorColor, width: 1.4))
              : null,
          child: Stack(children: [
            Center(
              child: Text('${day.hijri.day}',
                  style: TextStyle(
                      color: fg,
                      fontSize: 15,
                      fontWeight: isToday ? FontWeight.w800 : FontWeight.w600)),
            ),
            Positioned(
              right: 3,
              bottom: 2,
              child: Text(
                  g.day == 1 || day.hijri.day == 1
                      ? '${g.day} ${_gMonthShort[g.month - 1]}'
                      : '${g.day}',
                  style: TextStyle(
                      fontSize: 9,
                      color: isToday ? Colors.white70 : Colors.black54)),
            ),
            if (dots.isNotEmpty)
              Positioned(
                left: 3,
                top: 3,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  for (final d in dots)
                    Padding(
                      padding: const EdgeInsets.only(right: 2),
                      child: _EventDot(d, size: 6),
                    ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

class _EventDot extends StatelessWidget {
  final EventImportance importance;
  final double size;
  const _EventDot(this.importance, {this.size = 10});

  @override
  Widget build(BuildContext context) {
    final c = switch (importance) {
      EventImportance.major => _majorColor,
      EventImportance.normal => _normalColor,
      EventImportance.minor => _minorColor,
    };
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: size > 8 ? 1 : 0.5),
      ),
    );
  }
}

class _UpcomingTile extends StatelessWidget {
  final UpcomingEvent u;
  const _UpcomingTile(this.u);

  @override
  Widget build(BuildContext context) {
    return _CalTile(
      title: u.event.title,
      subtitle: '${u.countdown} · ${_gShort(u.gregorian)}',
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(u.daysLeft == 0 ? '—' : '${u.daysLeft}',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700)),
          Text(u.daysLeft == 1 ? 'day' : 'days',
              style:
                  const TextStyle(color: AppColors.subtitle, fontSize: 11)),
        ],
      ),
      onTap: () => showDayDetails(
          context,
          HijriDay(u.hijri, u.gregorian,
              eventsOn(u.hijri.month, u.hijri.day))),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 6),
        child: Text(text,
            style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 15.5,
                fontWeight: FontWeight.w700)),
      );
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(EventImportance i, String label) =>
        Row(mainAxisSize: MainAxisSize.min, children: [
          _EventDot(i, size: 12),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(
                  color: AppColors.primaryDark, fontSize: 12.5)),
        ]);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 6,
      children: [
        item(EventImportance.major, 'Major'),
        item(EventImportance.normal, 'Urs / event'),
        item(EventImportance.minor, 'Ayyam-ul-Bid'),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  final int adjust;
  const _Note({required this.adjust});

  @override
  Widget build(BuildContext context) {
    final adj = adjust == 0
        ? 'No adjustment is set.'
        : 'Current adjustment: ${adjust > 0 ? '+' : ''}$adjust '
            'day${adjust.abs() == 1 ? '' : 's'}.';
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.separator),
      ),
      child: Text('$kHijriAdjustNote $adj',
          style: const TextStyle(
              color: AppColors.primaryDark, fontSize: 12.5, height: 1.3)),
    );
  }
}

/// Blue tile like [BlueTile], but the subtitle wraps instead of overflowing.
class _CalTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _CalTile(
      {required this.title, required this.subtitle, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.white24,
        child: Container(
          decoration: const BoxDecoration(
            border: Border.symmetric(
              vertical: BorderSide(color: AppColors.tileBorder, width: 2),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(6, 7, 6, 6),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      style:
                          const TextStyle(color: Colors.white, fontSize: 16)),
                  const SizedBox(height: 1.5),
                  Text(subtitle,
                      style: const TextStyle(
                          color: AppColors.subtitle,
                          fontSize: 14,
                          fontStyle: FontStyle.italic)),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ]),
        ),
      ),
    );
  }
}
