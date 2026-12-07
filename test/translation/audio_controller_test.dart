import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/translation/translation_audio.dart';

/// A [VersePlayer] that never touches the platform. Tests drive it with
/// [advance], [complete] and [fail].
class FakeVersePlayer implements VersePlayer {
  final _index = StreamController<int?>.broadcast();
  final _state = StreamController<VersePlayerState>.broadcast();
  List<String> urls = const [];
  int? index;
  bool playing = false, disposed = false, stopped = false;
  double speed = 1;
  Object? loadError;
  final seeks = <int>[];

  @override
  Stream<int?> get indexStream => _index.stream;
  @override
  Stream<VersePlayerState> get stateStream => _state.stream;

  void _emit(VersePlayerPhase phase) =>
      _state.add(VersePlayerState(phase, playing: playing));

  @override
  Future<void> load(List<String> urls, {int initialIndex = 0}) async {
    if (loadError != null) throw loadError!;
    this.urls = urls;
    index = initialIndex;
    _index.add(index);
    _emit(VersePlayerPhase.ready);
  }

  @override
  Future<void> play() async {
    playing = true;
    stopped = false;
    _emit(VersePlayerPhase.ready);
  }

  @override
  Future<void> pause() async {
    playing = false;
    _emit(VersePlayerPhase.ready);
  }

  @override
  Future<void> stop() async {
    playing = false;
    stopped = true;
    _emit(VersePlayerPhase.idle);
  }

  @override
  Future<void> seekToIndex(int i) async {
    seeks.add(i);
    index = i;
    _index.add(i);
  }

  @override
  Future<void> setSpeed(double s) async => speed = s;

  @override
  Future<void> dispose() async => disposed = true;

  /// The current entry finished and the next one starts.
  Future<void> advance() async {
    index = index! + 1;
    _index.add(index);
    await pumpEventQueue();
  }

  /// The last entry finished.
  Future<void> complete() async {
    playing = false;
    _emit(VersePlayerPhase.completed);
    await pumpEventQueue();
  }

  Future<void> fail() async {
    _state.addError(Exception('no internet'));
    await pumpEventQueue();
  }
}

