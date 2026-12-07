import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../../data/app_state.dart';

import '../../data/quran_repo.dart';
import '../../data/surah_meta.dart';
import '../../reader/layout.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../progress/progress_store.dart';
import '../progress/verse_bookmark_ui.dart';
import 'translation_audio.dart';
import 'translation_data.dart';
import 'translation_home_screen.dart';

const _bismillah = 'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ';

/// One surah, ayah by ayah: the Arabic with its Kanzul Iman translation,
/// with verse-by-verse recitation.
class TranslationReaderScreen extends StatefulWidget {
  final int surah;

  /// Verse to scroll to and highlight on opening (e.g. from search); null
  /// opens at the top.
  final int? ayah;
  const TranslationReaderScreen({super.key, required this.surah, this.ayah});

  @override
  State<TranslationReaderScreen> createState() =>
      _TranslationReaderScreenState();
}

class _TranslationReaderScreenState extends State<TranslationReaderScreen>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _keys = <int, GlobalKey>{};

  /// Creates no audio player until the first play.
  final _audio = TranslationAudioController();
  late final AnimationController _flash = AnimationController(
      vsync: this, duration: const Duration(seconds: 2), value: 1);
  int? _flashAyah;
  bool _openedAtAyah = false;
  int? _scrollTarget;
  int _scrollTries = 0;
  int? _followed;
  String? _shownError;

  /// Reading position: the top-most visible verse, saved (debounced) once
  /// the user has scrolled, played or bookmarked here, and on leaving.
  final _progress = ReadingProgressStore.instance;
  Timer? _positionTimer;
  bool _engaged = false;
  int? _topAyah;

  int get surah => widget.surah;
  SurahInfo get _s => kSurahs[surah - 1];

  @override
  void initState() {
    super.initState();
    _audio.addListener(_onAudio);
    _progress.load();
  }

  @override
  void didUpdateWidget(TranslationReaderScreen old) {
    super.didUpdateWidget(old);
    if (old.surah != widget.surah || old.ayah != widget.ayah) {
      _openedAtAyah = false;
      _flashAyah = null;
      _scrollTarget = null;
      if (old.surah != widget.surah) {
        _keys.clear();
        if (_audio.isActive) _audio.stop();
      }
    }
  }

  @override
  void dispose() {
    _positionTimer?.cancel();
    if (_engaged) _saveLastRead();
    _audio
      ..removeListener(_onAudio)
      ..dispose();
    _flash.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _engage() {
    _engaged = true;
    _schedulePosition();
  }

  void _schedulePosition() {
    _positionTimer?.cancel();
    _positionTimer = Timer(const Duration(milliseconds: 600), () {
      _topAyah = _findTopAyah() ?? _topAyah;
      if (_engaged) _saveLastRead();
    });
  }

  void _saveLastRead() {
    final a = (_topAyah ?? widget.ayah ?? 1).clamp(1, _s.ayahs);
    final lr = _progress.lastRead;
    if (lr != null && lr.surah == surah && lr.ayah == a &&
        _progress.translationIsMostRecent) {
      return;
    }
    _progress.setLastRead(surah, a, TranslationStore.instance.languageCode);
  }

  /// The first verse whose bottom is below the top of the list.
  int? _findTopAyah() {
    if (!mounted || !_scroll.hasClients) return null;
    final px = _scroll.position.pixels;
    int? best;
    for (final MapEntry(key: a, value: k) in _keys.entries) {
      final ro = k.currentContext?.findRenderObject();
      if (ro is! RenderBox || !ro.attached || !ro.hasSize) continue;
      final viewport = RenderAbstractViewport.maybeOf(ro);
      if (viewport == null) continue;
      final top = viewport.getOffsetToReveal(ro, 0).offset;
      if (top + ro.size.height > px + 24 && (best == null || a < best)) {
        best = a;
      }
    }
    return best;
  }

  bool _onScrollNotification(ScrollNotification n) {
    if (n is UserScrollNotification) _engaged = true;
    if (n.depth == 0) _schedulePosition();
    return false;
  }

  void _toggleBookmark(int ayah) {
    _engage();
    toggleVerseBookmark(context, surah, ayah);
  }

  /// Opens the Mushaf at [ayah]'s page, pausing the recitation first so the
  /// two readers never play at once.
  void _openInMushaf(BuildContext context, int ayah) {
    _audio.interrupt();
    openReader(context, QuranRepo.instance.pageOfAyah(surah, ayah));
  }

  /// The verse the app-bar "Open in Mushaf" opens: the top-most visible one.
  int get _mushafAyah =>
      (_findTopAyah() ?? _topAyah ?? widget.ayah ?? 1).clamp(1, _s.ayahs);

  GlobalKey _keyOf(int ayah) => _keys.putIfAbsent(ayah, GlobalKey.new);

  void _onAudio() {
    if (!mounted) return;
    final err = _audio.error;
    if (err != null && err != _shownError) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    }
    _shownError = err;
    final a = _audio.currentAyah;
    if (!_audio.isActive || a == null) {
      _followed = null;
      return;
    }
    if (a != _followed) {
      _followed = a;
      if (_audio.follow) _scrollToAyah(a, follow: true);
    }
  }

  /// Brings [ayah] into view. The list is built lazily, so when the verse is
  /// not built yet this jumps to an estimate (from the size and position of
  /// the verses that are built) and tries again after the next frame, until
  /// the verse exists; then [Scrollable.ensureVisible] places it exactly.
  void _scrollToAyah(int ayah, {bool flash = false, bool follow = false}) {
    _scrollTarget = ayah;
    _scrollTries = 0;
    _scrollStep(ayah, flash: flash, follow: follow);
  }

  void _scrollStep(int ayah, {required bool flash, required bool follow}) {
    if (!mounted || _scrollTarget != ayah) return;
    final ctx = _keys[ayah]?.currentContext;
    if (ctx != null) {
      _scrollTarget = null;
      _reveal(ctx, follow: follow);
      if (flash) {
        setState(() => _flashAyah = ayah);
        _flash.forward(from: 0);
      }
      return;
    }
    if (++_scrollTries > 60) return;
    void again() {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _scrollStep(ayah, flash: flash, follow: follow));
      WidgetsBinding.instance.scheduleFrame();
    }

    if (!_scroll.hasClients) return again();
    final pos = _scroll.position;
    // The built verses, with their top's scroll offset and height.
    int? nearest;
    double nearestTop = 0, total = 0;
    var count = 0;
    for (final MapEntry(key: a, value: k) in _keys.entries) {
      final ro = k.currentContext?.findRenderObject();
      if (ro is! RenderBox || !ro.attached || !ro.hasSize) continue;
      final viewport = RenderAbstractViewport.maybeOf(ro);
      if (viewport == null) continue;
      total += ro.size.height;
      count++;
      if (nearest == null || (a - ayah).abs() < (nearest - ayah).abs()) {
        nearest = a;
        nearestTop = viewport.getOffsetToReveal(ro, 0).offset;
      }
    }
    if (nearest == null) return again();
    final avg = total / count + 8; // plus the card margin
    final target = (nearestTop + (ayah - nearest) * avg)
        .clamp(pos.minScrollExtent, pos.maxScrollExtent);
    pos.jumpTo(target);
    again();
  }

  void _reveal(BuildContext ctx, {required bool follow}) {
    if (follow) {
      // Leave the verse where it is when it is already fully on screen.
      final ro = ctx.findRenderObject();
      final viewport = ro == null ? null : RenderAbstractViewport.maybeOf(ro);
      if (ro != null && viewport != null && _scroll.hasClients) {
        final top = viewport.getOffsetToReveal(ro, 0).offset;
        final bottom = viewport.getOffsetToReveal(ro, 1).offset;
        final px = _scroll.position.pixels;
        if (bottom <= top && px >= bottom - 0.5 && px <= top + 0.5) return;
      }
    }
    Scrollable.ensureVisible(ctx,
        alignment: 0.03,
        duration: follow ? const Duration(milliseconds: 350) : Duration.zero,
        curve: Curves.easeInOut);
  }

  void _playFrom(int ayah) {
    if (_audio.surah == surah && _audio.currentAyah == ayah) {
      if (_audio.isPlaying) {
        _audio.pause();
        return;
      }
      if (_audio.status == RecitationStatus.paused) {
        _audio.resume();
        return;
      }
    }
    _engage();
    _audio.playFrom(surah, ayah);
  }

  @override
  Widget build(BuildContext context) {
    final store = TranslationStore.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([store, _audio, _progress]),
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.light,
        appBar: AppBar(
          flexibleSpace: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              height: MediaQuery.paddingOf(context).top,
              width: double.infinity,
              child: const ColoredBox(color: AppColors.primaryDark),
            ),
          ),
          title: Text('${_s.number}. ${_s.nameEn}'),
          actions: [
            IconButton(
              tooltip: 'Open in Mushaf',
              icon: const Icon(Icons.menu_book),
              onPressed: () => _openInMushaf(context, _mushafAyah),
            ),
            IconButton(
              tooltip: 'Reading options',
              icon: const Icon(Icons.text_fields),
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                builder: (_) => const TranslationOptionsSheet(),
              ),
            ),
          ],
        ),
        bottomNavigationBar: _audio.isActive
            ? TranslationMiniPlayer(controller: _audio)
            : null,
        body: FutureBuilder<TranslationText?>(
          future: store.text(store.current),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final text = snap.data;
            final target = widget.ayah;
            if (target != null && !_openedAtAyah) {
              _openedAtAyah = true;
              final a = target.clamp(1, _s.ayahs);
              WidgetsBinding.instance.addPostFrameCallback(
                  (_) => _scrollToAyah(a, flash: true));
            }
            final track = _audio.surah == surah ? _audio.currentTrack : null;
            final recited =
                track == null || track.bismillah ? null : track.ayah;
            return NotificationListener<ScrollNotification>(
              onNotification: _onScrollNotification,
              child: ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 24),
              itemCount: _s.ayahs + 1,
              itemBuilder: (context, i) {
                if (i == 0) return _SurahHeading(_s, missing: text == null);
                Widget card(Color? highlight) => AyahCard(
                      key: _keyOf(i),
                      surah: surah,
                      ayah: i,
                      translation: text?.verse(surah, i),
                      info: store.current,
                      fontSize: store.fontSize,
                      showArabic: store.showArabic,
                      onOpenInMushaf: () => _openInMushaf(context, i),
                      onPlay: () => _playFrom(i),
                      playing: recited == i && _audio.isPlaying,
                      highlight: highlight,
                      bookmarked: _progress.isBookmarked(surah, i),
                      onBookmark: () => _toggleBookmark(i),
                      onBookmarkNote: () {
                        _engage();
                        editVerseBookmarkNote(context, surah, i);
                      },
                    );
                if (recited == i) return card(kRecitedVerseColor);
                if (_flashAyah == i) {
                  return AnimatedBuilder(
                    animation: _flash,
                    builder: (_, _) => card(_flash.value >= 1
                        ? null
                        : Color.lerp(kRecitedVerseColor, Colors.white,
                            Curves.easeIn.transform(_flash.value))),
                  );
                }
                return card(null);
              },
            ),
            );
          },
        ),
      ),
    );
  }
}

