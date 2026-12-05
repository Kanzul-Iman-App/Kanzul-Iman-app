import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/data/quran_repo.dart';
import 'package:holy_quran/reader/layout.dart';
import 'package:holy_quran/ui/theme.dart';

Future<void> _load(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final f in files) {
    if (!File(f).existsSync()) continue;
    final b = File(f).readAsBytesSync();
    loader.addFont(Future.value(ByteData.view(b.buffer)));
  }
  await loader.load();
}

final _flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? 'C:/src/flutter';
final _materialFonts = '$_flutterRoot/bin/cache/artifacts/material_fonts';

/// Android's Arabic UI font, from Android Studio's layout preview fonts.
const kPreviewArabicFamily = kArabicFallbackFamily;
/// Android's Devanagari UI font, from the same folder.
const kPreviewDevanagariFamily = 'NotoSansDevanagariUI';
const _layoutlibFonts =
    'C:/Program Files/Android/Android Studio/plugins/design-tools/resources/layoutlib/data/fonts';

/// Loads the Mushaf font plus the fonts an Android phone would use (Roboto,
/// Noto Naskh Arabic UI), so preview renders show real glyphs instead of
/// test boxes. Falls back to Segoe UI when Roboto is not available.
Future<void> loadPreviewFonts() async {
  await _load(MushafLayout.fontFamily, ['assets/fonts/DigitalKhattIndoPak.otf']);
  final roboto = [
    for (final w in ['regular', 'italic', 'medium', 'mediumitalic', 'bold', 'bolditalic'])
      '$_materialFonts/roboto-$w.ttf'
  ];
  await _load('Roboto', [
    if (File(roboto.first).existsSync())
      ...roboto
    else ...[
      'C:/Windows/Fonts/segoeui.ttf',
      'C:/Windows/Fonts/segoeuii.ttf',
      'C:/Windows/Fonts/segoeuib.ttf',
    ],
  ]);
  await _load(kPreviewArabicFamily, [
    '$_layoutlibFonts/NotoNaskhArabicUI-Regular.ttf',
    '$_layoutlibFonts/NotoNaskhArabicUI-Bold.ttf',
  ]);
  // Android's Hindi font, for the Hindi translation.
  await _load(kPreviewDevanagariFamily, ['$_layoutlibFonts/NotoSansDevanagariUI-VF.ttf']);
  await _load('MaterialIcons', ['$_materialFonts/MaterialIcons-Regular.otf']);
  if (!QuranRepo.instance.loaded) {
    QuranRepo.instance.parse(File('assets/data/pages.json').readAsStringSync());
  }
}

Future<void> snapshot(WidgetTester tester, GlobalKey key, String path,
    {double pixelRatio = 1}) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final ui.Image img = await boundary.toImage(pixelRatio: pixelRatio);
    final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}
