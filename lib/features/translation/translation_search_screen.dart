import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/surah_meta.dart';
import '../../ui/theme.dart';
import 'translation_data.dart';
import 'translation_reader_screen.dart';
import 'translation_search.dart';

/// shared_preferences key of the recent searches (newest first).
const kRecentSearchesKey = 'translation.recent_searches';
const _maxRecent = 10;
const _debounce = Duration(milliseconds: 250);
const _highlight = Color(0xFFFFE082);

/// Search across the Kanzul Iman translation (English or Hindi) or the Arabic
/// text; a result opens the translation reader at that verse.
class TranslationSearchScreen extends StatefulWidget {
  /// Text to search for on opening.
  final String? initialQuery;
  const TranslationSearchScreen({super.key, this.initialQuery});

  @override
  State<TranslationSearchScreen> createState() =>
      _TranslationSearchScreenState();
}

class _TranslationSearchScreenState extends State<TranslationSearchScreen> {
  final _ctl = TextEditingController();
  Timer? _timer;
  List<String> _languages = const [];
  late String _lang = TranslationStore.instance.languageCode;
  int? _scope; // surah, or null for the whole Quran
  SearchIndex? _index;
  bool _loading = true;
  bool _missing = false;
  SearchResult? _result;
  List<String> _recent = const [];

  @override
  void initState() {
    super.initState();
    _ctl.text = widget.initialQuery ?? '';
    _init();
  }

  Future<void> _init() async {
    final langs = await TranslationSearch.availableLanguages();
    final p = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _languages = langs;
      _recent = p.getStringList(kRecentSearchesKey) ?? const [];
      if (!langs.contains(_lang) && langs.isNotEmpty) _lang = langs.first;
    });
    await _loadIndex();
  }

  Future<void> _loadIndex() async {
    final lang = _lang;
    setState(() => _loading = true);
    final idx = await TranslationSearch.index(lang);
    if (!mounted || lang != _lang) return;
    setState(() {
      _index = idx;
      _missing = idx == null;
      _loading = false;
    });
    _run();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ctl.dispose();
    super.dispose();
  }

  void _onChanged(String _) {
    _timer?.cancel();
    _timer = Timer(_debounce, _run);
    setState(() {}); // clear button, recent list
  }

  void _run() {
    _timer?.cancel();
    final idx = _index;
    final q = _ctl.text;
    setState(() {
      _result = idx == null || q.trim().isEmpty
          ? null
          : idx.search(q, surah: _scope);
    });
  }

  Future<void> _remember(String q) async {
    q = q.trim();
    if (q.isEmpty) return;
    final list = [q, ..._recent.where((r) => r != q)].take(_maxRecent).toList();
    setState(() => _recent = list);
    final p = await SharedPreferences.getInstance();
    await p.setStringList(kRecentSearchesKey, list);
  }

  Future<void> _clearRecent() async {
    setState(() => _recent = const []);
    final p = await SharedPreferences.getInstance();
    await p.remove(kRecentSearchesKey);
  }

  void _open(int surah, [int? ayah]) {
    _remember(_ctl.text);
    // Show the verse in the language it was found in.
    final store = TranslationStore.instance;
    if (_lang != kArabicSearchLang && store.languageCode != _lang) {
      store.setLanguage(_lang);
    }
    Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => TranslationReaderScreen(surah: surah, ayah: ayah)),
    );
  }

  void _useQuery(String q) {
    _ctl.text = q;
    _ctl.selection = TextSelection.collapsed(offset: q.length);
    _run();
  }

  String _langName(String code) => code == kArabicSearchLang
      ? 'العربية'
      : kTranslations.firstWhere((t) => t.languageCode == code).languageName;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
        titleSpacing: 0,
        title: TextField(
          key: const ValueKey('search-field'),
          controller: _ctl,
          autofocus: true,
          onChanged: _onChanged,
          onSubmitted: (q) {
            _run();
            _remember(q);
          },
          textInputAction: TextInputAction.search,
          cursorColor: Colors.white,
          style: const TextStyle(color: Colors.white, fontSize: 18),
          decoration: const InputDecoration(
            hintText: 'Search the translation',
            hintStyle: TextStyle(color: AppColors.subtitle),
            border: InputBorder.none,
          ),
        ),
        actions: [
          if (_ctl.text.isNotEmpty)
            IconButton(
              tooltip: 'Clear',
              icon: const Icon(Icons.close),
              onPressed: () {
                _ctl.clear();
                _run();
              },
            ),
        ],
      ),
      body: Column(children: [
        _filters(),
        const Divider(height: 1, color: AppColors.separator),
        Expanded(child: _body()),
      ]),
    );
  }

  Widget _filters() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
      child: Row(children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final l in _languages)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    key: ValueKey('lang-$l'),
                    label: Text(_langName(l)),
                    selected: l == _lang,
                    selectedColor: AppColors.light,
                    onSelected: (_) {
                      if (l == _lang) return;
                      setState(() => _lang = l);
                      _loadIndex();
                    },
                  ),
                ),
            ]),
          ),
        ),
        DropdownButton<int?>(
          key: const ValueKey('scope'),
          value: _scope,
          underline: const SizedBox.shrink(),
          style: const TextStyle(color: AppColors.primaryDark, fontSize: 14),
          items: [
            const DropdownMenuItem<int?>(value: null, child: Text('All surahs')),
            for (final s in kSurahs)
              DropdownMenuItem<int?>(
                  value: s.number, child: Text('${s.number}. ${s.nameEn}')),
          ],
          onChanged: (v) {
            setState(() => _scope = v);
            _run();
          },
        ),
      ]),
    );
  }

  Widget _body() {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_missing) {
      return const _Message(
        icon: Icons.info_outline,
        title: 'This text has not been added yet',
        tips: [],
      );
    }
    final r = _result;
    if (_ctl.text.trim().isEmpty || r == null) return _recentList();
    if (r.isEmpty) {
      return _Message(
        icon: Icons.search_off,
        title: r.invalidReference
            ? 'There is no verse ${r.query.raw.trim()}'
            : 'No verses found',
        tips: [
          'Try fewer or shorter words',
          'Try a verse number, such as 2:255',
          'Try a surah name, such as Yusuf',
          if (_scope != null) 'Search all surahs instead of one',
        ],
      );
    }
    final arabic = _index!.isArabic;
    final count = r.total == 0
        ? '${r.surahs.length} ${r.surahs.length == 1 ? 'surah' : 'surahs'}'
        : r.capped
            ? 'Showing ${r.hits.length} of ${r.total} verses'
            : '${r.total} ${r.total == 1 ? 'verse' : 'verses'}';
    return ListView.builder(
      key: const ValueKey('results'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
      itemCount: 1 + r.surahs.length + r.hits.length,
      itemBuilder: (context, i) {
        if (i == 0) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 6, left: 2),
            child: Text(count,
                key: const ValueKey('result-count'),
                style: const TextStyle(
                    color: AppColors.primaryDark, fontWeight: FontWeight.w600)),
          );
        }
        i--;
        if (i < r.surahs.length) {
          final s = r.surahs[i];
          return _SurahCard(s, onTap: () => _open(s.number));
        }
        final h = r.hits[i - r.surahs.length];
        return _HitCard(h, arabic: arabic, onTap: () => _open(h.surah, h.ayah));
      },
    );
  }

  Widget _recentList() {
    if (_recent.isEmpty) {
      return const _Message(
        icon: Icons.search,
        title: 'Search the Kanzul Iman translation',
        tips: [
          'Type words, such as: mercy of Allah',
          'Put a phrase in quotes: "the Lord of the worlds"',
          'Go to a verse: 2:255 or 2 255',
          'Find a surah by name: Yusuf',
        ],
      );
    }
    return ListView(
      key: const ValueKey('recent'),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 24),
      children: [
        Row(children: [
          const Expanded(
            child: Text('Recent searches',
                style: TextStyle(
                    color: AppColors.primaryDark, fontWeight: FontWeight.w600)),
          ),
          TextButton(onPressed: _clearRecent, child: const Text('CLEAR')),
        ]),
        for (final q in _recent)
          Card(
            margin: const EdgeInsets.only(bottom: 4),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.history, color: AppColors.primary),
              title: Text(q),
              onTap: () => _useQuery(q),
            ),
          ),
      ],
    );
  }
}

