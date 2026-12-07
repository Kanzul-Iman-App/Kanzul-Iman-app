import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/namaz/qaza_calculator.dart';
import 'package:holy_quran/features/namaz/qaza_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final store = QazaStore.instance;
  var today = DateTime(2026, 12, 7, 10);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await store.load();
    today = DateTime(2026, 12, 7, 10);
    store.now = () => today;
  });

  test('no plan at first', () {
    expect(store.hasPlan, isFalse);
    expect(store.totalInitial, 0);
    expect(store.progress, 0);
    expect(store.markMadeUp(QazaPrayer.fajr), isFalse);
    expect(store.markDayMadeUp(), isEmpty);
  });

  test('plan from an estimate, +1 and -1', () {
    store.setPlanFromEstimate(const QazaEstimate(days: 10, fasts: 30));
    expect(store.hasPlan, isTrue);
    expect(store.remaining(QazaPrayer.witr), 10);
    expect(store.totalInitial, 60);
    expect(store.fastsRemaining, 30);

    expect(store.markMadeUp(QazaPrayer.fajr), isTrue);
    expect(store.remaining(QazaPrayer.fajr), 9);
    expect(store.madeUp(QazaPrayer.fajr), 1);
    expect(store.totalMadeUp, 1);
    expect(store.madeUpOn(today), 1);

    expect(store.undoMadeUp(QazaPrayer.fajr), isTrue);
    expect(store.remaining(QazaPrayer.fajr), 10);
    expect(store.madeUpOn(today), 0);
    expect(store.undoMadeUp(QazaPrayer.fajr), isFalse);
  });

  test('remaining never goes below zero', () {
    store.setPlan({QazaPrayer.asr: 1});
    expect(store.markMadeUp(QazaPrayer.asr), isTrue);
    expect(store.markMadeUp(QazaPrayer.asr), isFalse);
    expect(store.remaining(QazaPrayer.asr), 0);
    expect(store.remaining(QazaPrayer.isha), 0);
    expect(store.progress, 1);
  });

  test('a full day marks one of each remaining prayer', () {
    store.setPlan({
      for (final p in QazaPrayer.values) p: 2,
      QazaPrayer.witr: 0,
    });
    final marked = store.markDayMadeUp();
    expect(marked.length, 5);
    expect(marked, isNot(contains(QazaPrayer.witr)));
    for (final p in QazaPrayer.values.take(5)) {
      expect(store.remaining(p), 1);
    }
    expect(store.madeUpOn(today), 5);
  });

  test('this week sums the last seven days', () {
    store.setPlanFromEstimate(const QazaEstimate(days: 100));
    store.markDayMadeUp(); // 6 today
    today = DateTime(2026, 12, 10, 9);
    store.markMadeUp(QazaPrayer.fajr);
    expect(store.thisWeek, 7);
    today = DateTime(2026, 12, 14, 9);
    expect(store.thisWeek, 1); // 7 Dec has dropped out
  });

  test('editing keeps progress but clamps it; recalculating resets it', () {
    store.setPlanFromEstimate(const QazaEstimate(days: 5, fasts: 4));
    store.markDayMadeUp();
    store.markDayMadeUp();
    store.markDayMadeUp();
    store.markFastMadeUp();
    store.markFastMadeUp();
    store.setPlan({for (final p in QazaPrayer.values) p: 2}, fasts: 1);
    expect(store.madeUp(QazaPrayer.zuhr), 2);
    expect(store.remaining(QazaPrayer.zuhr), 0);
    expect(store.fastsMadeUp, 1);
    store.setPlanFromEstimate(const QazaEstimate(days: 8));
    expect(store.madeUp(QazaPrayer.zuhr), 0);
    expect(store.remaining(QazaPrayer.zuhr), 8);
    expect(store.fasts, 0);
  });

  test('fasts +1 and -1', () {
    store.setPlan(const {}, fasts: 2);
    expect(store.markFastMadeUp(), isTrue);
    expect(store.markFastMadeUp(), isTrue);
    expect(store.markFastMadeUp(), isFalse);
    expect(store.fastsRemaining, 0);
    expect(store.undoFastMadeUp(), isTrue);
    expect(store.fastsRemaining, 1);
  });

  test('persists and reloads, separate from namaz.days', () async {
    store.setPlanFromEstimate(const QazaEstimate(days: 20, fasts: 30));
    store.markMadeUp(QazaPrayer.isha);
    store.markFastMadeUp();
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(QazaStore.key), isNotNull);
    expect(prefs.getString('namaz.days'), isNull);

    await store.load();
    expect(store.hasPlan, isTrue);
    expect(store.remaining(QazaPrayer.isha), 19);
    expect(store.remaining(QazaPrayer.fajr), 20);
    expect(store.fastsRemaining, 29);
    expect(store.madeUpOn(today), 1);
  });

  test('reset removes the plan', () async {
    store.setPlanFromEstimate(const QazaEstimate(days: 3));
    store.reset();
    expect(store.hasPlan, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(QazaStore.key), isNull);
    await store.load();
    expect(store.hasPlan, isFalse);
  });

  test('corrupt data gives an empty plan', () async {
    for (final raw in [
      'not json',
      '[1,2,3]',
      jsonEncode({
        'initial': [1, 2],
        'done': [0, 0],
      }),
      jsonEncode({'initial': 'x'}),
      jsonEncode({
        'initial': [1, 1, 1, 1, 1, 1],
        'done': [0, 0, 0, 0, 0, 0],
        'history': {'2026-12-07': 'many'},
      }),
    ]) {
      SharedPreferences.setMockInitialValues({QazaStore.key: raw});
      await store.load();
      expect(store.hasPlan, isFalse, reason: raw);
      expect(store.totalInitial, 0);
      expect(store.thisWeek, 0);
    }
  });

  test('negative saved values are read as zero', () async {
    SharedPreferences.setMockInitialValues({
      QazaStore.key: jsonEncode({
        'v': 1,
        'initial': [5, -1, 5, 5, 5, 5],
        'done': [-3, 0, 0, 0, 0, 0],
        'fasts': -4,
        'fastsDone': 0,
      }),
    });
    await store.load();
    expect(store.hasPlan, isTrue);
    expect(store.remaining(QazaPrayer.fajr), 5);
    expect(store.remaining(QazaPrayer.zuhr), 0);
    expect(store.fasts, 0);
  });
}
