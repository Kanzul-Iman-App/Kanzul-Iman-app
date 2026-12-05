import 'package:flutter/material.dart';

import '../data/quran_repo.dart';
import '../data/surah_meta.dart';
import '../ui/widgets.dart';

class SurahIndexScreen extends StatelessWidget {
  /// When true, tapping a surah pops this screen with its page number
  /// instead of opening the reader.
  final bool pickPage;
  const SurahIndexScreen({super.key, this.pickPage = false});

  @override
  Widget build(BuildContext context) {
    final repo = QuranRepo.instance;
    return FramedScaffold(
      title: 'Surah Index',
      child: BlueList(
        itemCount: kSurahs.length,
        itemBuilder: (context, i) {
          final s = kSurahs[i];
          final page = repo.surahStartPage(s.number);
          return BlueTile(
            title: '${s.number} - ${s.nameEn}',
            subtitle: 'Page no:  $page',
            arabic: 'سورة ${s.nameAr}',
            onTap: () => pickPage
                ? Navigator.pop(context, page)
                : openReader(context, page),
          );
        },
      ),
    );
  }
}
