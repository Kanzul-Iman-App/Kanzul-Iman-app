import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../data/app_state.dart';
import '../data/quran_repo.dart';
import '../features/progress/page_read_tracker.dart';
import '../features/progress/progress_store.dart';
import '../screens/bookmarks_screen.dart';
import '../screens/juz_index_screen.dart';
import '../screens/settings_screen.dart';
import '../screens/surah_index_screen.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'layout.dart';
import 'mushaf_page.dart';
import 'page_curl.dart';
import 'recitation.dart';

/// Softened inversion for night mode: white paper → near-black, black ink →
/// light grey.
const _nightFilter = ColorFilter.matrix(<double>[
  -0.86, 0, 0, 0, 236, //
  0, -0.86, 0, 0, 236,
  0, 0, -0.86, 0, 236,
  0, 0, 0, 1, 0,
]);

/// Height of the black toolbar under the page, as in the original app.
const double _kToolbarH = 48;

class ReaderScreen extends StatefulWidget {
  final int initialPage; // 1-based
  const ReaderScreen({super.key, required this.initialPage});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  final repo = QuranRepo.instance;
  final state = AppState.instance;
  late int _page = widget.initialPage.clamp(1, repo.pageCount);
  final _curl = PageCurlController();
  late PageController _slide = PageController(initialPage: _page - 1);
  final _audio = Recitation();
  bool _toolbar = true;
  PageAnimation? _builtAnimation;
  final _readTracker = PageReadTracker();

  @override
  void initState() {
    super.initState();
    state.setLastPage(_page);
    ReadingProgressStore.instance.noteMushafActivity();
    _readTracker.show(_page);
    state.addListener(_onState);
    _audio.addListener(_onAudio);
    _audio.onPageFinished = _onRecitationPageFinished;
    _applyWakelock();
  }

  @override
  void dispose() {
    _readTracker.dispose();
    state.removeListener(_onState);
    _audio.removeListener(_onAudio);
    _audio.dispose();
    _slide.dispose();
    _wakelock(false);
    super.dispose();
  }

  void _applyWakelock() => _wakelock(state.keepScreenOn);

  /// Keeps the screen awake while reading; harmless where unsupported.
  static void _wakelock(bool on) {
    WakelockPlus.toggle(enable: on).catchError((Object e) {
      debugPrint('Wakelock unavailable: $e');
    });
  }

  void _onState() {
    _applyWakelock();
    if (mounted) setState(() {});
  }

