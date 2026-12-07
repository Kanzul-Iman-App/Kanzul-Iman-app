import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../data/quran_repo.dart';
import '../data/surah_meta.dart';
import '../features/progress/progress_store.dart';
import '../features/translation/translation_data.dart';
import '../features/translation/translation_reader_screen.dart';
import 'ornate_frame.dart';
import 'theme.dart';

/// Scaffold used by the blue screens: app bar, ornate frame body and the
/// "continue reading" banner at the bottom.
class FramedScaffold extends StatelessWidget {
  final String title;
  final bool showBack;
  final List<Widget>? actions;
  final Widget child;
  final Widget? fab;
  final bool showBanner;

  const FramedScaffold({
    super.key,
    required this.title,
    required this.child,
    this.showBack = true,
    this.actions,
    this.fab,
    this.showBanner = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // Darker strip behind the status bar, as in the original design. Drawn
        // here because Android 15+ ignores the status bar colour.
        flexibleSpace: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            height: MediaQuery.paddingOf(context).top,
            width: double.infinity,
            child: const ColoredBox(color: AppColors.primaryDark),
          ),
        ),
        automaticallyImplyLeading: false,
        leading: showBack
            ? IconButton(
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
              )
            : null,
        title: Text(title),
        actions: actions,
      ),
      body: Column(children: [
        Expanded(
          child: Stack(children: [
            Positioned.fill(child: OrnateFrame(child: child)),
            if (fab != null)
              Positioned(right: 31, bottom: 31, child: fab!),
          ]),
        ),
        if (showBanner) const ResumeBanner(),
        // Area behind the system navigation bar.
        ColoredBox(
          color: Colors.black,
          child: SizedBox(
              height: MediaQuery.of(context).padding.bottom,
              width: double.infinity),
        ),
      ]),
    );
  }
}

/// Big rounded blue button of the home menu.
class MenuButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const MenuButton({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      elevation: 2,
      shadowColor: Colors.black54,
      borderRadius: BorderRadius.circular(3),
      child: InkWell(
        borderRadius: BorderRadius.circular(3),
        splashColor: Colors.white24,
        onTap: onTap,
        child: Center(
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 17,
              shadows: [Shadow(color: Colors.black26, blurRadius: 2, offset: Offset(0, 1))],
            ),
          ),
        ),
      ),
    );
  }
}

/// Blue list panel with light separators, as in the index screens.
class BlueList extends StatelessWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final ScrollController? controller;

  /// Size the panel to its items (for short lists) instead of filling the
  /// frame; it still scrolls when the items don't fit.
  final bool shrinkWrap;
  const BlueList(
      {super.key,
      required this.itemCount,
      required this.itemBuilder,
      this.controller,
      this.shrinkWrap = false});

  @override
  Widget build(BuildContext context) {
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.separator,
        border: Border.all(color: AppColors.tileBorder, width: 1.2),
      ),
      child: ListView.separated(
        controller: controller,
        shrinkWrap: shrinkWrap,
        padding: EdgeInsets.zero,
        itemCount: itemCount,
        separatorBuilder: (_, _) =>
            const SizedBox(height: 2.2, child: ColoredBox(color: AppColors.separator)),
        itemBuilder: itemBuilder,
      ),
    );
    return shrinkWrap ? Align(alignment: Alignment.topCenter, child: panel) : panel;
  }
}

/// One blue tile: title, italic subtitle and optional right-aligned Arabic.
class BlueTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String? arabic;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  const BlueTile({
    super.key,
    required this.title,
    required this.subtitle,
    this.arabic,
    this.trailing,
    this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        splashColor: Colors.white24,
        child: Container(
          decoration: BoxDecoration(
            border: Border.symmetric(
              vertical: BorderSide(color: AppColors.tileBorder, width: 2),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(3, 7, 4, 5),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 16)),
                  const SizedBox(height: 1.5),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(subtitle,
                          style: const TextStyle(
                              color: AppColors.subtitle,
                              fontSize: 14,
                              fontStyle: FontStyle.italic)),
                      const Spacer(),
                      // Always laid out (empty without Arabic) so every tile
                      // has the same height.
                      Text(arabic ?? '',
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              height: 1.2,
                              leadingDistribution: TextLeadingDistribution.even)),
                    ],
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ]),
        ),
      ),
    );
  }
}

/// Bottom banner: continue reading from the last Mushaf page, or from the
/// last Translation verse when that was the most recent reading. A long press
/// offers both when both exist.
class ResumeBanner extends StatelessWidget {
  const ResumeBanner({super.key});

