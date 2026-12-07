import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import '../../data/quran_repo.dart';
import '../../data/surah_meta.dart';
import 'translation_data.dart';

/// Language code of the Arabic Quran text in the search (the translations use
/// their [TranslationInfo.languageCode]).
const kArabicSearchLang = 'ar';

/// Most results [SearchIndex.search] returns; [SearchResult.total] still counts
/// all of them.
const kSearchResultCap = 500;

// ---------------------------------------------------------------------------
// Normalisation
// ---------------------------------------------------------------------------

/// Text folded for matching, with the position in the original text of every
/// code unit of [text] (only when asked for).
class NormalizedText {
  final String text;
  final Int32List? map;
  const NormalizedText(this.text, this.map);
}

const _drop = -1;
const _space = -2;

/// Latin letters with diacritics and ligatures, folded to plain letters.
final Map<int, String> _latinFold = () {
  const groups = {
    'a': 'àáâãäåāăą',
    'c': 'çćĉċč',
    'd': 'ďđ',
    'e': 'èéêëēĕėęě',
    'g': 'ĝğġģ',
    'h': 'ĥħḥ',
    'i': 'ìíîïĩīĭįı',
    'j': 'ĵ',
    'k': 'ķ',
    'l': 'ĺļľŀł',
    'n': 'ñńņňŉ',
    'o': 'òóôõöøōŏő',
    'r': 'ŕŗř',
    's': 'śŝşšṣ',
    't': 'ţťŧṭ',
    'u': 'ùúûüũūŭůűų',
    'w': 'ŵ',
    'y': 'ýÿŷ',
    'z': 'źżžẓ',
  };
  final m = <int, String>{};
  groups.forEach((base, chars) {
    for (final c in chars.runes) {
      m[c] = base;
      final up = String.fromCharCode(c).toUpperCase();
      if (up.length == 1 && up.codeUnitAt(0) != c) m[up.codeUnitAt(0)] = base;
    }
  });
  m.addAll({
    0xDF: 'ss', 0xE6: 'ae', 0xC6: 'ae', 0x153: 'oe', 0x152: 'oe', //
    0xF0: 'd', 0xD0: 'd', 0xFE: 'th', 0xDE: 'th',
  });
  return m;
}();

bool _isApostrophe(int c) =>
    c == 0x27 || c == 0x60 || c == 0xB4 || c == 0x2BC || c == 0x2BB ||
    c == 0x2018 || c == 0x2019 || c == 0x201B || c == 0x2032;

/// Marks that carry no letter of their own: Latin combining diacritics,
/// Arabic harakat and Quranic annotation signs, the Devanagari nukta.
bool _isIgnorableMark(int c) =>
    (c >= 0x300 && c <= 0x36F) ||
    c == 0x93C ||
    (c >= 0x610 && c <= 0x61A) ||
    (c >= 0x64B && c <= 0x65F) ||
    c == 0x670 ||
    c == 0x640 || // tatweel
    (c >= 0x6D6 && c <= 0x6DC) ||
    (c >= 0x6DF && c <= 0x6ED) ||
    (c >= 0x898 && c <= 0x89F) ||
    (c >= 0x8CA && c <= 0x8FF) ||
    (c >= 0x200B && c <= 0x200F) ||
    (c >= 0x202A && c <= 0x202E) ||
    c == 0x2060 ||
    c == 0xFEFF;

/// Combining marks that belong to the letter before them; a highlight that
/// ends on that letter is stretched over them so the glyph is not split.
bool _isCombining(int c) =>
    _isIgnorableMark(c) ||
    (c >= 0x900 && c <= 0x903) ||
    (c >= 0x93A && c <= 0x94F) ||
    (c >= 0x951 && c <= 0x957) ||
    c == 0x962 ||
    c == 0x963;