/// Background of the verse being recited (and of the verse opened from
/// search, fading out).
const kRecitedVerseColor = Color(0xFFFFF1C4);

/// The recitation bar at the bottom of the translation reader.
class TranslationMiniPlayer extends StatelessWidget {
  final TranslationAudioController controller;
  const TranslationMiniPlayer({super.key, required this.controller});

  static String _repeatLabel(int r) => r == 0 ? '∞' : '×$r';
  static String _speedLabel(double s) =>
      '${s.toString().replaceAll(RegExp(r'\.0$'), '')}x';

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final track = c.currentTrack;
    final label = track == null
        ? ''
        : track.bismillah
            ? 'Bismillah'
            : '${track.surah}:${track.ayah}';
    final extras = [
      if (c.repeat != 1) 'Repeat ${_repeatLabel(c.repeat)}',
      if (c.speed != 1) _speedLabel(c.speed),
    ].join(' · ');
    const white = Colors.white;
    return Material(
      key: const Key('translation-mini-player'),
      color: AppColors.primaryDark,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 56,
          child: Row(children: [
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          color: white,
                          fontSize: 16,
                          fontWeight: FontWeight.w600)),
                  Text(
                      extras.isEmpty
                          ? AppState.instance.reciter.name
                          : extras,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.subtitle, fontSize: 12)),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Previous verse',
              color: white,
              icon: const Icon(Icons.skip_previous),
              onPressed: c.previous,
            ),
            SizedBox(
              width: 48,
              child: c.status == RecitationStatus.loading
                  ? const Center(
                      child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: white)))
                  : IconButton(
                      tooltip: c.isPlaying ? 'Pause' : 'Play',
                      color: white,
                      icon: Icon(c.isPlaying ? Icons.pause : Icons.play_arrow),
                      onPressed: c.togglePlay,
                    ),
            ),
            IconButton(
              tooltip: 'Next verse',
              color: white,
              icon: const Icon(Icons.skip_next),
              onPressed: c.next,
            ),
            PopupMenuButton<String>(
              tooltip: 'Repeat and speed',
              icon: const Icon(Icons.tune, color: white),
              onSelected: (v) {
                if (v == 'follow') return c.setFollow(!c.follow);
                final n = v.substring(1);
                if (v.startsWith('r')) c.setRepeat(int.parse(n));
                if (v.startsWith('s')) c.setSpeed(double.parse(n));
              },
              itemBuilder: (_) => [
                const PopupMenuItem(enabled: false, child: Text('Repeat verse')),
                for (final r in kRepeatOptions)
                  CheckedPopupMenuItem(
                      value: 'r$r',
                      checked: c.repeat == r,
                      child: Text(_repeatLabel(r))),
                const PopupMenuDivider(),
                const PopupMenuItem(enabled: false, child: Text('Speed')),
                for (final s in kSpeedOptions)
                  CheckedPopupMenuItem(
                      value: 's$s',
                      checked: c.speed == s,
                      child: Text(_speedLabel(s))),
                const PopupMenuDivider(),
                CheckedPopupMenuItem(
                    value: 'follow',
                    checked: c.follow,
                    child: const Text('Follow the recitation')),
              ],
            ),
            IconButton(
              tooltip: 'Close player',
              color: white,
              icon: const Icon(Icons.close),
              onPressed: c.stop,
            ),
          ]),
        ),
      ),
    );
  }
}

