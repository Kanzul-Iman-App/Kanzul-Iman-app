import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/namaz/namaz_store.dart';
import 'package:holy_quran/features/namaz/namaz_tracker_screen.dart';
import 'package:holy_quran/features/namaz/qaza_calculator.dart';
import 'package:holy_quran/features/namaz/qaza_form.dart';
import 'package:holy_quran/features/namaz/qaza_screen.dart';
import 'package:holy_quran/features/namaz/qaza_store.dart';
import 'package:holy_quran/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

String textOf(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(ValueKey(key))).data!;

void main() {
  final store = QazaStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    store.now = () => DateTime(2026, 12, 7, 10);
  });

  Future<void> pumpScreen(WidgetTester tester, [Widget? home]) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(home ?? const QazaScreen()));
    await tester.pumpAndSettle();
  }

  Future<void> show(WidgetTester tester, Finder f) async {
    final list = find.byType(Scrollable).first;
    if (f.evaluate().isEmpty) {
      try {
        await tester.scrollUntilVisible(
          f,
          150,
          scrollable: list,
          maxScrolls: 30,
        );
      } on StateError {
        await tester.scrollUntilVisible(
          f,
          -150,
          scrollable: list,
          maxScrolls: 60,
        );
      }
    }
    await tester.ensureVisible(f);
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final f = find.byKey(ValueKey(key));
    await show(tester, f);
    await tester.pumpAndSettle();
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> clearSnack(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  testWidgets('calculate by time missed, then +1, undo, -1 and full day', (
    tester,
  ) async {
    await pumpScreen(tester);
    expect(find.text('What is Qaza Umri?'), findsOneWidget);
    expect(find.textContaining('Ask a scholar'), findsOneWidget);

    await tapKey(tester, 'qaza-calculate');
    expect(find.text('Qaza calculator'), findsOneWidget);
    await tapKey(tester, 'qaza-method-false');
    await tester.enterText(find.byKey(const ValueKey('qaza-years')), '2');
    await show(tester, find.byKey(const ValueKey('qaza-ramadans')));
    await tester.enterText(find.byKey(const ValueKey('qaza-ramadans')), '2');
    await tester.pumpAndSettle();
    await show(tester, find.byKey(const ValueKey('qaza-estimate-days')));
    expect(textOf(tester, 'qaza-estimate-days'), '730 days of salah');
    expect(textOf(tester, 'qaza-estimate-fasts'), '60 fasts');
    await tapKey(tester, 'qaza-save');

    expect(store.hasPlan, isTrue);
    expect(textOf(tester, 'qaza-remaining-fajr'), '730 remaining of 730');
    expect(textOf(tester, 'qaza-total'), '0 of 4,380 made up');

    await tapKey(tester, 'qaza-plus-fajr');
    expect(textOf(tester, 'qaza-remaining-fajr'), '729 remaining of 730');
    expect(find.text('Fajr: one qaza made up'), findsOneWidget);

    // Undo from the snackbar.
    await tester.tap(find.text('UNDO'));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'qaza-remaining-fajr'), '730 remaining of 730');
    await clearSnack(tester);

    // +1 then long-press to take it back.
    await tapKey(tester, 'qaza-plus-asr');
    expect(textOf(tester, 'qaza-remaining-asr'), '729 remaining of 730');
    await tester.longPress(find.byKey(const ValueKey('qaza-plus-asr')));
    await tester.pumpAndSettle();
    expect(textOf(tester, 'qaza-remaining-asr'), '730 remaining of 730');
    await clearSnack(tester);

    await tapKey(tester, 'qaza-day');
    for (final p in QazaPrayer.values) {
      await show(tester, find.byKey(ValueKey('qaza-remaining-${p.name}')));
      expect(
        textOf(tester, 'qaza-remaining-${p.name}'),
        '729 remaining of 730',
      );
    }
    await show(tester, find.byKey(const ValueKey('qaza-total')));
    expect(textOf(tester, 'qaza-total'), '6 of 4,380 made up');
    expect(textOf(tester, 'qaza-week'), 'Today: 6 · This week: 6');

    await tapKey(tester, 'qaza-plus-fasts');
    expect(textOf(tester, 'qaza-fasts-remaining'), '59 remaining of 60');
    await clearSnack(tester);
  });

  testWidgets('calculate from date of birth via the date picker', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      QazaCalculatorScreen(today: DateTime(2026, 12, 7)),
    );
    await show(tester, find.textContaining('Choose your date of birth'));
    expect(find.textContaining('Choose your date of birth'), findsOneWidget);
    await tapKey(tester, 'qaza-birth');
    // Switch the picker to text input and type the date.
    await tester.tap(find.byIcon(Icons.edit));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(TextField),
      ),
      '06/01/1990',
    );
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('1 Jun 1990'), findsOneWidget);

    final expected = daysBetween(DateTime(2005, 6, 1), DateTime(2026, 12, 7));
    await show(tester, find.byKey(const ValueKey('qaza-estimate-days')));
    expect(
      textOf(tester, 'qaza-estimate-days'),
      '${qazaFormatCount(expected)} days of salah',
    );

    // A woman: haiz is taken out, so fewer days are owed.
    await tapKey(tester, 'qaza-gender-QazaGender.female');
    await show(tester, find.byKey(const ValueKey('qaza-estimate-days')));
    final female = estimateFromDates(
      birth: DateTime(1990, 6, 1),
      startedPraying: DateTime(2026, 12, 7),
      gender: QazaGender.female,
    );
    expect(
      textOf(tester, 'qaza-estimate-days'),
      '${qazaFormatCount(female.days)} days of salah',
    );
    expect(female.days, lessThan(expected));
  });

  testWidgets('manual entry, persistence, edit and reset', (tester) async {
    await pumpScreen(tester);
    await tapKey(tester, 'qaza-manual');
    await tester.enterText(find.byKey(const ValueKey('qaza-edit-all')), '12');
    await tapKey(tester, 'qaza-edit-apply');
    await tester.enterText(find.byKey(const ValueKey('qaza-edit-witr')), '3');
    await tapKey(tester, 'qaza-edit-save');
    expect(textOf(tester, 'qaza-remaining-zuhr'), '12 remaining of 12');
    expect(textOf(tester, 'qaza-remaining-witr'), '3 remaining of 3');
    expect(find.byKey(const ValueKey('qaza-plus-fasts')), findsNothing);
    await tapKey(tester, 'qaza-plus-witr');
    await clearSnack(tester);

    // Reload from storage and rebuild the screen.
    await store.load();
    await tester.pumpWidget(const SizedBox());
    await pumpScreen(tester);
    expect(textOf(tester, 'qaza-remaining-witr'), '2 remaining of 3');

    // Edit keeps progress.
    await tester.tap(find.byTooltip('Edit plan'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('qaza-edit-witr')), '5');
    await tapKey(tester, 'qaza-edit-save');
    expect(textOf(tester, 'qaza-remaining-witr'), '4 remaining of 5');

    await tester.tap(find.byTooltip('Reset'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('qaza-reset-confirm')));
    await tester.pumpAndSettle();
    expect(store.hasPlan, isFalse);
    expect(find.text('What is Qaza Umri?'), findsOneWidget);
  });

  testWidgets('the Namaz Tracker opens Qaza Umri', (tester) async {
    await NamazStore.instance.load();
    NamazStore.instance.now = () => DateTime(2026, 12, 7, 10);
    // Wider view: the test font is wider than the app's.
    tester.view.physicalSize = const Size(1800, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(const NamazTrackerScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Qaza Umri'));
    await tester.pumpAndSettle();
    expect(find.byType(QazaScreen), findsOneWidget);
  });
}
