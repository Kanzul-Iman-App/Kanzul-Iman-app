import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/quran_repo.dart';
import '../../data/surah_meta.dart';
import '../../reader/layout.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'translation_data.dart';
import 'translation_home_screen.dart';

const _bismillah = 'بِسْمِ اللّٰهِ الرَّحْمٰنِ الرَّحِيْمِ';

/// One surah, ayah by ayah: the Arabic with its Kanzul Iman translation.
class TranslationReaderScreen extends StatelessWidget {
  final int surah;
  const TranslationReaderScreen({super.key, required this.surah});

  SurahInfo get _s => kSurahs[surah - 1];

  void _openInMushaf(BuildContext context, int ayah) =>
      openReader(context, QuranRepo.instance.pageOfAyah(surah, ayah));

  @override
  Widget build(BuildContext context) {
    final store = TranslationStore.instance;
    return ListenableBuilder(
      listenable: store,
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
              onPressed: () => _openInMushaf(context, 1),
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
        body: FutureBuilder<TranslationText?>(
          future: store.text(store.current),
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            final text = snap.data;
            return ListView.builder(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 24),
              itemCount: _s.ayahs + 1,
              itemBuilder: (context, i) {
                if (i == 0) return _SurahHeading(_s, missing: text == null);
                return AyahCard(
                  surah: surah,
                  ayah: i,
                  translation: text?.verse(surah, i),
                  info: store.current,
                  fontSize: store.fontSize,
                  showArabic: store.showArabic,
                  onOpenInMushaf: () => _openInMushaf(context, i),
                );
              },
            );
          },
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

  const AyahCard({
    super.key,
    required this.surah,
    required this.ayah,
    required this.translation,
    required this.info,
    required this.fontSize,
    required this.showArabic,
    required this.onOpenInMushaf,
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
        color: Colors.white,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.separator),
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
              PopupMenuButton<String>(
                tooltip: 'Ayah options',
                icon: const Icon(Icons.more_horiz, color: AppColors.primary),
                onSelected: (v) {
                  if (v == 'copy') _copy(context, arabic);
                  if (v == 'mushaf') onOpenInMushaf();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'copy', child: Text('Copy')),
                  PopupMenuItem(value: 'mushaf', child: Text('Open in Mushaf')),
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
