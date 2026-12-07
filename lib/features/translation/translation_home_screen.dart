import 'package:flutter/material.dart';

import '../../data/surah_meta.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'translation_data.dart';
import 'translation_reader_screen.dart';
import 'translation_search_screen.dart';

/// Kanzul Iman translation: language switch and the list of surahs.
class TranslationHomeScreen extends StatelessWidget {
  const TranslationHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = TranslationStore.instance;
    return FramedScaffold(
      title: 'Kanzul Iman Translation',
      actions: [
        IconButton(
          tooltip: 'Search translation',
          icon: const Icon(Icons.search),
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const TranslationSearchScreen()),
          ),
        ),
      ],
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => Column(children: [
          LanguageSwitch(
            value: store.languageCode,
            onChanged: store.setLanguage,
          ),
          const SizedBox(height: 10),
          FutureBuilder<TranslationText?>(
            future: store.text(store.current),
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done ||
                  snap.data != null) {
                return const SizedBox.shrink();
              }
              return const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: NotAddedNote(),
              );
            },
          ),
          Expanded(
            child: BlueList(
              itemCount: kSurahs.length,
              itemBuilder: (context, i) {
                final s = kSurahs[i];
                return BlueTile(
                  title: '${s.number} - ${s.nameEn}',
                  subtitle: '${s.ayahs} ayahs · ${s.meccan ? 'Makki' : 'Madani'}',
                  arabic: 'سورة ${s.nameAr}',
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => TranslationReaderScreen(surah: s.number)),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

/// English | हिन्दी switch in the blue tile style.
class LanguageSwitch extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  const LanguageSwitch({super.key, required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.primaryDark,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.tileBorder, width: 1.2),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(children: [
        for (final t in kTranslations)
          Expanded(
            child: Material(
              color: t.languageCode == value ? Colors.white : Colors.transparent,
              borderRadius: BorderRadius.circular(2),
              child: InkWell(
                borderRadius: BorderRadius.circular(2),
                onTap: () => onChanged(t.languageCode),
                child: SizedBox(
                  height: 40,
                  child: Center(
                    child: Text(t.languageName,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: t.languageCode == value
                              ? AppColors.primary
                              : Colors.white,
                        )),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Shown while the chosen language's Kanzul Iman text is not in the app.
class NotAddedNote extends StatelessWidget {
  const NotAddedNote({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: AppColors.tileBorder),
      ),
      child: const Row(children: [
        Icon(Icons.info_outline, color: AppColors.primary),
        SizedBox(width: 8),
        Expanded(
          child: Text(
            'The Kanzul Iman translation text for this language has not been '
            'added yet. The Arabic is shown meanwhile.',
            style: TextStyle(color: AppColors.primaryDark, fontSize: 13.5),
          ),
        ),
      ]),
    );
  }
}
