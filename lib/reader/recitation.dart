import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../data/app_state.dart';
import '../data/audio_focus.dart';
import '../data/quran_repo.dart';

/// Streams the recitation of one Mushaf page, ayah by ayah, from
/// everyayah.com. Calls [onPageFinished] when the last ayah has played.
class Recitation extends ChangeNotifier {
  final AudioPlayer _player = AudioPlayer();
  late final StreamSubscription<PlayerState> _sub;
  late final StreamSubscription<PlayerException> _errors;

  int? playingPage;
  bool loading = false;
  String? error;
  bool _completedHandled = false;

  void Function(int page)? onPageFinished;

  Recitation() {
    _sub = _player.playerStateStream.listen((s) {
      if (s.processingState == ProcessingState.completed &&
          playingPage != null &&
          !_completedHandled) {
        _completedHandled = true;
        final finished = playingPage!;
        onPageFinished?.call(finished);
      }
      notifyListeners();
    }, onError: (Object e, StackTrace st) {
      _fail(e);
    });
    // just_audio 0.10 reports playback errors here, not on the state stream.
    _errors = _player.errorStream.listen((e) {
      if (playingPage != null) _fail(e);
    });
  }

  bool get isActive => playingPage != null;

  /// The everyayah.com address of one ayah's recitation by [reciter].
  static String verseUrl(String reciter, int s, int a) => _url(reciter, s, a);

  static String _url(String reciter, int s, int a) =>
      'https://everyayah.com/data/$reciter/'
      '${s.toString().padLeft(3, '0')}${a.toString().padLeft(3, '0')}.mp3';

  Future<void> playPage(MushafPageData page) async {
    final reciter = AppState.instance.reciter.id;
    // Only one recitation at a time: the translation reader's pauses.
    AudioFocus.instance.claim(this, () {
      if (playingPage != null) stop();
    });
    playingPage = page.number;
    loading = true;
    error = null;
    _completedHandled = false;
    notifyListeners();

    final sources = <AudioSource>[];
    for (final (s, a) in page.recitedAyahs) {
      if (a == 1 && s != 1 && s != 9) {
        sources.add(AudioSource.uri(Uri.parse(_url(reciter, 1, 1))));
      }
      sources.add(AudioSource.uri(Uri.parse(_url(reciter, s, a))));
    }
    try {
      await _player.stop();
      await _player.setAudioSources(sources, preload: true);
      if (playingPage != page.number) return; // superseded meanwhile
      loading = false;
      notifyListeners();
      unawaited(_player.play());
    } catch (e) {
      if (playingPage == page.number) _fail(e);
    }
  }

  void _fail(Object e) {
    debugPrint('Recitation error: $e');
    error = 'Could not play the recitation. Please check your internet '
        'connection.';
    playingPage = null;
    loading = false;
    _player.stop();
    notifyListeners();
  }

  Future<void> stop() async {
    playingPage = null;
    loading = false;
    notifyListeners();
    await _player.stop();
  }

  @override
  void dispose() {
    AudioFocus.instance.release(this);
    _sub.cancel();
    _errors.cancel();
    _player.dispose();
    super.dispose();
  }
}
