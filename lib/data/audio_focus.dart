import 'package:flutter/foundation.dart';

/// Makes sure only one of the app's audio players (the Mushaf page
/// recitation and the translation verse recitation) plays at a time.
///
/// A player calls [claim] when it starts playing; the previous owner's
/// `onLost` callback runs so that it pauses or stops. Pure Dart, so tests can
/// use it without touching platform audio.
class AudioFocus {
  AudioFocus._();
  static final AudioFocus instance = AudioFocus._();

  Object? _owner;
  VoidCallback? _onLost;

  /// The player that has the focus, if any.
  Object? get owner => _owner;

  /// Gives the focus to [owner]. If another player had it, its `onLost`
  /// callback is called (after the focus has moved).
  void claim(Object owner, VoidCallback onLost) {
    if (identical(_owner, owner)) {
      _onLost = onLost;
      return;
    }
    final lost = _onLost;
    _owner = owner;
    _onLost = onLost;
    lost?.call();
  }

  /// Drops the focus if [owner] has it (e.g. when it is disposed).
  void release(Object owner) {
    if (!identical(_owner, owner)) return;
    _owner = null;
    _onLost = null;
  }
}