  String? _shownError;
  void _onAudio() {
    if (!mounted) return;
    final err = _audio.error;
    if (err != null && err != _shownError) {
      _shownError = err;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(err)));
    }
    setState(() {});
  }

  // ------------------------------------------------------------ navigation

  void _pageChanged(int page) {
    if (page == _page) return;
    setState(() => _page = page);
    state.setLastPage(page);
    _readTracker.show(page);
    // Follow the reader with the recitation.
    if (_audio.isActive && _audio.playingPage != page) {
      _audio.playPage(repo.pages[page - 1]);
    }
  }

  void _goTo(int page) {
    page = page.clamp(1, repo.pageCount);
    if (state.animation == PageAnimation.curl) {
      _curl.jumpTo(page - 1);
    } else if (_slide.hasClients) {
      _slide.jumpToPage(page - 1);
    }
    _pageChanged(page);
  }

  void _next() {
    if (_page >= repo.pageCount) return;
    if (state.animation == PageAnimation.curl) {
      _curl.next();
    } else {
      _slide.nextPage(
          duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    }
  }

  void _onRecitationPageFinished(int page) {
    if (!mounted) return;
    if (state.autoContinueAudio && page < repo.pageCount) {
      if (_page == page) {
        _next(); // _pageChanged starts the next page's audio
      } else {
        _audio.playPage(repo.pages[_page - 1]);
      }
    } else {
      _audio.stop();
    }
  }

  // ------------------------------------------------------------ toolbar

  void _toggleAudio() {
    if (_audio.isActive) {
      _audio.stop();
    } else {
      _shownError = null;
      _audio.playPage(repo.pages[_page - 1]);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('Reciting page $_page — ${state.reciter.name}'),
        ));
    }
  }

  void _toggleBookmark() {
    final m = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    if (state.isBookmarked(_page)) {
      state.removeBookmarksForPage(_page);
      m.showSnackBar(SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('Bookmark removed — page $_page')));
    } else {
      state.addBookmark(_page);
      m.showSnackBar(SnackBar(
          duration: const Duration(seconds: 2),
          content: Text('Bookmarked: ${AppState.defaultTitle(_page)}, page $_page')));
    }
  }

  Future<void> _openGoTo() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(
            title: Text('Go to',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
          ),
          ListTile(
            leading: const Icon(Icons.format_list_numbered, color: AppColors.primary),
            title: const Text('Surah Index'),
            onTap: () => Navigator.pop(c, 'surah'),
          ),
          ListTile(
            leading: const Icon(Icons.view_list, color: AppColors.primary),
            title: const Text('Juz Index'),
            onTap: () => Navigator.pop(c, 'juz'),
          ),
          ListTile(
            leading: const Icon(Icons.pin, color: AppColors.primary),
            title: const Text('Go to page #'),
            onTap: () => Navigator.pop(c, 'page'),
          ),
          ListTile(
            leading: const Icon(Icons.bookmarks, color: AppColors.primary),
            title: const Text('Bookmarks'),
            onTap: () => Navigator.pop(c, 'bookmarks'),
          ),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    int? page;
    switch (choice) {
      case 'surah':
        page = await Navigator.push<int>(context,
            MaterialPageRoute(builder: (_) => const SurahIndexScreen(pickPage: true)));
      case 'juz':
        page = await Navigator.push<int>(context,
            MaterialPageRoute(builder: (_) => const JuzIndexScreen(pickPage: true)));
      case 'bookmarks':
        page = await Navigator.push<int>(context,
            MaterialPageRoute(builder: (_) => const BookmarksScreen(pickPage: true)));
      case 'page':
        page = await askPageNumber(context, initial: _page);
    }
    if (page != null && mounted) _goTo(page);
  }

  void _openSettings() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (c) => const SafeArea(child: ReaderSettingsSheet()),
    );
  }

  // ------------------------------------------------------------ build

  Widget _buildPage(BuildContext context, int index) {
    Widget page = MushafPage(page: repo.pages[index]);
    if (state.nightMode) page = ColorFiltered(colorFilter: _nightFilter, child: page);
    return page;
  }

  Widget _pager() {
    final anim = state.animation;
    if (_builtAnimation != null && _builtAnimation != anim) {
      // Switched mode: keep the current page.
      _slide.dispose();
      _slide = PageController(initialPage: _page - 1);
    }
    _builtAnimation = anim;
    final paper = state.nightMode ? const Color(0xFF141414) : Colors.white;
    if (anim == PageAnimation.curl) {
      return PageCurlView(
        key: const ValueKey('curl'),
        controller: _curl,
        itemCount: repo.pageCount,
        initialIndex: _page - 1,
        itemBuilder: _buildPage,
        paperColor: paper,
        onPageChanged: (i) => _pageChanged(i + 1),
        onCenterTap: () => setState(() => _toolbar = !_toolbar),
      );
    }
    return GestureDetector(
      key: const ValueKey('slide'),
      onTap: () => setState(() => _toolbar = !_toolbar),
      child: PageView.builder(
        controller: _slide,
        reverse: true, // right-to-left book
        itemCount: repo.pageCount,
        onPageChanged: (i) => _pageChanged(i + 1),
        itemBuilder: (c, i) => RepaintBoundary(child: _buildPage(c, i)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bookmarked = state.isBookmarked(_page);
    final night = state.nightMode;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: kReaderStatusBar,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: ColoredBox(
                color: night ? const Color(0xFF141414) : Colors.white,
                child: Center(
                  child: AspectRatio(
                    // Fill the screen on phones; keep proportions on tablets.
                    aspectRatio: _aspect(context),
                    child: _pager(),
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              child: _toolbar
                  ? Container(
                      color: Colors.black,
                      height: _kToolbarH,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _ToolIcon(Icons.settings, 'Settings', _openSettings),
                          _ToolIcon(null, 'Go to', _openGoTo),
                          _ToolIcon(
                            _audio.loading
                                ? Icons.hourglass_top
                                : _audio.isActive
                                    ? Icons.stop_circle_outlined
                                    : Icons.volume_up,
                            _audio.isActive ? 'Stop recitation' : 'Play recitation',
                            _toggleAudio,
                          ),
                          _ToolIcon(
                              night ? Icons.wb_sunny : Icons.nightlight_round,
                              night ? 'Day mode' : 'Night mode',
                              () => state.setNightMode(!night)),
                          _ToolIcon(
                              Icons.local_offer,
                              mirror: true,
                              color: bookmarked ? const Color(0xFFFFC107) : Colors.white,
                              bookmarked ? 'Remove bookmark' : 'Bookmark this page',
                              _toggleBookmark),
                        ],
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ]),
        ),
      ),
    );
  }

  double _aspect(BuildContext context) {
    const page = MushafLayout.pageW / MushafLayout.pageH;
    final mq = MediaQuery.of(context);
    final h = mq.size.height - mq.padding.vertical - (_toolbar ? _kToolbarH : 0);
    final screen = mq.size.width / (h <= 0 ? 1 : h);
    // Within ±12% of the page shape, stretch to fill; otherwise letterbox.
    if ((screen / page - 1).abs() < 0.12) return screen;
    return page;
  }
}

class _ToolIcon extends StatelessWidget {
  /// Null draws the two-pages "go to" glyph of the original app.
  final IconData? icon;
  final String tip;
  final VoidCallback onTap;
  final bool mirror;
  final Color color;
  const _ToolIcon(this.icon, this.tip, this.onTap,
      {this.mirror = false, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    Widget glyph = icon == null
        ? CustomPaint(size: const Size.square(31), painter: _PagesGlyph(color))
        : Icon(icon, color: color, size: 31);
    if (mirror) {
      glyph = Transform.flip(flipX: true, child: glyph);
    }
    return IconButton(icon: glyph, tooltip: tip, onPressed: onTap);
  }
}

/// Two overlapping pages: an outlined one behind, a filled one in front.
class _PagesGlyph extends CustomPainter {
  final Color color;
  const _PagesGlyph(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 24;
    canvas.scale(u);
    final back = RRect.fromLTRBR(10, 1.5, 21.5, 16.5, const Radius.circular(1.2));
    canvas.drawRRect(
        back,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4);
    // Black gap around the front page, then the page itself.
    canvas.drawRRect(
        RRect.fromLTRBR(1.5, 6, 16.5, 23.5, const Radius.circular(2)),
        Paint()..color = Colors.black);
    canvas.drawRRect(RRect.fromLTRBR(3, 7.5, 15, 22.5, const Radius.circular(1.2)),
        Paint()..color = color);
  }

  @override
  bool shouldRepaint(_PagesGlyph old) => old.color != color;
}