/// What one code unit becomes: a code unit, [_drop] or [_space]; ligatures
/// are handled by the caller through [_latinFold].
int _fold(int c) {
  if (c >= 0x61 && c <= 0x7A) return c; // a-z
  if (c >= 0x30 && c <= 0x39) return c; // 0-9
  if (c >= 0x41 && c <= 0x5A) return c + 32; // A-Z
  if (c < 0x80) return _isApostrophe(c) ? _drop : _space;
  if (_isApostrophe(c) || _isIgnorableMark(c)) return _drop;
  // Devanagari: chandrabindu reads as anusvara; dandas are punctuation.
  if (c >= 0x900 && c <= 0x97F) {
    if (c == 0x901) return 0x902;
    // Precomposed nukta letters read as their base letter, like the
    // decomposed forms (letter + nukta, the nukta dropped).
    switch (c) {
      case 0x958:
        return 0x915; // qa -> ka
      case 0x959:
        return 0x916; // khha -> kha
      case 0x95A:
        return 0x917; // ghha -> ga
      case 0x95B:
        return 0x91C; // za -> ja
      case 0x95C:
        return 0x921; // dddha -> dda
      case 0x95D:
        return 0x922; // rha -> ddha
      case 0x95E:
        return 0x92B; // fa -> pha
      case 0x95F:
        return 0x92F; // yya -> ya
      case 0x929:
        return 0x928; // nnna -> na
      case 0x931:
        return 0x930; // rra -> ra
      case 0x934:
        return 0x933; // llla -> lla
    }
    if (c == 0x964 || c == 0x965) return _space;
    return c;
  }
  // Arabic letters and their spelling variants.
  if (c >= 0x600 && c <= 0x6FF) {
    switch (c) {
      case 0x622 || 0x623 || 0x625 || 0x671 || 0x672 || 0x673:
        return 0x627; // alef
      case 0x649 || 0x6CC || 0x6D2 || 0x626:
        return 0x64A; // ya
      case 0x629 || 0x6C1 || 0x6BE || 0x6C3:
        return 0x647; // ta marbuta / heh -> heh
      case 0x624:
        return 0x648; // waw with hamza
      case 0x6A9:
        return 0x643; // keheh -> kaf
    }
    if ((c >= 0x621 && c <= 0x64A) ||
        (c >= 0x66E && c <= 0x6D3) ||
        c == 0x6D5 ||
        (c >= 0x6FA && c <= 0x6FF)) {
      return c;
    }
    return _space; // punctuation, digits, the ayah marker
  }
  if (c >= 0x2000 && c <= 0x2BFF) return _space; // general punctuation, symbols
  if (c >= 0x3000 && c <= 0x303F) return _space;
  if (c >= 0xFE30 && c <= 0xFE4F) return _space;
  if (c >= 0xFF00 && c <= 0xFF0F) return _space;
  if (c >= 0xA0 && c <= 0xBF) return _space;
  if (c == 0xD7 || c == 0xF7) return _space;
  return c;
}

/// Folds [s] for matching: lower case, no punctuation (as single spaces), no
/// apostrophes, Latin diacritics folded, Devanagari nukta removed and
/// chandrabindu read as anusvara, Arabic harakat removed and alef / ya /
/// ta-marbuta variants unified.
String normalizeForSearch(String s) => normalizeWithMap(s, withMap: false).text;

NormalizedText normalizeWithMap(String s, {bool withMap = true}) {
  final out = StringBuffer();
  final map = withMap ? <int>[] : null;
  var len = 0;
  var pendingSpace = false;
  void emit(String piece, int from) {
    if (pendingSpace) {
      if (len > 0) {
        out.writeCharCode(0x20);
        map?.add(from);
        len++;
      }
      pendingSpace = false;
    }
    out.write(piece);
    for (var k = 0; k < piece.length; k++) {
      map?.add(from);
    }
    len += piece.length;
  }

  for (var i = 0; i < s.length; i++) {
    final c = s.codeUnitAt(i);
    final lig = c >= 0xC0 ? _latinFold[c] : null;
    if (lig != null) {
      emit(lig, i);
      continue;
    }
    final f = _fold(c);
    if (f == _drop) continue;
    if (f == _space) {
      pendingSpace = true;
      continue;
    }
    if (f >= 0xC0 && f < 0x250) {
      emit(String.fromCharCode(f).toLowerCase(), i);
    } else if (f >= 0x370 && f < 0x590) {
      emit(String.fromCharCode(f).toLowerCase(), i); // Greek, Cyrillic
    } else {
      emit(String.fromCharCode(f), i);
    }
  }
  return NormalizedText(
      out.toString(), map == null ? null : Int32List.fromList(map));
}

// ---------------------------------------------------------------------------
// Queries
// ---------------------------------------------------------------------------

