import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/main.dart';
import 'package:holy_quran/screens/splash_screen.dart';

void main() {
  group('startupReady', () {
    test('a failing loader is logged and skipped; the others still run',
        () async {
      var ran = 0;
      Future<void> ok() async => ran++;
      await startupReady([
        ('ok 1', ok),
        ('async error', () async => throw StateError('broken')),
        ('sync error', () => throw StateError('broken sync')),
        ('ok 2', ok),
      ]);
      expect(ran, 2);
    });

    test('a loader that never finishes cannot block start-up', () async {
      final never = Completer<void>();
      final sw = Stopwatch()..start();
      await startupReady([
        ('hangs', () => never.future),
      ], timeout: const Duration(milliseconds: 100));
      expect(sw.elapsed, lessThan(const Duration(seconds: 5)));
    });

    test('completes normally when every loader succeeds', () async {
      await expectLater(
        startupReady([('a', () async {}), ('b', () async {})]),
        completes,
      );
    });
  });

  testWidgets('the splash moves on even when loading failed', (tester) async {
    final loading = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(
          ready: loading.future,
          next: (_) => const Scaffold(body: Text('next screen')),
        ),
      ),
    );
    loading.completeError(StateError('load failed'));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('next screen'), findsOneWidget);
  });
}
