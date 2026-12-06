import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'city_db.dart';
import 'prayer_calc.dart';

const _monthNames = [
  'January', 'February', 'March', 'April', 'May', 'June', 'July', //
  'August', 'September', 'October', 'November', 'December',
];
const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// Columns, as in the monthly timetable screen.
const _slots = [
  PrayerSlot.fajr,
  PrayerSlot.sunrise,
  PrayerSlot.dhuhr,
  PrayerSlot.asr,
  PrayerSlot.maghrib,
  PrayerSlot.isha,
];

// Base letters of Latin Extended-A (U+0100..U+017F), one per code point.
const _latinExtA =
    'AaAaAaCcCcCcCcDdDdEeEeEeEeEeGgGgGgGgHhHhIiIiIiIiIiIiJjKkkLlLlLlLlLlNnNnNnn'
    'NnOoOoOoOoRrRrRrSsSsSsSsTtTtTtUuUuUuUuUuUuWwYyYZzZzZzs';

/// [s] made printable with the PDF's built-in (Latin-1) fonts: accented
/// letters outside Latin-1 lose their accent, typographic punctuation becomes
/// ASCII and anything else becomes '?'.
String pdfSafeText(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    if (r <= 0xFF) {
      b.writeCharCode(r);
    } else if (r >= 0x100 && r <= 0x17F) {
      b.write(_latinExtA[r - 0x100]);
    } else {
      b.write(switch (r) {
        0x2018 || 0x2019 || 0x02BB || 0x02BC => "'",
        0x201C || 0x201D => '"',
        0x2013 || 0x2014 || 0x2212 => '-',
        0x2026 => '...',
        0x01A0 => 'O',
        0x01A1 => 'o',
        0x01AF => 'U',
        0x01B0 => 'u',
        _ => '?',
      });
    }
  }
  return b.toString();
}

/// "prayer-times-karachi-2026-12.pdf"
String timetablePdfFilename(City city, int year, int month) {
  const latin1Base =
      'AAAAAAACEEEEIIIIDNOOOOOxOUUUUYTsaaaaaaaceeeeiiiidnooooo-ouuuuyty';
  final ascii = String.fromCharCodes(pdfSafeText(city.name).runes.map(
      (r) => r >= 0xC0 && r <= 0xFF ? latin1Base.codeUnitAt(r - 0xC0) : r));
  final slug = ascii
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return 'prayer-times-${slug.isEmpty ? 'city' : slug}-'
      '$year-${month.toString().padLeft(2, '0')}.pdf';
}