class _SurahHeading extends StatelessWidget {
  final SurahInfo s;
  final bool missing;
  const _SurahHeading(this.s, {required this.missing});

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.primary,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: AppColors.tileBorder, width: 2),
        ),
        child: Column(children: [
          Text('سورة ${s.nameAr}',
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                  fontFamily: MushafLayout.fontFamily,
                  fontSize: 30,
                  color: Colors.white,
                  height: 1.6)),
          Text(
              '${s.nameEn} · ${s.ayahs} ayahs · ${s.meccan ? 'Makki' : 'Madani'}',
              style: const TextStyle(
                  color: AppColors.subtitle,
                  fontSize: 13.5,
                  fontStyle: FontStyle.italic)),
          if (s.number != 1 && s.number != 9) ...[
            const SizedBox(height: 6),
            const Text(_bismillah,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                    fontFamily: MushafLayout.fontFamily,
                    fontSize: 26,
                    color: Colors.white,
                    height: 1.6)),
          ],
        ]),
      ),
      if (missing)
        const Padding(
            padding: EdgeInsets.only(bottom: 8), child: NotAddedNote()),
    ]);
  }
}

/// One ayah: number, Arabic and translation.
class AyahCard extends StatelessWidget {
  final int surah, ayah;
  final String? translation;
  final TranslationInfo info;
  final double fontSize;
  final bool showArabic;
  final VoidCallback onOpenInMushaf;

