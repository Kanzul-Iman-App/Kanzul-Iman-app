import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/reader/layout.dart';

Future<void> _load(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    if (!File(f).existsSync()) continue;
    final b = File(f).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(b.buffer)));
  }
  await loader.load();
}

/// Loads the Mushaf font plus a Windows UI font standing in for Roboto, so
/// preview renders show real glyphs instead of test boxes.
Future<void> loadPreviewFonts() async {
  await _load(MushafLayout.fontFamily, ['assets/fonts/DigitalKhattIndoPak.otf']);
  await _load('Roboto', [
    'C:/Windows/Fonts/segoeui.ttf',
    'C:/Windows/Fonts/segoeuii.ttf',
    'C:/Windows/Fonts/segoeuib.ttf',
  ]);
  await _load('MaterialIcons', [
    '${Platform.environment['FLUTTER_ROOT'] ?? 'C:/src/flutter'}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'
  ]);
  if (!QuranRepo.instance.loaded) {
    QuranRepo.instance.parse(File('assets/data/pages.json').readAsStringSync());
  }
}

Future<void> snapshot(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final ui.Image img = await boundary.toImage(pixelRatio: 1);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
