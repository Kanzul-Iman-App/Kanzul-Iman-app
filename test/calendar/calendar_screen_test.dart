import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/calendar/calendar_screen.dart';
import 'package:holy_quran/ui/theme.dart';

Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

String monthTitle(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('calendar-month-title')))
    .data!;

void main() {
  testWidgets('renders, navigates months and shows day details',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
        app(IslamicCalendarScreen(today: DateTime(2026, 12, 7))));
    expect(find.text('Islamic Calendar'), findsOneWidget);
    expect(monthTitle(tester), 'Jumada-al-Akhirah 1448 AH');
    expect(find.text('27 Jumada-al-Akhirah 1448 AH'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.textContaining('Umm al-Qura'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('Umm al-Qura'), findsOneWidget);
    await tester.tap(find.byTooltip('Today'));
    await tester.pump();

    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(monthTitle(tester), 'Rajab 1448 AH');
    expect(find.text('Shab-e-Meraj'), findsWidgets);

    // Tap the 27th: day details.
    await tester.ensureVisible(find.byKey(const ValueKey('hday-7-27')));
    await tester.tap(find.byKey(const ValueKey('hday-7-27')));
    await tester.pumpAndSettle();
    final details = find.byKey(const ValueKey('day-details'));
    expect(details, findsOneWidget);
    expect(find.descendant(of: details, matching: find.text('27 Rajab 1448 AH')),
        findsOneWidget);
    expect(
        find.descendant(of: details, matching: find.text('Shab-e-Meraj')),
        findsOneWidget);
    expect(
        find.descendant(
            of: details, matching: find.textContaining('Night begins')),
        findsOneWidget);
    Navigator.of(tester.element(details)).pop();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pump();
    expect(monthTitle(tester), 'Jumada-al-Ula 1448 AH');

    await tester.tap(find.byTooltip('Today'));
    await tester.pump();
    expect(monthTitle(tester), 'Jumada-al-Akhirah 1448 AH');
    expect(tester.takeException(), isNull);
  });

  testWidgets('upcoming screen lists events with countdown', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
        app(IslamicCalendarScreen(today: DateTime(2026, 12, 7))));
    await tester.tap(find.byTooltip('Upcoming events'));
    await tester.pumpAndSettle();
    expect(find.text('Upcoming Events'), findsOneWidget);
    expect(find.text('Urs of Khwaja Gharib Nawaz'), findsOneWidget);
    expect(find.text('Eid-ul-Fitr'), findsOneWidget);
    expect(find.textContaining('in 8 days'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adjustment shifts the visible today', (tester) async {
    await tester.pumpWidget(app(
        IslamicCalendarScreen(today: DateTime(2026, 12, 7), adjust: 1)));
    expect(find.text('28 Jumada-al-Akhirah 1448 AH'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('+1 day'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('+1 day'), findsOneWidget);
  });

  testWidgets('navigation stops at the end of the range', (tester) async {
    await tester.pumpWidget(
        app(IslamicCalendarScreen(today: DateTime(2077, 11, 10))));
    expect(monthTitle(tester), 'Dhul-Hijjah 1500 AH');
    final next = tester.widget<IconButton>(find.ancestor(
        of: find.byIcon(Icons.chevron_right).first,
        matching: find.byType(IconButton)));
    expect(next.onPressed, isNull);
    await tester.tap(find.byTooltip('Next month'));
    await tester.pump();
    expect(monthTitle(tester), 'Dhul-Hijjah 1500 AH');
  });

  testWidgets('fits a narrow phone without overflow', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    // Ramadan: many events and a month spanning two Gregorian months.
    await tester.pumpWidget(
        app(IslamicCalendarScreen(today: DateTime(2026, 3, 10))));
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pump();
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byTooltip('Upcoming events'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
