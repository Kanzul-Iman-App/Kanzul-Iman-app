import 'dart:async';

import 'progress_store.dart';

/// Decides when a Mushaf page counts as read: when it has stayed on screen
/// for [dwell], or when the reader turns on to the next page after at least
/// [minTurn] on it (so flicking through pages to find one does not count).
class PageReadTracker {
  final Duration dwell;
  final Duration minTurn;
  final void Function(int page) onRead;
  final DateTime Function() _now;

  PageReadTracker({
    void Function(int page)? onRead,
    this.dwell = const Duration(seconds: 3),
    this.minTurn = const Duration(seconds: 1),
    DateTime Function()? now,
  }) : onRead = onRead ?? ReadingProgressStore.instance.recordPage,
       _now = now ?? DateTime.now;

  int? _page;
  DateTime? _shownAt;
  bool _counted = false;
  Timer? _timer;

  /// Call when [page] comes on screen.
  void show(int page) {
    if (page == _page) return;
    final prev = _page, at = _shownAt;
    if (prev != null &&
        !_counted &&
        at != null &&
        page == prev + 1 &&
        _now().difference(at) >= minTurn) {
      onRead(prev);
    }
    _timer?.cancel();
    _page = page;
    _shownAt = _now();
    _counted = false;
    _timer = Timer(dwell, () {
      _counted = true;
      onRead(page);
    });
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
  }
}
