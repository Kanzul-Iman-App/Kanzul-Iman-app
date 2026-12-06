import 'package:flutter/material.dart';
import 'package:printing/printing.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../namaz/namaz_tracker_screen.dart' show kMonthNames, kWeekdayShort;
import 'city_db.dart';
import 'prayer_calc.dart';
import 'prayer_store.dart';
import 'prayer_times_screen.dart' show PrayerNote, approximateNote, clockText;
import 'timetable_pdf.dart';

/// The columns of the timetable (also the order a PDF export can follow).
const kTimetableSlots = [
  PrayerSlot.fajr,
  PrayerSlot.sunrise,
  PrayerSlot.dhuhr,
  PrayerSlot.asr,
  PrayerSlot.maghrib,
  PrayerSlot.isha,
];

/// A month of prayer times for the chosen city, one row per day.
class MonthlyTimetableScreen extends StatefulWidget {
  final int year, month;
  const MonthlyTimetableScreen({
    super.key,
    required this.year,
    required this.month,
  });

  @override
  State<MonthlyTimetableScreen> createState() => _MonthlyTimetableScreenState();
}

class _MonthlyTimetableScreenState extends State<MonthlyTimetableScreen> {
  final store = PrayerStore.instance;
  late int year = widget.year;
  late int month = widget.month;

  void _shift(int months) {
    final d = DateTime(year, month + months);
    if (d.year < 1900 || d.year > 2100) return;
    setState(() {
      year = d.year;
      month = d.month;
    });
  }

  Future<void> _pick() async {
    final d = await showDatePicker(
      context: context,
      initialDate: DateTime(year, month, 1),
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Choose a month',
    );
    if (d != null) {
      setState(() {
        year = d.year;
        month = d.month;
      });
    }
  }

  /// App bar buttons. HOOK: the PDF export phase adds its "Export PDF"
  /// button here; it can use [PrayerCalc.forMonth] with the same
  /// city/year/month/settings ([year], [month], [store]).
  List<Widget> _appBarActions(City city) => [
    IconButton(
      tooltip: 'Export PDF',
      icon: _exporting
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
          : const Icon(Icons.picture_as_pdf),
      onPressed: _exporting ? null : () => _exportPdf(city),
    ),
  ];

  bool _exporting = false;

  /// Builds this month's timetable as a PDF and opens the share sheet.
  Future<void> _exportPdf(City city) async {
    setState(() => _exporting = true);
    final use24h = MediaQuery.alwaysUse24HourFormatOf(context);
    try {
      final bytes = await buildTimetablePdf(
        city,
        year,
        month,
        store.settings,
        use24h: use24h,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: timetablePdfFilename(city, year, month),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
          SnackBar(content: Text('Could not export the PDF: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final city = store.city;
        return FramedScaffold(
          title: 'Monthly Timetable',
          showBanner: false,
          actions: city == null ? null : _appBarActions(city),
          child: city == null
              ? const Center(child: Text('Choose a city first.'))
              : _body(city),
        );
      },
    );
  }

  Widget _body(City city) {
    List<DayTimes> days;
    try {
      days = PrayerCalc.forMonth(city, year, month, store.settings);
    } catch (e) {
      days = const [];
    }
    final adj = store.settings.hijriAdjust;
    final h1 = PrayerCalc.hijriOf(DateTime(year, month, 1), adjust: adj);
    final h2 = PrayerCalc.hijriOf(DateTime(year, month + 1, 0), adjust: adj);
    final hijriRange = h1 == null || h2 == null
        ? ''
        : h1.hMonth == h2.hMonth
        ? '${h1.longMonthName} ${h1.hYear} AH'
        : '${h1.longMonthName}${h1.hYear == h2.hYear ? '' : ' ${h1.hYear}'}'
              ' – ${h2.longMonthName} ${h2.hYear} AH';
    final today = PrayerCalc.todayIn(city);

    return Column(
      children: [
        Material(
          color: AppColors.primary,
          elevation: 2,
          borderRadius: BorderRadius.circular(3),
          child: Row(
            children: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: () => _shift(-1),
                icon: const Icon(Icons.chevron_left, color: Colors.white),
              ),
              Expanded(
                child: InkWell(
                  onTap: _pick,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      children: [
                        Text(
                          '${kMonthNames[month - 1]} $year',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (hijriRange.isNotEmpty)
                          Text(
                            hijriRange,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.subtitle,
                              fontSize: 13,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next month',
                onPressed: () => _shift(1),
                icon: const Icon(Icons.chevron_right, color: Colors.white),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            city.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontSize: 13.5,
            ),
          ),
        ),
        if (days.any((d) => d.approximate))
          PrayerNote(
            '* ${approximateNote(days.firstWhere((d) => d.approximate).approximateLatitude, when: 'on these days')}',
          ),
        Expanded(
          child: days.isEmpty
              ? const Center(child: Text('Times cannot be calculated here.'))
              : DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: AppColors.tileBorder),
                  ),
                  child: SingleChildScrollView(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: _table(context, days, today, adj),
                    ),
                  ),
                ),
        ),
      ],
    );
  }

  Widget _table(
    BuildContext context,
    List<DayTimes> days,
    DateTime today,
    int adj,
  ) {
    const head = TextStyle(
      color: Colors.white,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );
    const cellStyle = TextStyle(color: AppColors.primaryDark, fontSize: 13);
    Widget cell(String s, {TextStyle style = cellStyle, bool left = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
          child: Text(
            s,
            textAlign: left ? TextAlign.left : TextAlign.center,
            style: style,
          ),
        );
    return Table(
      defaultColumnWidth: const IntrinsicColumnWidth(),
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          decoration: const BoxDecoration(color: AppColors.primary),
          children: [
            cell('Date', style: head, left: true),
            cell('Hijri', style: head),
            for (final s in kTimetableSlots) cell(s.label, style: head),
          ],
        ),
        for (final (i, d) in days.indexed)
          TableRow(
            key: ValueKey('timetable-${d.date.day}'),
            decoration: BoxDecoration(
              color: d.date == today
                  ? AppColors.separator
                  : i.isOdd
                  ? const Color(0xFFEFF5FC)
                  : Colors.white,
            ),
            children: [
              cell(
                '${d.date.day} ${kWeekdayShort[d.date.weekday - 1]}'
                '${d.approximate ? ' *' : ''}',
                left: true,
                style: d.date == today
                    ? cellStyle.copyWith(fontWeight: FontWeight.w700)
                    : cellStyle,
              ),
              cell(_hijriCell(d.date, adj, i == 0)),
              for (final s in kTimetableSlots)
                cell(
                  clockText(context, d.timeOf(s)),
                  style: d.date == today
                      ? cellStyle.copyWith(fontWeight: FontWeight.w700)
                      : cellStyle,
                ),
            ],
          ),
      ],
    );
  }

  /// Hijri day number; the month name is added on the 1st and the first row.
  String _hijriCell(DateTime date, int adj, bool first) {
    final h = PrayerCalc.hijriOf(date, adjust: adj);
    if (h == null) return '–';
    return first || h.hDay == 1 ? '${h.hDay} ${h.shortMonthName}' : '${h.hDay}';
  }
}
