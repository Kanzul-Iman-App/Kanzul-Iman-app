import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/tasbeeh/tasbeeh_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final store = TasbeehStore.instance;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    store.now = () => DateTime(2026, 12, 7, 10);
    await store.load();
  });

  test('seeds the six presets', () {
    expect(store.counters.map((c) => c.name), [
      'SubhanAllah',
      'Alhamdulillah',
      'Allahu Akbar',
      'La ilaha illallah',
      'Astaghfirullah',
      'Durood Sharif',
    ]);
    expect(store.counters.map((c) => c.target), [33, 33, 34, 100, 100, 100]);
    expect(store.counters.first.arabic, 'سُبْحَانَ اللّٰهِ');
    expect(store.active.id, 'subhanallah');
    expect(store.fatimaMode, isFalse);
    expect(store.vibrate, isTrue);
    expect(store.todayCount, 0);
  });

  test('increment completes a round at the target', () {
    for (var i = 0; i < 32; i++) {
      expect(store.increment(), TapResult.counted);
    }
    expect(store.active.count, 32);
    expect(store.increment(), TapResult.roundComplete);
    expect(store.active.count, 0);
    expect(store.active.rounds, 1);
    expect(store.active.total, 33);
    expect(store.todayCount, 33);
  });

  test('decrement does not go below zero', () {
    store.decrement();
    expect(store.active.count, 0);
    store.increment();
    store.increment();
    store.decrement();
    expect(store.active.count, 1);
    expect(store.active.total, 1);
    expect(store.todayCount, 1);
    store.decrement();
    store.decrement();
    expect(store.active.count, 0);
    expect(store.todayCount, 0);
  });

  test('reset sets the current round to zero', () {
    for (var i = 0; i < 5; i++) {
      store.increment();
    }
    store.resetCurrent();
    expect(store.active.count, 0);
    expect(store.active.total, 5);
  });

  test('today count resets on a new day', () {
    store.increment();
    store.select('durood');
    store.increment();
    expect(store.todayCount, 2);
    store.now = () => DateTime(2026, 12, 8, 6);
    expect(store.todayCount, 0);
    store.increment();
    expect(store.todayCount, 1);
  });

  test('Tasbeeh-e-Fatima advances 33/33/34', () {
    store.select('durood');
    store.setFatimaMode(true);
    expect(store.active.id, 'subhanallah');
    expect(store.activeTarget, 33);
    for (var i = 0; i < 32; i++) {
      store.increment();
    }
    expect(store.increment(), TapResult.roundComplete);
    expect(store.fatimaStep, 1);
    expect(store.active.id, 'alhamdulillah');
    for (var i = 0; i < 33; i++) {
      store.increment();
    }
    expect(store.active.id, 'allahu_akbar');
    expect(store.activeTarget, 34);
    for (var i = 0; i < 33; i++) {
      expect(store.increment(), TapResult.counted);
    }
    expect(store.increment(), TapResult.sequenceComplete);
    expect(store.fatimaStep, 0);
    expect(store.active.id, 'subhanallah');
    expect(store.todayCount, 100);

    // Selecting a counter leaves the sequence.
    store.select('durood');
    expect(store.fatimaMode, isFalse);
    expect(store.active.id, 'durood');
  });

  test('custom counters: add, edit, delete', () {
    final c = store.add(name: ' Ya Allah ', arabic: 'يَا اللّٰهُ', target: 11);
    expect(store.counters.length, 7);
    expect(store.active.id, c.id);
    expect(c.name, 'Ya Allah');
    for (var i = 0; i < 11; i++) {
      store.increment();
    }
    expect(c.rounds, 1);

    store.edit(c.id, name: 'Ya Rahman', target: 0);
    expect(c.name, 'Ya Rahman');
    expect(c.arabic, '');
    expect(c.hasTarget, isFalse);
    for (var i = 0; i < 50; i++) {
      expect(store.increment(), TapResult.counted);
    }
    expect(c.count, 50);

    // Presets can't be edited or deleted.
    store.edit('subhanallah', name: 'X', target: 1);
    store.delete('subhanallah');
    expect(store.byId('subhanallah')!.name, 'SubhanAllah');

    store.delete(c.id);
    expect(store.counters.length, 6);
    expect(store.active.id, 'subhanallah');
  });

  test('persists and reloads', () async {
    final c = store.add(name: 'Custom', target: 7);
    for (var i = 0; i < 9; i++) {
      store.increment();
    }
    store.setVibrate(false);
    store.select('allahu_akbar');
    store.increment();
    store.setFatimaMode(true);
    store.increment();

    final p = await SharedPreferences.getInstance();
    expect(p.getKeys().every((k) => k.startsWith('tasbeeh.')), isTrue);

    // Reload from what was saved.
    SharedPreferences.setMockInitialValues({
      for (final k in p.getKeys()) k: p.get(k)!,
    });
    await store.load();
    final r = store.byId(c.id)!;
    expect(r.name, 'Custom');
    expect(r.target, 7);
    expect(r.count, 2);
    expect(r.rounds, 1);
    expect(r.total, 9);
    expect(store.vibrate, isFalse);
    expect(store.fatimaMode, isTrue);
    expect(store.fatimaStep, 0);
    expect(store.active.id, 'subhanallah');
    expect(store.active.count, 1);
    expect(store.todayCount, 11);
    store.setFatimaMode(false);
    expect(store.active.id, 'allahu_akbar');
    expect(store.active.total, 1);
  });

  test('corrupt data falls back to presets', () async {
    SharedPreferences.setMockInitialValues({
      TasbeehStore.kCounters: '{not json',
      TasbeehStore.kActive: 'missing',
      TasbeehStore.kToday: '[1,2]',
    });
    await store.load();
    expect(store.counters.length, 6);
    expect(store.active.id, 'subhanallah');
    expect(store.todayCount, 0);

    SharedPreferences.setMockInitialValues({
      TasbeehStore.kCounters: jsonEncode([
        {'id': 1, 'name': null}
      ]),
    });
    await store.load();
    expect(store.counters.length, 6);

    SharedPreferences.setMockInitialValues({TasbeehStore.kCounters: '[]'});
    await store.load();
    expect(store.counters.length, 6);
  });
}