final _refPattern = RegExp(r'^\s*(\d{1,3})\s*(?:[:.,/\-]\s*|\s+)(\d{1,3})\s*$');
final _surahNumberPattern = RegExp(r'^\s*(\d{1,3})\s*$');
final _quoted = RegExp(r'["“”„](.*?)(?:["“”„]|$)');

/// A parsed query: a verse reference, or terms that must all appear.
class SearchQuery {
  final String raw;

  /// Normalised terms; a quoted phrase is one term with its spaces.
  final List<String> terms;

  /// Set for "2:255" or "2 255", valid or not.
  final (int, int)? reference;

  /// Set for a lone number such as "36".
  final int? surahNumber;

  const SearchQuery(this.raw,
      {this.terms = const [], this.reference, this.surahNumber});

  bool get isReference => reference != null;
  bool get isEmpty => terms.isEmpty && reference == null && surahNumber == null;

  bool get referenceValid {
    final r = reference;
    if (r == null) return false;
    final (s, a) = r;
    return s >= 1 && s <= 114 && a >= 1 && a <= kSurahs[s - 1].ayahs;
  }

  factory SearchQuery.parse(String raw) {
    final ref = _refPattern.firstMatch(raw);
    if (ref != null) {
      return SearchQuery(raw,
          reference: (int.parse(ref.group(1)!), int.parse(ref.group(2)!)));
    }
    final num = _surahNumberPattern.firstMatch(raw);
    if (num != null) {
      return SearchQuery(raw, surahNumber: int.parse(num.group(1)!));
    }
    final terms = <String>[];
    final rest = raw.replaceAllMapped(_quoted, (m) {
      final phrase = normalizeForSearch(m.group(1)!).trim();
      if (phrase.isNotEmpty) terms.add(phrase);
      return ' ';
    });
    for (final t in normalizeForSearch(rest).split(' ')) {
      if (t.isNotEmpty && !terms.contains(t)) terms.add(t);
    }
    return SearchQuery(raw, terms: terms);
  }
}

/// One matching verse.
class SearchHit {
  final int surah;
  final int ayah;

  /// The verse as shown (empty when this language has no text for it).
  final String text;
  final List<String> _terms;

  SearchHit(this.surah, this.ayah, this.text, [this._terms = const []]);

  String get key => '$surah:$ayah';
  SurahInfo get surahInfo => kSurahs[surah - 1];

  /// Ranges of [text] to highlight, sorted and not overlapping.
  late final List<(int, int)> spans = matchSpans(text, _terms);
}

/// Ranges of [text] where any of [terms] (normalised) occur.
List<(int, int)> matchSpans(String text, List<String> terms) {
  if (terms.isEmpty || text.isEmpty) return const [];
  final n = normalizeWithMap(text);
  final map = n.map!;
  final raw = <(int, int)>[];
  for (final t in terms) {
    var from = 0;
    while (true) {
      final i = n.text.indexOf(t, from);
      if (i < 0) break;
      final start = map[i];
      var end = map[i + t.length - 1] + 1;
      // Keep surrogate pairs and trailing marks inside the highlight.
      if (end < text.length &&
          (text.codeUnitAt(end) & 0xFC00) == 0xDC00) {
        end++;
      }
      while (end < text.length &&
          (_isCombining(text.codeUnitAt(end)) ||
              _isApostrophe(text.codeUnitAt(end)) &&
                  end + 1 < text.length &&
                  _isCombining(text.codeUnitAt(end + 1)))) {
        end++;
      }
      raw.add((start, end));
      from = i + 1;
    }
  }
  raw.sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2 - b.$2);
  final merged = <(int, int)>[];
  for (final r in raw) {
    if (merged.isNotEmpty && r.$1 <= merged.last.$2) {
      final last = merged.removeLast();
      merged.add((last.$1, r.$2 > last.$2 ? r.$2 : last.$2));
    } else {
      merged.add(r);
    }
  }
  return merged;
}

/// The result of one search.
class SearchResult {
  final SearchQuery query;

  /// Surahs whose name (or number) matches the query.
  final List<SurahInfo> surahs;

  /// Matching verses in Quran order, at most the cap.
  final List<SearchHit> hits;

  /// Number of matching verses before the cap.
  final int total;

  const SearchResult(this.query,
      {this.surahs = const [], this.hits = const [], this.total = 0});

