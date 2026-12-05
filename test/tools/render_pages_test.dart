// Renders sample Mushaf pages to build/preview/*.png for visual checks.
// Run: flutter test test/tools/render_pages_test.dart
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/reader/mushaf_page.dart';

import 'render_util.dart';

void main() {
  testWidgets('render pages', (tester) async {
    await tester.runAsync(loadPreviewFonts);
    tester.view.physicalSize = const Size(720, 1362);
    tester.view.devicePixelRatio = 1;
    final pages = const String.fromEnvironment('PAGES', defaultValue: '1,2,3,500')
        .split(',')
        .map(int.parse);
    for (final n in pages) {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Material(child: RepaintBoundary(
          key: key,
          child: MushafPage(page: QuranRepo.instance.pages[n - 1]),
        ),
        ),
      ));
      await tester.pump();
      await snapshot(tester, key, 'build/preview/page_$n.png');
    }
  });
}