/// A month's prayer timetable for [city] as an A4 PDF (Latin text only).
///
/// [today] (date only, in the city's zone) is shaded when it falls in the
/// month; it defaults to the city's current date.
Future<Uint8List> buildTimetablePdf(
    City city, int year, int month, PrayerSettings s,
    {DateTime? today, bool use24h = false}) async {
  final days = PrayerCalc.forMonth(city, year, month, s);
  final now = today ?? PrayerCalc.todayIn(city);
  final todayDate = DateTime(now.year, now.month, now.day);
  final adj = s.hijriAdjust;

  final h1 = PrayerCalc.hijriOf(DateTime(year, month, 1), adjust: adj);
  final h2 = PrayerCalc.hijriOf(DateTime(year, month + 1, 0), adjust: adj);
  final hijriRange = h1 == null || h2 == null
      ? ''
      : h1.hMonth == h2.hMonth
          ? '${h1.longMonthName} ${h1.hYear} AH'
          : '${h1.longMonthName}${h1.hYear == h2.hYear ? '' : ' ${h1.hYear}'}'
              ' - ${h2.longMonthName} ${h2.hYear} AH';

  String hijriCell(DateTime date, bool first) {
    final h = PrayerCalc.hijriOf(date, adjust: adj);
    if (h == null) return '-';
    return first || h.hDay == 1 ? '${h.hDay} ${h.shortMonthName}' : '${h.hDay}';
  }

  const blue = PdfColor.fromInt(0xFF0E47A1);
  const dark = PdfColor.fromInt(0xFF093A87);
  const stripe = PdfColor.fromInt(0xFFEFF5FC);
  const todayShade = PdfColor.fromInt(0xFFBBD3F2);
  const border = PdfColor.fromInt(0xFF86B3EA);

  final headStyle = pw.TextStyle(
      color: PdfColors.white, fontSize: 9.5, fontWeight: pw.FontWeight.bold);
  const cellStyle = pw.TextStyle(color: dark, fontSize: 9.5);
  final boldCell = cellStyle.copyWith(fontWeight: pw.FontWeight.bold);

  pw.Widget cell(String text, pw.TextStyle style,
          {pw.Alignment align = pw.Alignment.center}) =>
      pw.Container(
        alignment: align,
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3.2),
        child: pw.Text(pdfSafeText(text), style: style),
      );

  final rows = <pw.TableRow>[
    pw.TableRow(
      decoration: const pw.BoxDecoration(color: blue),
      repeat: true,
      children: [
        cell('Date', headStyle, align: pw.Alignment.centerLeft),
        cell('Day', headStyle, align: pw.Alignment.centerLeft),
        cell('Hijri', headStyle),
        for (final slot in _slots) cell(slot.label, headStyle),
      ],
    ),
    for (final (i, d) in days.indexed)
      () {
        final isToday = d.date == todayDate;
        final st = isToday ? boldCell : cellStyle;
        return pw.TableRow(
          decoration: pw.BoxDecoration(
              color: isToday
                  ? todayShade
                  : i.isOdd
                      ? stripe
                      : PdfColors.white),
          children: [
            cell('${d.date.day}', st, align: pw.Alignment.centerLeft),
            cell(_weekdays[d.date.weekday - 1], st,
                align: pw.Alignment.centerLeft),
            cell(hijriCell(d.date, i == 0), st),
            for (final slot in _slots)
              cell(formatClock(d.timeOf(slot), use24h: use24h), st),
          ],
        );
      }(),
  ];

  final doc = pw.Document(
    title: pdfSafeText(
        'Prayer Times - ${_monthNames[month - 1]} $year - ${city.name}'),
    author: 'Kanzul Iman app',
    creator: 'Kanzul Iman app',
  );
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(32, 30, 32, 28),
      header: (ctx) => ctx.pageNumber == 1
          ? pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text('Prayer Times - ${_monthNames[month - 1]} $year',
                    style: pw.TextStyle(
                        color: blue,
                        fontSize: 20,
                        fontWeight: pw.FontWeight.bold)),
                pw.SizedBox(height: 4),
                pw.Text(pdfSafeText(city.label),
                    style: pw.TextStyle(
                        color: dark,
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold)),
                if (hijriRange.isNotEmpty)
                  pw.Text(pdfSafeText(hijriRange),
                      style: pw.TextStyle(
                          color: dark,
                          fontSize: 10.5,
                          fontStyle: pw.FontStyle.italic)),
                pw.SizedBox(height: 2),
                pw.Text(
                    pdfSafeText('${s.method.label}  ·  Asr '
                        '${s.hanafiAsr ? 'Hanafi' : "Shafi'i"}'
                        '  ·  Time zone ${city.timeZone}'),
                    style: const pw.TextStyle(color: dark, fontSize: 9.5)),
                pw.SizedBox(height: 10),
              ],
            )
          : pw.SizedBox(),
      footer: (ctx) => pw.Container(
        margin: const pw.EdgeInsets.only(top: 8),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text('Kanzul Iman app',
                style: const pw.TextStyle(color: dark, fontSize: 8.5)),
            if (ctx.pagesCount > 1)
              pw.Text('Page ${ctx.pageNumber} of ${ctx.pagesCount}',
                  style: const pw.TextStyle(color: dark, fontSize: 8.5)),
          ],
        ),
      ),
      build: (ctx) => [
        pw.Table(
          border: pw.TableBorder.all(color: border, width: 0.5),
          defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
          columnWidths: const {
            0: pw.FixedColumnWidth(26),
            1: pw.FixedColumnWidth(30),
            2: pw.FlexColumnWidth(1.3),
          },
          defaultColumnWidth: const pw.FlexColumnWidth(1),
          children: rows,
        ),
      ],
    ),
  );
  return doc.save();
}