  bool get isEmpty => surahs.isEmpty && hits.isEmpty;
  bool get capped => total > hits.length;

  /// "2:255" style query naming a verse that does not exist.
  bool get invalidReference => query.isReference && !query.referenceValid;
}

// ---------------------------------------------------------------------------
// Surah names
// ---------------------------------------------------------------------------

const _articles = {'al', 'an', 'ar', 'as', 'ash', 'at', 'az', 'ad', 'adh'};

String _letters(String s) =>
    normalizeForSearch(s).replaceAll(' ', '').replaceAll('-', '');

final List<List<String>> _surahKeys = [
  for (final s in kSurahs) _keysFor(s),
];

List<String> _keysFor(SurahInfo s) {
  final lower = s.nameEn.toLowerCase();
  final keys = <String>{_letters(lower)};
  final dash = lower.indexOf('-');
  if (dash > 0 && _articles.contains(lower.substring(0, dash))) {
    keys.add(_letters(lower.substring(dash + 1)));
  } else if (dash > 0 && dash <= 4 && lower.length - dash > 4) {
    keys.add(_letters(lower.substring(dash + 1))); // Ali-'Imran -> imran
  }
  final ar = normalizeForSearch(s.nameAr).replaceAll(' ', '');
  keys.add(ar);
  if (ar.startsWith('ال')) keys.add(ar.substring(2));
  return keys.toList();
}

/// Surahs whose transliterated (or Arabic) name starts with [raw], ignoring
/// "Al-", "Surah", spaces, hyphens and apostrophes.
List<SurahInfo> matchSurahNames(String raw) {
  var q = normalizeForSearch(raw);
  q = q.replaceFirst(RegExp(r'^(surah|surat|sura|soorah)\s+'), '');
  q = q.replaceAll(' ', '');
  final arabic = q.isNotEmpty && q.codeUnitAt(0) >= 0x600 && q.codeUnitAt(0) <= 0x6FF;
  if (q.length < (arabic ? 2 : 3)) return const [];
  return [
    for (var i = 0; i < kSurahs.length; i++)
      if (_surahKeys[i].any((k) => k.startsWith(q))) kSurahs[i],
  ];
}

// ---------------------------------------------------------------------------
// The index
// ---------------------------------------------------------------------------

/// Search over the verses of one language, in Quran order.
class SearchIndex {
  final String lang;
  final Uint8List _surah;
  final Uint16List _ayah;
  final List<String> _text;
  final List<String> _norm;
  final Map<String, int> _pos;

  SearchIndex._(this.lang, this._surah, this._ayah, this._text, this._norm,
      this._pos);

  /// Builds the index from `"s:a" -> text`. Keys that are not verse
  /// references are skipped.
  factory SearchIndex.build(String lang, Map<String, String> verses) {
    final keys = <(int, int, String)>[];
    verses.forEach((k, v) {
      final c = k.indexOf(':');
      if (c < 0) return;
      final s = int.tryParse(k.substring(0, c));
      final a = int.tryParse(k.substring(c + 1));
      if (s == null || a == null || s < 1 || s > 114 || a < 1) return;
      keys.add((s, a, v));
    });
    keys.sort((x, y) => x.$1 != y.$1 ? x.$1 - y.$1 : x.$2 - y.$2);
    final n = keys.length;
    final surah = Uint8List(n), ayah = Uint16List(n);
    final text = List<String>.filled(n, ''), norm = List<String>.filled(n, '');
    final pos = <String, int>{};
    for (var i = 0; i < n; i++) {
      final (s, a, v) = keys[i];
      surah[i] = s;
      ayah[i] = a;
      text[i] = v;
      norm[i] = normalizeForSearch(v);
      pos['$s:$a'] = i;
    }
    return SearchIndex._(lang, surah, ayah, text, norm, pos);
  }

  int get length => _text.length;
  bool get isArabic => lang == kArabicSearchLang;

  String? verse(int surah, int ayah) {
    final i = _pos['$surah:$ayah'];
    return i == null ? null : _text[i];
  }

