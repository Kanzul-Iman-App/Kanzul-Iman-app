import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/quran_repo.dart';
import '../../data/surah_meta.dart';
import '../../reader/layout.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../translation/translation_data.dart';
import 'duas_data.dart';
import 'duas_store.dart';

/// Arabic of a Quranic dua from the app's Mushaf text; one line per surah.
String quranicArabic(QuranicDua d) => [
      for (final r in d.ranges)
        [for (final a in r.ayahs) QuranRepo.instance.ayahText(r.surah, a)]
            .join(' ')
    ].join('\n');

/// Kanzul Iman meaning of a Quranic dua, or null when the text is missing.
String? quranicMeaning(QuranicDua d, TranslationText? tr) {
  if (tr == null) return null;
  final verses = d.verses.toList();
  final parts = <String>[];
  for (final (s, a) in verses) {
    final t = tr.verse(s, a);
    if (t == null) continue;
    parts.add(verses.length > 1 ? '($s:$a) $t' : t);
  }
  return parts.isEmpty ? null : parts.join('\n');
}

/// "Al-Baqarah 2:255" style reference.
String quranicReference(QuranicDua d) => [
      for (final r in d.ranges) '${kSurahs[r.surah - 1].nameEn} ${r.label}'
    ].join(', ');

/// Text searched by the home screen's search box.
String duaSearchText(Dua d, TranslationText? tr) => switch (d) {
      HadithDua() =>
        '${d.title} ${d.when} ${d.transliteration} ${d.meaning} ${d.source}',
      QuranicDua() =>
        '${d.title} ${d.when} ${d.note} ${quranicReference(d)} ${quranicMeaning(d, tr) ?? ''}',
    };

/// The plain text put on the clipboard.
String duaCopyText(Dua d, TranslationText? tr) => switch (d) {
      HadithDua() => [
          d.title,
          d.arabic,
          d.transliteration,
          d.meaning,
          '(${d.source})',
        ].join('\n\n'),
      QuranicDua() => [
          d.title,
          quranicArabic(d),
          ?quranicMeaning(d, tr),
          '(${quranicReference(d)}${tr != null ? ' · ${tr.info.title}' : ''})',
        ].join('\n\n'),
    };

/// Builds [builder] with the Kanzul Iman text in the reader's language,
/// once the Quran text is loaded. Follows language changes.
class KanzulImanBuilder extends StatefulWidget {
  final Widget Function(BuildContext context, bool quranReady,
      TranslationText? translation) builder;
  const KanzulImanBuilder({super.key, required this.builder});

  @override
  State<KanzulImanBuilder> createState() => _KanzulImanBuilderState();
}

class _KanzulImanBuilderState extends State<KanzulImanBuilder> {
  final _store = TranslationStore.instance;
  TranslationText? _tr;
  String? _trId;
  bool _quranReady = QuranRepo.instance.loaded;

  @override
  void initState() {
    super.initState();
    _store.addListener(_load);
    _load();
    if (!_quranReady) {
      QuranRepo.instance.load().then((_) {
        if (mounted) setState(() => _quranReady = true);
      }, onError: (_) {});
    }
  }

  @override
  void dispose() {
    _store.removeListener(_load);
    super.dispose();
  }

  void _load() {
    final info = _store.current;
    if (info.id == _trId) return;
    _trId = info.id;
    DuasStore.loadTranslation(info).then((t) {
      if (mounted && _trId == info.id) setState(() => _tr = t);
    }, onError: (_) {});
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(context, _quranReady, _tr);
}

/// A list of duas: one category, the favourites or a single dua.
class DuaListScreen extends StatelessWidget {
  final String title;
  final List<Dua> duas;

  /// Show the done/total progress of today (morning and evening adhkar).
  final bool showProgress;

  const DuaListScreen({
    super.key,
    required this.title,
    required this.duas,
    this.showProgress = false,
  });

