import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A translation the app knows about. Only Kanzul Iman, the translation of
/// Imam Ahmad Raza Khan, is offered, in English and Hindi.
///
/// The text itself lives in [asset], written by tool/import_translation.dart
/// (format: see assets/translations/README.md). Until that file is added the
/// app shows the Arabic with a "not added yet" note.
class TranslationInfo {
  final String id;
  final String languageCode;
  final String languageName; // in its own script, for the switch
  final String title;
  final TextDirection direction;

  const TranslationInfo({
    required this.id,
    required this.languageCode,
    required this.languageName,
    required this.title,
    this.direction = TextDirection.ltr,
  });

  String get asset => 'assets/translations/$id.json';
}

const List<TranslationInfo> kTranslations = [
  TranslationInfo(
    id: 'kanzul_iman_en',
    languageCode: 'en',
    languageName: 'English',
    title: 'Kanzul Iman (English)',
  ),
  TranslationInfo(
    id: 'kanzul_iman_hi',
    languageCode: 'hi',
    languageName: 'हिन्दी',
    title: 'कन्ज़ुल ईमान (हिन्दी)',
  ),
];

/// The loaded text of one translation.
class TranslationText {
  final TranslationInfo info;
  final String translator;
  final String source;
  final Map<String, String> verses; // "surah:ayah" -> text

  const TranslationText(this.info, this.translator, this.source, this.verses);

  String? verse(int surah, int ayah) => verses['$surah:$ayah'];
  int get verseCount => verses.length;
}

/// Loads translation files and keeps the reader's choices.
class TranslationStore extends ChangeNotifier {
  TranslationStore._();
  static final TranslationStore instance = TranslationStore._();

  SharedPreferences? _p;
  String languageCode = kTranslations.first.languageCode;
  double fontSize = 18;
  bool showArabic = true;

  final Map<String, Future<TranslationText?>> _cache = {};

  TranslationInfo get current => kTranslations.firstWhere(
      (t) => t.languageCode == languageCode,
      orElse: () => kTranslations.first);

  Future<void> load() async {
    final p = _p = await SharedPreferences.getInstance();
    languageCode = p.getString('tr.lang') ?? languageCode;
    fontSize = p.getDouble('tr.fontSize') ?? fontSize;
    showArabic = p.getBool('tr.showArabic') ?? showArabic;
  }

  void setLanguage(String code) {
    languageCode = code;
    _p?.setString('tr.lang', code);
    notifyListeners();
  }

  void setFontSize(double v) {
    fontSize = v.clamp(12, 32);
    _p?.setDouble('tr.fontSize', fontSize);
    notifyListeners();
  }

  void setShowArabic(bool v) {
    showArabic = v;
    _p?.setBool('tr.showArabic', v);
    notifyListeners();
  }

  /// The text of [info], or null while its file has not been added.
  Future<TranslationText?> text(TranslationInfo info) =>
      _cache.putIfAbsent(info.id, () => _read(info));

  static Future<TranslationText?> _read(TranslationInfo info) async {
    final String raw;
    try {
      raw = await rootBundle.loadString(info.asset);
    } catch (_) {
      return null; // not added yet
    }
    return parse(info, raw);
  }

  static TranslationText parse(TranslationInfo info, String raw) {
    final j = jsonDecode(raw) as Map<String, dynamic>;
    return TranslationText(
      info,
      j['translator'] as String? ?? '',
      j['source'] as String? ?? '',
      (j['verses'] as Map<String, dynamic>).cast<String, String>(),
    );
  }
}
