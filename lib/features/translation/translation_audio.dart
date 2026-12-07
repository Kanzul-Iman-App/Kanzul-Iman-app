import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../../data/app_state.dart';
import '../../data/audio_focus.dart';
import '../../data/surah_meta.dart';
import '../../reader/recitation.dart';

/// What a [VersePlayer] is doing.
enum VersePlayerPhase { idle, loading, ready, completed }

/// A snapshot of a [VersePlayer]'s state.
@immutable
class VersePlayerState {
  final VersePlayerPhase phase;
  final bool playing;
  const VersePlayerState(this.phase, {this.playing = false});
}

/// The audio back end of [TranslationAudioController]: a playlist player.
/// [JustAudioVersePlayer] is the real one; tests use a fake so that nothing
/// touches the platform.
abstract class VersePlayer {
  /// The index of the playlist entry being played.
  Stream<int?> get indexStream;

  /// Phase and playing changes. Errors (such as no internet, during loading
  /// or playback) arrive as stream errors.
  Stream<VersePlayerState> get stateStream;

  /// Loads [urls] as the playlist, ready at [initialIndex]. Throws when the
  /// audio cannot be loaded.
  Future<void> load(List<String> urls, {int initialIndex = 0});
  Future<void> play();
  Future<void> pause();
  Future<void> stop();

  /// Jumps to the start of playlist entry [index].
  Future<void> seekToIndex(int index);
  Future<void> setSpeed(double speed);
  Future<void> dispose();
}

/// [VersePlayer] on top of just_audio.
class JustAudioVersePlayer implements VersePlayer {
  JustAudioVersePlayer() {
    _subs
      ..add(_p.playerStateStream.listen((s) => _state.add(toState(s)),
          onError: _state.addError))
      // just_audio 0.10 reports playback errors (such as a dropped
      // connection) on errorStream, not on the state streams.
      ..add(_p.errorStream.listen(_state.addError));
  }

  final AudioPlayer _p = AudioPlayer();
  final _state = StreamController<VersePlayerState>.broadcast();
  final List<StreamSubscription<Object?>> _subs = [];

  @override
  Stream<int?> get indexStream => _p.currentIndexStream;

  @override
  Stream<VersePlayerState> get stateStream => _state.stream;

  /// Maps a just_audio state to a [VersePlayerState].
  static VersePlayerState toState(PlayerState s) => VersePlayerState(
            switch (s.processingState) {
              ProcessingState.idle => VersePlayerPhase.idle,
              ProcessingState.loading ||
              ProcessingState.buffering =>
                VersePlayerPhase.loading,
              ProcessingState.ready => VersePlayerPhase.ready,
              ProcessingState.completed => VersePlayerPhase.completed,
            },
            playing: s.playing,
          );

  @override
  Future<void> load(List<String> urls, {int initialIndex = 0}) async {
    await _p.stop();
    await _p.setAudioSources(
      [for (final u in urls) AudioSource.uri(Uri.parse(u))],
      initialIndex: initialIndex,
      preload: true,
    );
  }

  @override
  Future<void> play() async => unawaited(_p.play());

  @override
  Future<void> pause() => _p.pause();

  @override
  Future<void> stop() => _p.stop();

  @override
  Future<void> seekToIndex(int index) => _p.seek(Duration.zero, index: index);

  @override
  Future<void> setSpeed(double speed) => _p.setSpeed(speed);

  @override
  Future<void> dispose() async {
    for (final s in _subs) {
      await s.cancel();
    }
    await _p.dispose();
    await _state.close();
  }
}

/// Creates the player the translation reader uses. Tests replace it with a
/// fake.
VersePlayer Function() createVersePlayer = JustAudioVersePlayer.new;

/// One playlist entry: an ayah, or the Bismillah recited before ayah 1.
@immutable
class VerseTrack {
  final int surah, ayah;

  /// True for the Bismillah (recited as 1:1) that opens [ayah] 1 of [surah].
  final bool bismillah;
  const VerseTrack(this.surah, this.ayah, {this.bismillah = false});

  /// The surah and ayah whose audio file this entry plays.
  (int, int) get audioVerse => bismillah ? (1, 1) : (surah, ayah);

  @override
  bool operator ==(Object other) =>
      other is VerseTrack &&
      other.surah == surah &&
      other.ayah == ayah &&
      other.bismillah == bismillah;

  @override
  int get hashCode => Object.hash(surah, ayah, bismillah);

  @override
  String toString() => bismillah ? 'bismillah($surah)' : '$surah:$ayah';
}

/// Recitation status shown by the mini player.
enum RecitationStatus { idle, loading, playing, paused, error }

/// Repeat options: how many times each verse is recited; 0 means forever.
const kRepeatOptions = [1, 3, 5, 0];