  /// "Play from here"; no play button when null.
  final VoidCallback? onPlay;

  /// Whether this verse is being recited right now.
  final bool playing;

  /// Background for the verse being recited (or opened from search).
  final Color? highlight;

  /// Whether the verse is bookmarked; no bookmark button when [onBookmark]
  /// is null.
  final bool bookmarked;
  final VoidCallback? onBookmark;

  /// Adds the bookmark with a note (long-press on the button, or the menu).
  final VoidCallback? onBookmarkNote;

  const AyahCard({
    super.key,
    required this.surah,
    required this.ayah,
    required this.translation,
    required this.info,
    required this.fontSize,
    required this.showArabic,
    required this.onOpenInMushaf,
    this.onPlay,
    this.playing = false,
    this.highlight,
    this.bookmarked = false,
    this.onBookmark,
    this.onBookmarkNote,
  });

  void _copy(BuildContext context, String arabic) {
    final parts = [
      arabic,
      ?translation,
      '(${kSurahs[surah - 1].nameEn} $surah:$ayah${translation != null ? ' · ${info.title}' : ''})',
    ];
    Clipboard.setData(ClipboardData(text: parts.join('\n\n')));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          duration: Duration(seconds: 2), content: Text('Ayah copied')));
  }

  @override
  Widget build(BuildContext context) {
    final arabic = QuranRepo.instance.ayahText(surah, ayah);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: highlight ?? Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
            color: highlight != null ? AppColors.primary : AppColors.separator,
            width: highlight != null ? 1.5 : 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: const Color(0xFFE8F1FC),
            padding: const EdgeInsets.only(left: 8),
            child: Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('$surah:$ayah',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
              ),
              const Spacer(),
              if (onBookmark != null)
                // Long-press adds a note, so the tooltip must not take it.
                TooltipTheme(
                  data: TooltipTheme.of(context)
                      .copyWith(triggerMode: TooltipTriggerMode.manual),
                  child: GestureDetector(
                  onLongPress: onBookmarkNote,
                  child: IconButton(
                    tooltip: bookmarked ? 'Remove bookmark' : 'Bookmark verse',
                    icon: Icon(
                        bookmarked ? Icons.bookmark : Icons.bookmark_border,
                        color: AppColors.primary),
                    onPressed: onBookmark,
                  ),
                ),
                ),
              if (onPlay != null)
                IconButton(
                  tooltip: playing ? 'Pause recitation' : 'Play from here',
                  icon: Icon(
                      playing ? Icons.pause_circle : Icons.play_circle_outline,
                      color: AppColors.primary),
                  onPressed: onPlay,
                ),
              PopupMenuButton<String>(
                tooltip: 'Ayah options',
                icon: const Icon(Icons.more_horiz, color: AppColors.primary),
                onSelected: (v) {
                  if (v == 'copy') _copy(context, arabic);
                  if (v == 'mushaf') onOpenInMushaf();
                  if (v == 'note') onBookmarkNote?.call();
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'copy', child: Text('Copy')),
                  const PopupMenuItem(
                      value: 'mushaf', child: Text('Open in Mushaf')),
                  if (onBookmarkNote != null)
                    PopupMenuItem(
                        value: 'note',
                        child: Text(bookmarked
                            ? 'Edit bookmark note'
                            : 'Bookmark with note')),
                ],
              ),
            ]),
          ),
          if (showArabic)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
              child: Text(arabic,
                  textDirection: TextDirection.rtl,
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                      fontFamily: MushafLayout.fontFamily,
                      fontSize: 28,
                      height: 1.9,
                      color: Colors.black)),
            ),
          if (translation != null) ...[
            if (showArabic)
              const Divider(height: 1, indent: 12, endIndent: 12),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: Text(translation!,
                  textDirection: info.direction,
                  style: TextStyle(
                      fontSize: fontSize,
                      height: 1.5,
                      color: const Color(0xFF1B1B1B))),
            ),
          ] else
            const SizedBox(height: 8),
        ],
      ),
    );
  }
}

/// Language, text size and Arabic on/off.
class TranslationOptionsSheet extends StatelessWidget {
  const TranslationOptionsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final store = TranslationStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Translation language',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              LanguageSwitch(
                  value: store.languageCode, onChanged: store.setLanguage),
              const SizedBox(height: 16),
              Text('Text size: ${store.fontSize.round()}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              Slider(
                value: store.fontSize,
                min: 12,
                max: 32,
                divisions: 20,
                activeColor: AppColors.primary,
                onChanged: store.setFontSize,
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Show Arabic text'),
                value: store.showArabic,
                activeThumbColor: AppColors.primary,
                onChanged: store.setShowArabic,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
