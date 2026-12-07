import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/tasbeeh/tasbeeh_screen.dart';
import 'package:holy_quran/features/tasbeeh/tasbeeh_store.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget app() => MaterialApp(theme: buildTheme(), home: const TasbeehScreen());

String countText(WidgetTester tester) =>
    tester.widget<Text>(find.byKey(const ValueKey('tasbeeh-count'))).data!;

void main() {
  final store = TasbeehStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
  });

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app());
  }

  testWidgets('tap increments and undo takes one back', (tester) async {
    await pumpScreen(tester);
    expect(find.text('SubhanAllah'), findsOneWidget);
    expect(countText(tester), '0');
    expect(find.text('/ 33'), findsOneWidget);

    final tap = find.byKey(const ValueKey('tasbeeh-tap'));
    await tester.tap(tap);
    await tester.tap(tap);
    await tester.tap(tap);
    await tester.pump();
    expect(countText(tester), '3');
    expect(find.text('Today: 3'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(countText(tester), '2');
  });

  testWidgets('reaching the target completes a round', (tester) async {
    await pumpScreen(tester);
    final tap = find.byKey(const ValueKey('tasbeeh-tap'));
    for (var i = 0; i < 33; i++) {
      await tester.tap(tap);
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('SubhanAllah: round complete'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(countText(tester), '0');
    expect(find.text('Rounds: 1'), findsOneWidget);
  });

  testWidgets('reset asks first', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.byKey(const ValueKey('tasbeeh-tap')));
    await tester.pump();
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();
    expect(find.text('Reset counter?'), findsOneWidget);
    await tester.tap(find.text('RESET'));
    await tester.pumpAndSettle();
    expect(countText(tester), '0');
  });

  testWidgets('picker lists counters, selects and adds', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.byTooltip('Counters'));
    await tester.pumpAndSettle();
    expect(find.text('Counters'), findsOneWidget);
    expect(find.text('Durood Sharif'), findsOneWidget);

    await tester.tap(find.text('Astaghfirullah'));
    await tester.pumpAndSettle();
    expect(find.text('Counters'), findsNothing);
    expect(find.byKey(const ValueKey('tasbeeh-name')), findsOneWidget);
    expect(store.active.id, 'astaghfirullah');
    expect(find.text('/ 100'), findsOneWidget);

    await tester.tap(find.byTooltip('Counters'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('tasbeeh-add')));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.byKey(const ValueKey('tasbeeh-field-name')), 'Ya Allah');
    await tester.enterText(
        find.byKey(const ValueKey('tasbeeh-field-target')), '0');
    await tester.tap(find.text('SAVE'));
    await tester.pumpAndSettle();
    expect(store.active.name, 'Ya Allah');
    expect(store.active.target, 0);
    expect(find.text('Ya Allah'), findsWidgets);
  });

  testWidgets('Tasbeeh-e-Fatima chip starts the sequence', (tester) async {
    await pumpScreen(tester);
    await tester.tap(find.byKey(const ValueKey('tasbeeh-fatima')));
    await tester.pump();
    expect(find.text('Tasbeeh-e-Fatima 1/3'), findsOneWidget);
    final tap = find.byKey(const ValueKey('tasbeeh-tap'));
    for (var i = 0; i < 33; i++) {
      await tester.tap(tap);
    }
    await tester.pumpAndSettle();
    expect(find.text('Tasbeeh-e-Fatima 2/3'), findsOneWidget);
    expect(find.text('Alhamdulillah'), findsOneWidget);
  });
}
