import 'package:flutter/material.dart';

import '../data/juz_meta.dart';
import '../data/quran_repo.dart';
import '../ui/widgets.dart';

class JuzIndexScreen extends StatelessWidget {
  /// When true, tapping a juz pops this screen with its page number.
  final bool pickPage;
  const JuzIndexScreen({super.key, this.pickPage = false});

  @override
  Widget build(BuildContext context) {
    final repo = QuranRepo.instance;
    return FramedScaffold(
      title: 'Juz Index',
      child: BlueList(
        itemCount: kJuz.length,
        itemBuilder: (context, i) {
          final j = kJuz[i];
          final page = repo.juzStartPage(j.number);
          return BlueTile(
            title: '${j.number} - ${j.nameEn}',
            subtitle: 'Page no. $page',
            arabic: j.nameAr,
            onTap: () => pickPage
                ? Navigator.pop(context, page)
                : openReader(context, page),
          );
        },
      ),
    );
  }
}