class _SurahCard extends StatelessWidget {
  final SurahInfo s;
  final VoidCallback onTap;
  const _SurahCard(this.s, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.primary,
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        onTap: onTap,
        leading: const Icon(Icons.menu_book, color: Colors.white),
        title: Text('Surah ${s.nameEn}',
            style: const TextStyle(color: Colors.white, fontSize: 16)),
        subtitle: Text('${s.number} · ${s.ayahs} ayahs',
            style: const TextStyle(color: AppColors.subtitle)),
        trailing: Text(s.nameAr,
            textDirection: TextDirection.rtl,
            style: const TextStyle(color: Colors.white, fontSize: 20)),
      ),
    );
  }
}

class _HitCard extends StatelessWidget {
  final SearchHit hit;
  final bool arabic;
  final VoidCallback onTap;
  const _HitCard(this.hit, {required this.arabic, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final text = hit.text;
    final base = TextStyle(
      color: Colors.black87,
      fontSize: arabic ? 21 : 15.5,
      height: arabic ? 1.8 : 1.4,
    );
    final spans = <TextSpan>[];
    var at = 0;
    for (final (s, e) in hit.spans) {
      if (s > at) spans.add(TextSpan(text: text.substring(at, s)));
      spans.add(TextSpan(
        text: text.substring(s, e),
        style: const TextStyle(
            fontWeight: FontWeight.bold, backgroundColor: _highlight),
      ));
      at = e;
    }
    if (at < text.length) spans.add(TextSpan(text: text.substring(at)));
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: InkWell(
        key: ValueKey('hit-${hit.key}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('${hit.surahInfo.nameEn} ${hit.key}',
                  style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                      fontSize: 14)),
              const SizedBox(height: 4),
              if (text.isEmpty)
                const Text('No translation for this verse; tap to read it.',
                    style: TextStyle(
                        color: Colors.black54, fontStyle: FontStyle.italic))
              else
                Text.rich(
                  TextSpan(style: base, children: spans),
                  textDirection: arabic ? TextDirection.rtl : null,
                  maxLines: arabic ? 6 : 8,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<String> tips;
  const _Message({required this.icon, required this.title, required this.tips});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
      children: [
        Icon(icon, size: 48, color: AppColors.primary),
        const SizedBox(height: 12),
        Text(title,
            textAlign: TextAlign.center,
            style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 17,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 12),
        for (final t in tips)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text('• $t',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.primaryDark)),
          ),
      ],
    );
  }
}
