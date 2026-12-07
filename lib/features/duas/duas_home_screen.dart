import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../translation/translation_data.dart';
import 'dua_list_screen.dart';
import 'duas_data.dart';
import 'duas_store.dart';

/// Loads the module's saved state (the registry's init).
Future<void> initDuasModule() => DuasStore.instance.load();

/// Duas & Adhkar: the categories, a search box and the favourites.
class DuasHomeScreen extends StatefulWidget {
  const DuasHomeScreen({super.key});

  @override
  State<DuasHomeScreen> createState() => _DuasHomeScreenState();
}

class _DuasHomeScreenState extends State<DuasHomeScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  void _openDua(Dua d) => _open(DuaListScreen(title: d.title, duas: [d]));

  static List<Dua> search(String query, TranslationText? tr) {
    final words = query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .toList();
    if (words.isEmpty) return const [];
    return [
      for (final d in kDuas)
        if (_matches(duaSearchText(d, tr).toLowerCase(), words)) d
    ];
  }

  static bool _matches(String text, List<String> words) =>
      words.every(text.contains);

  @override
  Widget build(BuildContext context) {
    final store = DuasStore.instance;
    return FramedScaffold(
      title: 'Duas & Adhkar',
      showBanner: false,
      child: KanzulImanBuilder(
        builder: (context, _, tr) => ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final results = search(_query, tr);
            final favs = store.favourites;
            return ListView(
              key: const ValueKey('duas-home-list'),
              padding: EdgeInsets.zero,
              children: [
                TextField(
                  key: const ValueKey('duas-search'),
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'Search duas',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear',
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                if (_query.isNotEmpty) ...[
                  _SectionTitle(
                      results.isEmpty ? 'No duas found' : 'Results (${results.length})'),
                  _Panel(children: [
                    for (final d in results)
                      _DuaTile(
                        key: ValueKey('duas-result-${d.id}'),
                        title: d.title,
                        subtitle: d.category.title,
                        onTap: () => _openDua(d),
                      ),
                  ]),
                ] else ...[
                  _Panel(children: [
                    for (final c in DuaCategory.values)
                      _categoryTile(store, c),
                  ]),
                  const SizedBox(height: 10),
                  _SectionTitle('Favourites (${favs.length})'),
                  if (favs.isEmpty)
                    const Padding(
                      padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                      child: Text(
                          'Tap the star on a dua to keep it here.',
                          style: TextStyle(
                              fontStyle: FontStyle.italic,
                              color: Color(0xFF37474F))),
                    )
                  else
                    _Panel(children: [
                      _DuaTile(
                        key: const ValueKey('duas-fav-all'),
                        title: 'All favourites',
                        subtitle: '${favs.length} duas',
                        trailing:
                            const Icon(Icons.star, color: Colors.amber),
                        onTap: () => _open(
                            DuaListScreen(title: 'Favourites', duas: favs)),
                      ),
                      for (final d in favs)
                        _DuaTile(
                          key: ValueKey('duas-fav-tile-${d.id}'),
                          title: d.title,
                          subtitle: d.category.title,
                          onTap: () => _openDua(d),
                        ),
                    ]),
                ],
                const DuasScholarNote(),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _categoryTile(DuasStore store, DuaCategory c) {
    final list = duasIn(c);
    var subtitle = '${list.length} duas';
    if (c.hasProgress) {
      final (done, total) = store.progress(list);
      subtitle += ' · today $done/$total';
    }
    return _DuaTile(
      key: ValueKey('duas-cat-${c.name}'),
      title: c.title,
      subtitle: subtitle,
      trailing: Icon(c.icon, color: Colors.white),
      onTap: () => _open(DuaListScreen.category(c)),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String text;
  const _SectionTitle(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
        child: Text(text,
            style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 16,
                fontWeight: FontWeight.w600)),
      );
}

/// A tile in the look of [BlueTile] whose subtitle wraps instead of
/// overflowing, so long counts ("12 duas · today 0/12") fit narrow phones and
/// large font sizes.
class _DuaTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _DuaTile({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.white24,
        child: Container(
          decoration: const BoxDecoration(
            border: Border.symmetric(
              vertical: BorderSide(color: AppColors.tileBorder, width: 2),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(3, 7, 4, 5),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 16)),
                  const SizedBox(height: 1.5),
                  Text(subtitle,
                      style: const TextStyle(
                          color: AppColors.subtitle,
                          fontSize: 14,
                          fontStyle: FontStyle.italic)),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 8), trailing!],
          ]),
        ),
      ),
    );
  }
}

/// Tiles in the blue panel style of the index screens.
class _Panel extends StatelessWidget {
  final List<Widget> children;
  const _Panel({required this.children});

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.separator,
        border: Border.all(color: AppColors.tileBorder, width: 1.2),
      ),
      child: Column(children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 2.2),
          children[i],
        ],
      ]),
    );
  }
}