  /// Runs [query]: a verse reference ("2:255", "2 255"), a surah number or
  /// name, or words that must all appear (substring match on the folded
  /// text; "quoted phrases" match as a whole). [surah] limits verse matches
  /// to one surah.
  SearchResult search(String query, {int? surah, int limit = kSearchResultCap}) {
    final q = SearchQuery.parse(query);
    if (q.isEmpty) return SearchResult(q);
    if (q.isReference) {
      if (!q.referenceValid) return SearchResult(q);
      final (s, a) = q.reference!;
      return SearchResult(q,
          hits: [SearchHit(s, a, verse(s, a) ?? '')], total: 1);
    }
    if (q.surahNumber != null) {
      final s = q.surahNumber!;
      return SearchResult(q,
          surahs: s >= 1 && s <= 114 ? [kSurahs[s - 1]] : const []);
    }
    final surahs = query.contains(RegExp('["“”„]'))
        ? const <SurahInfo>[]
        : matchSurahNames(query);
    final hits = <SearchHit>[];
    var total = 0;
    var from = 0, to = length;
    if (surah != null) {
      from = _lowerBound(surah);
      to = _lowerBound(surah + 1);
    }
    for (var i = from; i < to; i++) {
      final t = _norm[i];
      var ok = true;
      for (final term in q.terms) {
        if (!t.contains(term)) {
          ok = false;
          break;
        }
      }
      if (!ok) continue;
      total++;
      if (hits.length < limit) {
        hits.add(SearchHit(_surah[i], _ayah[i], _text[i], q.terms));
      }
    }
    return SearchResult(q, surahs: surahs, hits: hits, total: total);
  }

  int _lowerBound(int surah) {
    var lo = 0, hi = length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_surah[mid] < surah) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }
}

SearchIndex _buildIndex((String, Map<String, String>) args) =>
    SearchIndex.build(args.$1, args.$2);

/// The Arabic text of every verse as `"s:a" -> text`, from [QuranRepo].
Map<String, String> arabicVerses(QuranRepo repo) => {
      for (final s in kSurahs)
        for (var a = 1; a <= s.ayahs; a++)
          '${s.number}:$a': repo.ayahText(s.number, a),
    };

/// Builds and caches one [SearchIndex] per language.
class TranslationSearch {
  TranslationSearch._();

  static final Map<String, Future<SearchIndex?>> _cache = {};

  /// Build indexes in a background isolate. Building one language (about
  /// 6,236 verses) took 130-150 ms in a debug test run, more than a frame
  /// budget allows, so it runs off the UI thread.
  static bool useIsolate = true;

  /// The index for [lang] (a translation language code or
  /// [kArabicSearchLang]), or null when that text is not in the app.
  static Future<SearchIndex?> index(String lang) {
    final d = _debugIndexes;
    if (d != null) return Future.value(d[lang]);
    return _cache.putIfAbsent(lang, () => _load(lang));
  }

  static Future<SearchIndex?> _load(String lang) async {
    Map<String, String>? verses;
    if (lang == kArabicSearchLang) {
      final repo = QuranRepo.instance;
      try {
        await repo.load();
      } catch (_) {
        return null;
      }
      if (!repo.loaded) return null;
      verses = arabicVerses(repo);
    } else {
      final info = kTranslations.where((t) => t.languageCode == lang);
      if (info.isEmpty) return null;
      verses = (await TranslationStore.instance.text(info.first))?.verses;
    }
    if (verses == null || verses.isEmpty) return null;
    if (useIsolate) return compute(_buildIndex, (lang, verses));
    return SearchIndex.build(lang, verses);
  }

  /// Languages that can be searched, in [kTranslations] order, then Arabic.
  static Future<List<String>> availableLanguages() async {
    final d = _debugIndexes;
    if (d != null) {
      return [
        for (final t in kTranslations)
          if (d.containsKey(t.languageCode)) t.languageCode,
        if (d.containsKey(kArabicSearchLang)) kArabicSearchLang,
      ];
    }
    final out = <String>[];
    for (final t in kTranslations) {
      if (await TranslationStore.instance.text(t) != null) {
        out.add(t.languageCode);
      }
    }
    out.add(kArabicSearchLang);
    return out;
  }

  static Map<String, SearchIndex>? _debugIndexes;

  /// For tests: use [indexes] instead of loading files; only their languages
  /// are offered.
  @visibleForTesting
  static void debugUse(Map<String, SearchIndex> indexes) =>
      _debugIndexes = Map.of(indexes);

  @visibleForTesting
  static void debugReset() {
    _cache.clear();
    _debugIndexes = null;
  }
}
