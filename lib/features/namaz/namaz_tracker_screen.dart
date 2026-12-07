import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'namaz_history_screen.dart';
import 'namaz_store.dart';
import 'qaza_screen.dart';

const kMonthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const kWeekdayShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

Color statusColor(PrayerStatus s) => switch (s) {
      PrayerStatus.onTime => const Color(0xFF2E7D32),
      PrayerStatus.qaza => const Color(0xFFF9A825),
      PrayerStatus.missed => const Color(0xFFC62828),
      PrayerStatus.none => Colors.white24,
    };

/// Log the five daily prayers, day by day.
class NamazTrackerScreen extends StatefulWidget {
  final DateTime? initialDay;
  const NamazTrackerScreen({super.key, this.initialDay});

  @override
  State<NamazTrackerScreen> createState() => _NamazTrackerScreenState();
}

class _NamazTrackerScreenState extends State<NamazTrackerScreen> {
  final store = NamazStore.instance;
  late DateTime day = dateOnly(widget.initialDay ?? store.today);

  bool get _isToday => day == store.today;

  void _shift(int days) {
    final d = DateTime(day.year, day.month, day.day + days);
    if (d.isAfter(store.today)) return;
    setState(() => day = d);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(2000),
      lastDate: store.today,
    );
    if (d != null) setState(() => day = dateOnly(d));
  }

  Future<void> _openHistory() async {
    final d = await Navigator.push<DateTime>(context,
        MaterialPageRoute(builder: (_) => NamazHistoryScreen(month: day)));
    if (d != null) setState(() => day = d);
  }

  @override
  Widget build(BuildContext context) {
    return FramedScaffold(
      title: 'Namaz Tracker',
      showBanner: false,
      actions: [
        IconButton(
          tooltip: 'Qaza Umri',
          icon: const Icon(Icons.restore),
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const QazaScreen())),
        ),
        IconButton(
          tooltip: 'History',
          icon: const Icon(Icons.calendar_month),
          onPressed: _openHistory,
        ),
      ],
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: EdgeInsets.zero,
          children: [
            _DateBar(
              label: _isToday
                  ? 'Today'
                  : kWeekdayShort[day.weekday - 1],
              date: '${day.day} ${kMonthNames[day.month - 1]} ${day.year}',
              onPrev: () => _shift(-1),
              onNext: _isToday ? null : () => _shift(1),
              onTap: _pickDate,
            ),
            const SizedBox(height: 10),
            _Progress(done: store.prayedCount(day)),
            const SizedBox(height: 10),
            BlueListPanel(children: [
              for (final p in Prayer.values)
                _PrayerRow(
                  prayer: p,
                  status: store.status(day, p),
                  onChanged: (s) => store.set(day, p, s),
                ),
            ]),
            const SizedBox(height: 12),
            _Stats(store: store, month: day),
            const SizedBox(height: 12),
            _WeekStrip(
              store: store,
              selected: day,
              onTap: (d) => setState(() => day = d),
            ),
          ],
        ),
      ),
    );
  }
}

/// A non-scrolling blue panel with separators, like [BlueList].
class BlueListPanel extends StatelessWidget {
  final List<Widget> children;
  const BlueListPanel({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.separator,
        border: Border.all(color: AppColors.tileBorder, width: 1.2),
      ),
      child: Column(children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 2.2),
          children[i],
        ],
      ]),
    );
  }
}

class _DateBar extends StatelessWidget {
  final String label, date;
  final VoidCallback onPrev, onTap;
  final VoidCallback? onNext;
  const _DateBar(
      {required this.label,
      required this.date,
      required this.onPrev,
      required this.onNext,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      elevation: 2,
      borderRadius: BorderRadius.circular(3),
      child: Row(children: [
        IconButton(
            tooltip: 'Previous day',
            onPressed: onPrev,
            icon: const Icon(Icons.chevron_left, color: Colors.white)),
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Column(children: [
                Text(label,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w600)),
                Text(date,
                    style: const TextStyle(
                        color: AppColors.subtitle,
                        fontSize: 13.5,
                        fontStyle: FontStyle.italic)),
              ]),
            ),
          ),
        ),
        IconButton(
            tooltip: 'Next day',
            onPressed: onNext,
            icon: Icon(Icons.chevron_right,
                color: onNext == null ? Colors.white30 : Colors.white)),
      ]),
    );
  }
}

class _Progress extends StatelessWidget {
  final int done;
  const _Progress({required this.done});