/// Playback speeds offered.
const kSpeedOptions = [0.75, 1.0, 1.25, 1.5];

/// Message shown when the recitation cannot be loaded.
const kRecitationOfflineMessage = 'Recitation needs an internet connection';

/// Plays a surah verse by verse for the translation reader, using the
/// reciter chosen in the settings and the same everyayah.com files as the
/// Mushaf reader.
class TranslationAudioController extends ChangeNotifier {
  TranslationAudioController({
    VersePlayer Function()? playerFactory,
    String Function()? reciterId,
  })  : _factory = playerFactory ?? createVersePlayer,
        _reciterId = reciterId ?? (() => AppState.instance.reciter.id);

  final VersePlayer Function() _factory;
  final String Function() _reciterId;
  VersePlayer? _player;
  final List<StreamSubscription<Object?>> _subs = [];

  /// The surah being recited; null when the player is closed.
  int? surah;
  List<VerseTrack> playlist = const [];
  int? _index;
  RecitationStatus status = RecitationStatus.idle;

  /// Set when loading or playback failed.
  String? error;

  /// Times each verse is recited ([kRepeatOptions]; 0 means forever).
  int repeat = 1;
  double speed = 1.0;

  /// Whether the reader scrolls to follow the recited verse.
  bool follow = true;

  int _timesPlayed = 1; // of the current verse, including this one
  int? _seeking; // index we asked the player to jump to
  int _loadId = 0;
  bool _disposed = false;

  /// The verse being recited (the Bismillah counts as ayah 1).
  int? get currentAyah =>
      _index == null || _index! >= playlist.length ? null : playlist[_index!].ayah;

  VerseTrack? get currentTrack =>
      _index == null || _index! >= playlist.length ? null : playlist[_index!];

  /// Whether the mini player is shown.
  bool get isActive => surah != null;
  bool get isPlaying => status == RecitationStatus.playing;

  /// The playlist for [surah] starting at [fromAyah]: the Bismillah comes
  /// first when starting at ayah 1 of any surah except Al-Fatihah (whose 1:1
  /// is the Bismillah) and At-Tawbah, as in the Mushaf reader.
  static List<VerseTrack> buildPlaylist(int surah, int fromAyah) {
    final count = kSurahs[surah - 1].ayahs;
    return [
      if (fromAyah == 1 && surah != 1 && surah != 9)
        VerseTrack(surah, 1, bismillah: true),
      for (var a = fromAyah; a <= count; a++) VerseTrack(surah, a),
    ];
  }

  static List<String> urlsFor(String reciter, List<VerseTrack> tracks) => [
        for (final t in tracks)
          Recitation.verseUrl(reciter, t.audioVerse.$1, t.audioVerse.$2),
      ];

  VersePlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final p = _factory();
    _subs
      ..add(p.indexStream.listen(_onIndex, onError: _onError))
      ..add(p.stateStream.listen(_onState, onError: _onError));
    return _player = p;
  }

  /// Starts reciting [surah] from [ayah] to the end of the surah.
  Future<void> playFrom(int surah, int ayah) async {
    final p = _ensurePlayer();
    _claimFocus();
    final id = ++_loadId;
    this.surah = surah;
    playlist = buildPlaylist(surah, ayah);
    _index = 0;
    _seeking = null;
    _timesPlayed = 1;
    error = null;
    status = RecitationStatus.loading;
    notifyListeners();
    try {
      await p.load(urlsFor(_reciterId(), playlist));
      if (id != _loadId || _disposed) return; // superseded meanwhile
      await p.setSpeed(speed);
      if (id != _loadId || _disposed) return;
      status = RecitationStatus.playing;
      notifyListeners();
      await p.play();
    } catch (e) {
      if (id == _loadId && !_disposed) _onError(e);
    }
  }

  Future<void> pause() async {
    if (_player == null || status != RecitationStatus.playing) return;
    status = RecitationStatus.paused;
    notifyListeners();
    await _player!.pause();
  }

  /// Resumes, or starts again from the current verse after the end or an
  /// error.
  Future<void> resume() async {
    final s = surah;
    if (s == null) return;
    if (status == RecitationStatus.paused && _player != null) {
      _claimFocus();
      status = RecitationStatus.playing;
      notifyListeners();
      await _player!.play();
    } else if (status == RecitationStatus.idle ||
        status == RecitationStatus.error) {
      await playFrom(s, currentAyah ?? 1);
    }
  }

  /// Takes the audio focus, pausing the Mushaf recitation if it plays.
  void _claimFocus() => AudioFocus.instance.claim(this, interrupt);

  /// Pauses for another player (the Mushaf reader): pauses when playing, and
  /// cancels a load in progress (the bar stays open; play starts again at the
  /// current verse).
  void interrupt() {
    if (_disposed) return;
    if (status == RecitationStatus.playing) {
      pause().ignore();
    } else if (status == RecitationStatus.loading) {
      _loadId++;
      status = RecitationStatus.idle;
      notifyListeners();
      _player?.stop().ignore();
    }
  }

  Future<void> togglePlay() => isPlaying ? pause() : resume();

  /// Jumps to the next verse, if any.
  Future<void> next() async {
    final a = currentAyah;
    if (a == null) return;
    await _goToAyah(a + 1);
  }

  /// Jumps to the previous verse (or the start of ayah 1).
  Future<void> previous() async {
    final a = currentAyah;
    if (a == null) return;
    await _goToAyah(a <= 1 ? 1 : a - 1);
  }

  Future<void> _goToAyah(int ayah) async {
    final s = surah;
    if (s == null) return;
    var i = playlist.indexWhere((t) => t.ayah == ayah);
    if (i < 0) {
      // Before the start of the loaded playlist, or out of the surah.
      if (ayah >= 1 && ayah <= kSurahs[s - 1].ayahs) await playFrom(s, ayah);
      return;
    }
    if (status == RecitationStatus.idle || status == RecitationStatus.error) {
      await playFrom(s, ayah);
      return;
    }
    _index = i;
    _timesPlayed = 1;
    notifyListeners();
    await _seek(i);
  }

  /// Jumps the player to [i]; index events for other entries are ignored
  /// until the jump is done.
  Future<void> _seek(int i) async {
    final p = _player;
    if (p == null) return;
    _seeking = i;
    try {
      await p.seekToIndex(i);
    } finally {
      if (_seeking == i) _seeking = null;
    }
  }

  void setRepeat(int times) {
    repeat = times;
    _timesPlayed = 1;
    notifyListeners();
  }

  Future<void> setSpeed(double value) async {
    speed = value;
    notifyListeners();
    await _player?.setSpeed(value);
  }

  void setFollow(bool value) {
    follow = value;
    notifyListeners();
  }

  /// Stops and closes the mini player.
  Future<void> stop() async {
    _loadId++;
    surah = null;
    playlist = const [];
    _index = null;
    status = RecitationStatus.idle;
    error = null;
    notifyListeners();
    await _player?.stop();
  }

  bool _repeatCurrent() =>
      currentTrack != null &&
      !currentTrack!.bismillah &&
      (repeat == 0 || _timesPlayed < repeat);

  void _onIndex(int? i) {
    if (i == null || surah == null || _disposed) return;
    if (_seeking != null) {
      if (i != _seeking) return; // stale event from before the jump
      if (_index != i) {
        _index = i;
        notifyListeners();
      }
      return;
    }
    if (i == _index) return;
    if (_index != null && i == _index! + 1 && _repeatCurrent()) {
      // Natural move to the next verse: recite this one again first.
      _timesPlayed++;
      _seek(_index!).ignore();
      return;
    }
    _index = i;
    _timesPlayed = 1;
    notifyListeners();
  }

  void _onState(VersePlayerState s) {
    if (surah == null || _disposed) return;
    if (s.phase == VersePlayerPhase.completed) {
      if (_repeatCurrent()) {
        _timesPlayed++;
        _seek(_index!).then((_) => _player?.play()).ignore();
        return;
      }
      if (status != RecitationStatus.idle) {
        status = RecitationStatus.idle;
        notifyListeners();
      }
      return;
    }
    final next = switch (s.phase) {
      VersePlayerPhase.loading when status != RecitationStatus.paused =>
        RecitationStatus.loading,
      VersePlayerPhase.ready =>
        s.playing ? RecitationStatus.playing : status,
      // The player dropped to idle on its own while playing (not through
      // stop): playback failed.
      VersePlayerPhase.idle when status == RecitationStatus.playing =>
        RecitationStatus.error,
      _ => status,
    };
    if (next == RecitationStatus.error && status != RecitationStatus.error) {
      _onError(StateError('player went idle while playing'));
      return;
    }
    if (next != status && status != RecitationStatus.error) {
      status = next;
      notifyListeners();
    }
  }

  void _onError(Object e, [StackTrace? st]) {
    if (_disposed) return;
    debugPrint('Translation recitation error: $e');
    error = kRecitationOfflineMessage;
    status = RecitationStatus.error;
    _loadId++;
    notifyListeners();
    _player?.stop();
  }

  @override
  void dispose() {
    _disposed = true;
    AudioFocus.instance.release(this);
    _loadId++;
    for (final s in _subs) {
      s.cancel();
    }
    final p = _player;
    _player = null;
    if (p != null) {
      p.stop().whenComplete(p.dispose).ignore();
    }
    super.dispose();
  }
}