void main() {
  late FakeVersePlayer fake;
  late TranslationAudioController c;
  var created = 0;

  setUp(() {
    created = 0;
    fake = FakeVersePlayer();
    c = TranslationAudioController(
      playerFactory: () {
        created++;
        return fake;
      },
      reciterId: () => 'Alafasy_128kbps',
    );
  });

  group('playlist', () {
    test('Bismillah comes first from ayah 1, except surahs 1 and 9', () {
      final p2 = TranslationAudioController.buildPlaylist(2, 1);
      expect(p2.first, const VerseTrack(2, 1, bismillah: true));
      expect(p2[1], const VerseTrack(2, 1));
      expect(p2.length, 287);
      expect(TranslationAudioController.buildPlaylist(1, 1).first,
          const VerseTrack(1, 1));
      expect(TranslationAudioController.buildPlaylist(1, 1).length, 7);
      expect(TranslationAudioController.buildPlaylist(9, 1).first,
          const VerseTrack(9, 1));
      expect(TranslationAudioController.buildPlaylist(9, 1).length, 129);
    });

    test('starting mid-surah has no Bismillah', () {
      final p = TranslationAudioController.buildPlaylist(2, 255);
      expect(p.first, const VerseTrack(2, 255));
      expect(p.last, const VerseTrack(2, 286));
      expect(p.length, 32);
    });

    test('urls use the everyayah scheme; the Bismillah plays 1:1', () {
      final urls = TranslationAudioController.urlsFor(
          'Husary_128kbps', TranslationAudioController.buildPlaylist(112, 1));
      expect(urls, [
        'https://everyayah.com/data/Husary_128kbps/001001.mp3',
        'https://everyayah.com/data/Husary_128kbps/112001.mp3',
        'https://everyayah.com/data/Husary_128kbps/112002.mp3',
        'https://everyayah.com/data/Husary_128kbps/112003.mp3',
        'https://everyayah.com/data/Husary_128kbps/112004.mp3',
      ]);
    });
  });

  test('no player is created until playing', () async {
    expect(created, 0);
    expect(c.isActive, isFalse);
    c.dispose();
    expect(created, 0);
  });

  test('playFrom loads, plays and reports the current ayah', () async {
    final states = <RecitationStatus>[];
    c.addListener(() => states.add(c.status));
    await c.playFrom(2, 5);
    expect(created, 1);
    expect(fake.urls.first,
        'https://everyayah.com/data/Alafasy_128kbps/002005.mp3');
    expect(fake.playing, isTrue);
    expect(c.currentAyah, 5);
    expect(c.status, RecitationStatus.playing);
    expect(states.first, RecitationStatus.loading);
    await fake.advance();
    expect(c.currentAyah, 6);
  });

  test('the Bismillah counts as ayah 1', () async {
    await c.playFrom(36, 1);
    expect(c.currentTrack!.bismillah, isTrue);
    expect(c.currentAyah, 1);
    await fake.advance();
    expect(c.currentTrack, const VerseTrack(36, 1));
  });

  test('next and previous', () async {
    await c.playFrom(2, 5);
    await c.next();
    expect(c.currentAyah, 6);
    expect(fake.seeks.last, 1);
    await c.previous();
    await c.previous();
    expect(c.currentAyah, 4); // before the playlist start: reloads
    expect(fake.urls.first.endsWith('002004.mp3'), isTrue);
    await c.playFrom(2, 1);
    await c.next();
    expect(c.currentTrack, const VerseTrack(2, 2));
    await c.previous();
    await c.previous();
    expect(c.currentTrack!.bismillah, isTrue);
  });

  test('repeat ×3 recites each verse three times', () async {
    c.setRepeat(3);
    await c.playFrom(2, 10);
    await fake.advance(); // 10 done once -> back to 10
    expect(c.currentAyah, 10);
    expect(fake.index, 0);
    await fake.advance(); // twice
    expect(c.currentAyah, 10);
    await fake.advance(); // three times -> 11
    expect(c.currentAyah, 11);
    expect(fake.seeks, [0, 0]);
  });

  test('repeat forever never moves on; ×1 always does', () async {
    c.setRepeat(0);
    await c.playFrom(2, 10);
    for (var i = 0; i < 10; i++) {
      await fake.advance();
    }
    expect(c.currentAyah, 10);
    c.setRepeat(1);
    await fake.advance();
    expect(c.currentAyah, 11);
  });

  test('repeat also applies to the last verse', () async {
    c.setRepeat(3);
    await c.playFrom(2, 286);
    await fake.complete();
    expect(fake.seeks, [0]);
    expect(fake.playing, isTrue);
    await fake.complete();
    await fake.complete();
    expect(c.status, RecitationStatus.idle);
    expect(c.isActive, isTrue); // the bar stays open
  });

  test('pause, resume and speed', () async {
    await c.playFrom(1, 1);
    await c.pause();
    expect(c.status, RecitationStatus.paused);
    expect(fake.playing, isFalse);
    await c.togglePlay();
    expect(c.status, RecitationStatus.playing);
    expect(fake.playing, isTrue);
    await c.setSpeed(1.25);
    expect(fake.speed, 1.25);
    expect(c.speed, 1.25);
  });

  test('load failure reports the offline message', () async {
    fake.loadError = Exception('SocketException');
    await c.playFrom(2, 1);
    expect(c.status, RecitationStatus.error);
    expect(c.error, kRecitationOfflineMessage);
  });

  test('playback error reports the offline message', () async {
    await c.playFrom(2, 1);
    await fake.fail();
    expect(c.status, RecitationStatus.error);
    expect(c.error, kRecitationOfflineMessage);
    expect(fake.stopped, isTrue);
  });

  test('stop closes; dispose releases the player', () async {
    await c.playFrom(2, 3);
    await c.stop();
    expect(c.isActive, isFalse);
    expect(c.currentAyah, isNull);
    expect(fake.stopped, isTrue);
    c.dispose();
    await pumpEventQueue();
    expect(fake.disposed, isTrue);
  });
}