  DuaListScreen.category(DuaCategory c, {Key? key})
      : this(
            key: key,
            title: c.title,
            duas: duasIn(c),
            showProgress: c.hasProgress);

  @override
  Widget build(BuildContext context) {
    final store = DuasStore.instance;
    return FramedScaffold(
      title: title,
      showBanner: false,
      actions: [
        ListenableBuilder(
          listenable: store,
          builder: (context, _) => IconButton(
            key: const ValueKey('duas-translit'),
            tooltip: store.showTransliteration
                ? 'Hide transliteration'
                : 'Show transliteration',
            icon: Icon(store.showTransliteration
                ? Icons.abc
                : Icons.text_fields_outlined),
            onPressed: () =>
                store.setShowTransliteration(!store.showTransliteration),
          ),
        ),
      ],
      child: KanzulImanBuilder(
        builder: (context, quranReady, tr) => ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            return Column(children: [
              if (showProgress) _Progress(store: store, duas: duas),
              Expanded(
                child: ListView.builder(
                  key: const ValueKey('duas-list'),
                  padding: const EdgeInsets.only(bottom: 8),
                  itemCount: duas.length + 1,
                  itemBuilder: (context, i) {
                    if (i == duas.length) return const DuasScholarNote();
                    return DuaCard(
                      dua: duas[i],
                      store: store,
                      quranReady: quranReady,
                      translation: tr,
                      showCounter: showProgress || duas[i].repeated,
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  final DuasStore store;
  final List<Dua> duas;
  const _Progress({required this.store, required this.duas});

  @override
  Widget build(BuildContext context) {
    final (done, total) = store.progress(duas);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Text('Today',
              style: TextStyle(color: Colors.white, fontSize: 15)),
          const Spacer(),
          Text('$done / $total done',
              key: const ValueKey('duas-progress'),
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600)),
        ]),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            minHeight: 6,
            backgroundColor: Colors.white24,
            valueColor: const AlwaysStoppedAnimation(Colors.amber),
          ),
        ),
      ]),
    );
  }
}

/// The note asking for the duas to be checked by a scholar.
class DuasScholarNote extends StatelessWidget {
  const DuasScholarNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFFFFCC80)),
      ),
      child: const Row(children: [
        Icon(Icons.info_outline, color: Color(0xFFB26A00), size: 20),
        SizedBox(width: 8),
        Expanded(
          child: Text(kDuasScholarNote,
              style: TextStyle(fontSize: 13, color: Color(0xFF5D4037))),
        ),
      ]),
    );
  }
}

/// One dua: title, Arabic, transliteration, meaning, source and counter.
class DuaCard extends StatelessWidget {
  final Dua dua;
  final DuasStore store;
  final bool quranReady;
  final TranslationText? translation;
  final bool showCounter;

  const DuaCard({
    super.key,
    required this.dua,
    required this.store,
    required this.quranReady,
    required this.translation,
    required this.showCounter,
  });

  void _copy(BuildContext context) {
    Clipboard.setData(ClipboardData(text: duaCopyText(dua, translation)));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(const SnackBar(
          duration: Duration(seconds: 2), content: Text('Dua copied')));
  }