  @override
  Widget build(BuildContext context) {
    final n = Prayer.values.length;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.tileBorder),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(done == n ? 'All $n prayers prayed. Alhamdulillah!' : '$done of $n prayers prayed',
            style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 15,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: done / n,
            minHeight: 8,
            color: done == n ? const Color(0xFF2E7D32) : AppColors.primary,
            backgroundColor: AppColors.light,
          ),
        ),
      ]),
    );
  }
}

class _PrayerRow extends StatelessWidget {
  final Prayer prayer;
  final PrayerStatus status;
  final ValueChanged<PrayerStatus> onChanged;
  const _PrayerRow(
      {required this.prayer, required this.status, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      child: InkWell(
        // Tap: mark prayed on time, or clear it again.
        onTap: () => onChanged(status == PrayerStatus.none
            ? PrayerStatus.onTime
            : PrayerStatus.none),
        child: Container(
          decoration: const BoxDecoration(
            border: Border.symmetric(
                vertical: BorderSide(color: AppColors.tileBorder, width: 2)),
          ),
          padding: const EdgeInsets.fromLTRB(8, 7, 6, 7),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Text(prayer.nameEn,
                        style: const TextStyle(color: Colors.white, fontSize: 17)),
                    const SizedBox(width: 8),
                    Text(prayer.nameAr,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(color: Colors.white, fontSize: 17)),
                  ]),
                  Text(status.label,
                      style: const TextStyle(
                          color: AppColors.subtitle,
                          fontSize: 13.5,
                          fontStyle: FontStyle.italic)),
                ],
              ),
            ),
            for (final s in const [
              PrayerStatus.onTime,
              PrayerStatus.qaza,
              PrayerStatus.missed
            ])
              _StatusButton(
                status: s,
                selected: status == s,
                onTap: () => onChanged(status == s ? PrayerStatus.none : s),
              ),
          ]),
        ),
      ),
    );
  }
}

class _StatusButton extends StatelessWidget {
  final PrayerStatus status;
  final bool selected;
  final VoidCallback onTap;
  const _StatusButton(
      {required this.status, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (icon, tip) = switch (status) {
      PrayerStatus.onTime => (Icons.check, 'On time'),
      PrayerStatus.qaza => (Icons.history, 'Qaza'),
      _ => (Icons.close, 'Missed'),
    };
    final color = statusColor(status);
    return Tooltip(
      message: tip,
      child: Padding(
        padding: const EdgeInsets.only(left: 6),
        child: Material(
          color: selected ? color : Colors.transparent,
          shape: CircleBorder(
              side: BorderSide(color: selected ? color : Colors.white54, width: 1.6)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 38,
              height: 38,
              child: Icon(icon,
                  size: 21, color: selected ? Colors.white : Colors.white70),
            ),
          ),
        ),
      ),
    );
  }
}

class _Stats extends StatelessWidget {
  final NamazStore store;
  final DateTime month;
  const _Stats({required this.store, required this.month});

  @override
  Widget build(BuildContext context) {
    final m = store.month(month.year, month.month);
    Widget cell(String value, String label) => Expanded(
          child: Column(children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 2),
            Text(label,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.subtitle, fontSize: 12.5)),
          ]),
        );
    return Material(
      color: AppColors.primary,
      elevation: 2,
      borderRadius: BorderRadius.circular(3),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Row(children: [
          cell('${store.streak}', 'Day streak'),
          cell('${(m.onTimeRate * 100).round()}%',
              'On time in\n${kMonthNames[month.month - 1]}'),
          cell('${store.qazaPending}', 'Qaza to\nmake up'),
        ]),
      ),
    );
  }
}

/// The seven days up to the selected one, with a dot per prayer.
class _WeekStrip extends StatelessWidget {
  final NamazStore store;
  final DateTime selected;
  final ValueChanged<DateTime> onTap;
  const _WeekStrip(
      {required this.store, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    var end = DateTime(selected.year, selected.month, selected.day + 3);
    if (end.isAfter(store.today)) end = store.today;
    final days = [
      for (var i = 6; i >= 0; i--) DateTime(end.year, end.month, end.day - i)
    ];
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.tileBorder),
      ),
      child: Row(children: [
        for (final d in days)
          Expanded(
            child: InkWell(
              onTap: () => onTap(d),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: d == selected ? AppColors.light : null,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Column(children: [
                  Text(kWeekdayShort[d.weekday - 1],
                      style: const TextStyle(
                          color: AppColors.primaryDark, fontSize: 12)),
                  Text('${d.day}',
                      style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontSize: 15,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  for (final p in Prayer.values)
                    Container(
                      width: 8,
                      height: 8,
                      margin: const EdgeInsets.only(bottom: 2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: store.status(d, p) == PrayerStatus.none
                            ? const Color(0xFFDDE6F3)
                            : statusColor(store.status(d, p)),
                      ),
                    ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
