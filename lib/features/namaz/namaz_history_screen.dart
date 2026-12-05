import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'namaz_store.dart';
import 'namaz_tracker_screen.dart';

/// Month calendar: each day coloured by how many prayers were prayed.
/// Tapping a day returns it to the tracker.
class NamazHistoryScreen extends StatefulWidget {
  final DateTime month;
  const NamazHistoryScreen({super.key, required this.month});

  @override
  State<NamazHistoryScreen> createState() => _NamazHistoryScreenState();
}

class _NamazHistoryScreenState extends State<NamazHistoryScreen> {
  final store = NamazStore.instance;
  late DateTime month = DateTime(widget.month.year, widget.month.month);

  void _shift(int n) {
    final m = DateTime(month.year, month.month + n);
    if (m.isAfter(store.today)) return;
    setState(() => month = m);
  }

  @override
  Widget build(BuildContext context) {
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1; // Monday first
    final stats = store.month(month.year, month.month);
    final thisMonth =
        month.year == store.today.year && month.month == store.today.month;

    return FramedScaffold(
      title: 'Namaz History',
      showBanner: false,
      child: ListView(padding: EdgeInsets.zero, children: [
        Material(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(3),
          elevation: 2,
          child: Row(children: [
            IconButton(
                tooltip: 'Previous month',
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_left, color: Colors.white)),
            Expanded(
              child: Text('${kMonthNames[month.month - 1]} ${month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w600)),
            ),
            IconButton(
                tooltip: 'Next month',
                onPressed: thisMonth ? null : () => _shift(1),
                icon: Icon(Icons.chevron_right,
                    color: thisMonth ? Colors.white30 : Colors.white)),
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
              for (final w in kWeekdayShort)
                Expanded(
                  child: Text(w,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: AppColors.primaryDark,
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
              children: [
                for (var i = 0; i < lead; i++) const SizedBox.shrink(),
                for (var d = 1; d <= daysInMonth; d++)
                  _DayCell(
                    day: DateTime(month.year, month.month, d),
                    store: store,
                    onTap: (day) => Navigator.pop(context, day),
                  ),
              ],
            ),
          ]),
        ),
        const SizedBox(height: 10),
        const _Legend(),
        const SizedBox(height: 10),
        BlueListPanel(children: [
          BlueTile(
              title: 'Prayed on time: ${stats.onTime}',
              subtitle: '${(stats.onTimeRate * 100).round()}% of this month so far'),
          BlueTile(title: 'Prayed as qaza: ${stats.qaza}', subtitle: 'Made up later'),
          BlueTile(title: 'Missed: ${stats.missed}', subtitle: 'Still to make up'),
        ]),
      ]),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final NamazStore store;
  final ValueChanged<DateTime> onTap;
  const _DayCell({required this.day, required this.store, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final future = day.isAfter(store.today);
    final n = store.prayedCount(day);
    final anyMarked =
        Prayer.values.any((p) => store.status(day, p) != PrayerStatus.none);
    final Color bg;
    if (future || !anyMarked) {
      bg = const Color(0xFFEFF4FB);
    } else {
      // From light to full blue by prayers prayed.
      bg = Color.lerp(const Color(0xFFD6E4F7), AppColors.primary, n / 5)!;
    }
    final dark = !future && anyMarked && n >= 3;
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(4),
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: future ? null : () => onTap(day),
        child: Stack(children: [
          Center(
            child: Text('${day.day}',
                style: TextStyle(
                    color: future
                        ? Colors.black26
                        : dark
                            ? Colors.white
                            : AppColors.primaryDark,
                    fontWeight:
                        day == store.today ? FontWeight.w800 : FontWeight.w500)),
          ),
          if (anyMarked)
            Positioned(
              right: 3,
              bottom: 2,
              child: Text('$n',
                  style: TextStyle(
                      fontSize: 9.5,
                      color: dark ? Colors.white70 : AppColors.primaryDark)),
            ),
        ]),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String label) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
              width: 14,
              height: 14,
              decoration:
                  BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(color: AppColors.primaryDark, fontSize: 12.5)),
        ]);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 6,
      children: [
        item(const Color(0xFFEFF4FB), 'Not marked'),
        item(Color.lerp(const Color(0xFFD6E4F7), AppColors.primary, 0.4)!, 'Some prayed'),
        item(AppColors.primary, 'All 5 prayed'),
      ],
    );
  }
}