  @override
  Widget build(BuildContext context) {
    final d = dua;
    final fav = store.isFavourite(d.id);
    final String arabic;
    final String? meaning;
    final String source;
    switch (d) {
      case HadithDua():
        arabic = d.arabic;
        meaning = d.meaning;
        source = d.source;
      case QuranicDua():
        arabic = quranReady ? quranicArabic(d) : '';
        meaning = quranicMeaning(d, translation);
        source = d.source.isEmpty
            ? quranicReference(d)
            : '${quranicReference(d)} · ${d.source}';
    }
    const body = Color(0xFF1B1B1B);
    return Container(
      key: ValueKey('dua-card-${d.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.separator),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          color: const Color(0xFFE8F1FC),
          padding: const EdgeInsets.only(left: 12),
          child: Row(children: [
            Expanded(
              child: Text(d.title,
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 15,
                      fontWeight: FontWeight.w600)),
            ),
            IconButton(
              key: ValueKey('dua-fav-${d.id}'),
              tooltip: fav ? 'Remove from favourites' : 'Add to favourites',
              icon: Icon(fav ? Icons.star : Icons.star_border,
                  color: fav ? Colors.amber.shade700 : AppColors.primary),
              onPressed: () => store.toggleFavourite(d.id),
            ),
            IconButton(
              key: ValueKey('dua-copy-${d.id}'),
              tooltip: 'Copy',
              icon: const Icon(Icons.copy, color: AppColors.primary, size: 20),
              onPressed: () => _copy(context),
            ),
          ]),
        ),
        if (d.when.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
            child: Text(d.when,
                style: const TextStyle(
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                    color: Color(0xFF555555))),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
          child: Text(arabic,
              key: ValueKey('dua-arabic-${d.id}'),
              textDirection: TextDirection.rtl,
              textAlign: TextAlign.right,
              style: const TextStyle(
                  fontFamily: MushafLayout.fontFamily,
                  fontFamilyFallback: [kArabicFallbackFamily],
                  fontSize: 26,
                  height: 1.9,
                  color: Colors.black)),
        ),
        if (d is QuranicDua && d.note.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Text(d.note,
                style: const TextStyle(fontSize: 13, color: Color(0xFF555555))),
          ),
        if (d is HadithDua && store.showTransliteration)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
            child: Text(d.transliteration,
                style: const TextStyle(
                    fontSize: 15,
                    fontStyle: FontStyle.italic,
                    color: AppColors.primaryDark)),
          ),
        const Divider(height: 1, indent: 12, endIndent: 12),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (d is QuranicDua)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                    translation?.info.title ?? 'Kanzul Iman',
                    style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primary)),
              ),
            Text(
                meaning ??
                    (d is QuranicDua && translation == null
                        ? 'Loading translation…'
                        : ''),
                key: ValueKey('dua-meaning-${d.id}'),
                style: const TextStyle(fontSize: 16, height: 1.45, color: body)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 8),
          child: Text(source,
              style: const TextStyle(fontSize: 12, color: Color(0xFF666666))),
        ),
        if (showCounter) _Counter(dua: d, store: store),
      ]),
    );
  }
}

class _Counter extends StatelessWidget {
  final Dua dua;
  final DuasStore store;
  const _Counter({required this.dua, required this.store});

  @override
  Widget build(BuildContext context) {
    final n = store.countToday(dua);
    final done = n >= dua.count;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: const BoxDecoration(
        color: Color(0xFFF2F7FD),
        border: Border(top: BorderSide(color: AppColors.separator)),
      ),
      child: Row(children: [
        if (dua.repeated)
          Text('×${dua.count}',
              style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary)),
        const Spacer(),
        if (n > 0)
          IconButton(
            key: ValueKey('dua-reset-${dua.id}'),
            tooltip: 'Reset count',
            icon: const Icon(Icons.restart_alt, color: AppColors.primary),
            onPressed: () => store.resetCount(dua),
          ),
        Material(
          color: done ? Colors.green.shade600 : AppColors.primary,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            key: ValueKey('dua-count-${dua.id}'),
            borderRadius: BorderRadius.circular(18),
            onTap: done
                ? null
                : () {
                    final finished = store.tap(dua);
                    if (finished) {
                      HapticFeedback.mediumImpact();
                    } else {
                      HapticFeedback.selectionClick();
                    }
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(done ? Icons.check : Icons.touch_app,
                    color: Colors.white, size: 18),
                const SizedBox(width: 6),
                Text(
                    dua.repeated
                        ? '$n / ${dua.count}'
                        : (done ? 'Done' : 'Mark as read'),
                    key: ValueKey('dua-count-text-${dua.id}'),
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