  /// [lr]'s ayah, clamped to the verses of its surah.
  static int _ayahOf(LastRead lr) =>
      lr.ayah.clamp(1, kSurahs[lr.surah - 1].ayahs);

  /// Opens the translation at [lr], in the language it was read in when that
  /// translation's file is available.
  static Future<void> _openTranslation(BuildContext context, LastRead lr) async {
    final store = TranslationStore.instance;
    if (lr.language != store.languageCode) {
      final info =
          kTranslations.where((t) => t.languageCode == lr.language).firstOrNull;
      if (info != null && await store.text(info) != null) {
        store.setLanguage(lr.language);
      }
      if (!context.mounted) return;
    }
    await Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) =>
                TranslationReaderScreen(surah: lr.surah, ayah: _ayahOf(lr))));
  }

  static String _verseLabel(LastRead lr) =>
      '${kSurahs[lr.surah - 1].nameEn} ${lr.surah}:${_ayahOf(lr)}';

  Future<void> _choose(BuildContext context, int page, String mushafLabel,
      LastRead lr) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.menu_book, color: AppColors.primary),
            title: const Text('Continue Mushaf'),
            subtitle: Text(mushafLabel),
            onTap: () => Navigator.pop(c, 'mushaf'),
          ),
          ListTile(
            leading: const Icon(Icons.translate, color: AppColors.primary),
            title: const Text('Continue Translation'),
            subtitle: Text(_verseLabel(lr)),
            onTap: () => Navigator.pop(c, 'translation'),
          ),
        ]),
      ),
    );
    if (!context.mounted) return;
    if (v == 'mushaf') openReader(context, page);
    if (v == 'translation') _openTranslation(context, lr);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    final progress = ReadingProgressStore.instance..load();
    return ListenableBuilder(
      listenable: Listenable.merge([state, progress]),
      builder: (context, _) {
        final repo = QuranRepo.instance;
        final page = state.lastPage.clamp(1, repo.pageCount);
        final surah = repo.pages[page - 1].surah;
        final lr = progress.lastRead;
        final lrValid = lr != null && lr.surah >= 1 && lr.surah <= kSurahs.length;
        final translation = lrValid && progress.translationIsMostRecent;
        final started = state.hasLastPage || translation;
        final mushafLabel = 'Surah ${surah.nameEn} · Page $page';
        void open() => translation
            ? _openTranslation(context, lr)
            : openReader(context, page);
        return Material(
          color: AppColors.primary,
          elevation: 8,
          child: InkWell(
            onTap: open,
            onLongPress: lrValid && state.hasLastPage
                ? () => _choose(context, page, mushafLabel, lr)
                : null,
            child: SizedBox(
              height: 56,
              child: Row(children: [
                const SizedBox(width: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Image.asset('assets/images/icon.png',
                      width: 34, height: 34, filterQuality: FilterQuality.medium),
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                          translation
                              ? 'Continue Translation'
                              : started
                                  ? 'Continue Reading'
                                  : 'Start Reading',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(translation ? _verseLabel(lr) : mushafLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.subtitle, fontSize: 14.5)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Material(
                    color: AppColors.primary,
                    elevation: 4,
                    borderRadius: BorderRadius.circular(3),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(3),
                      onTap: open,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 9),
                        child: Text(started ? 'RESUME' : 'READ',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 1.6)),
                      ),
                    ),
                  ),
                ),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Opens the Mushaf reader at [page]. Implemented in main.dart's router to
/// avoid an import cycle.
void Function(BuildContext context, int page) openReader =
    (context, page) {};

/// Dialog asking for a page number. Returns null when cancelled.
Future<int?> askPageNumber(BuildContext context,
    {String title = 'Go to page #', int? initial}) {
  final max = QuranRepo.instance.pageCount;
  final ctl = TextEditingController(text: initial?.toString() ?? '');
  String? error;
  return showDialog<int>(
    context: context,
    builder: (context) => StatefulBuilder(builder: (context, setState) {
      void submit() {
        final n = int.tryParse(ctl.text.trim());
        if (n == null || n < 1 || n > max) {
          setState(() => error = 'Enter a page from 1 to $max');
          return;
        }
        Navigator.of(context).pop(n);
      }

      return AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctl,
          autofocus: true,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.go,
          onSubmitted: (_) => submit(),
          decoration: InputDecoration(
            hintText: '1 – $max',
            errorText: error,
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('CANCEL')),
          TextButton(onPressed: submit, child: const Text('GO')),
        ],
      );
    }),
  );
}
