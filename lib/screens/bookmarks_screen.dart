import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/app_state.dart';
import '../data/quran_repo.dart';
import '../features/progress/verse_bookmark_ui.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

class BookmarksScreen extends StatelessWidget {
  /// When true, tapping a bookmark pops this screen with its page number.
  final bool pickPage;
  const BookmarksScreen({super.key, this.pickPage = false});

  @override
  Widget build(BuildContext context) {
    final state = AppState.instance;
    return FramedScaffold(
      title: 'Bookmarks',
      actions: pickPage
          ? null
          : [
              IconButton(
                tooltip: 'Translation bookmarks',
                icon: const Icon(Icons.translate),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const TranslationBookmarksScreen())),
              ),
            ],
      fab: FloatingActionButton(
        tooltip: 'Add bookmark',
        onPressed: () => _add(context),
        child: const Icon(Icons.add, size: 36),
      ),
      child: ListenableBuilder(
        listenable: state,
        builder: (context, _) {
          final list = state.bookmarks;
          if (list.isEmpty) return const _EmptyBookmarks();
          return BlueList(
            shrinkWrap: true,
            itemCount: list.length,
            itemBuilder: (context, i) {
              final b = list[i];
              return BlueTile(
                title: b.title,
                subtitle: 'Page no. ${b.page}',
                onTap: () => pickPage
                    ? Navigator.pop(context, b.page)
                    : openReader(context, b.page),
                onLongPress: () => _actions(context, b),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final result = await showDialog<(int, String)>(
      context: context,
      builder: (_) => const BookmarkDialog(),
    );
    if (result == null) return;
    AppState.instance.addBookmark(result.$1, title: result.$2);
  }

  Future<void> _actions(BuildContext context, Bookmark b) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            title: Text(b.title,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
            subtitle: Text('Page no. ${b.page}'),
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.menu_book, color: AppColors.primary),
            title: const Text('Open'),
            onTap: () => Navigator.pop(c, 'open'),
          ),
          ListTile(
            leading: const Icon(Icons.edit, color: AppColors.primary),
            title: const Text('Rename'),
            onTap: () => Navigator.pop(c, 'rename'),
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const Text('Delete'),
            onTap: () => Navigator.pop(c, 'delete'),
          ),
        ]),
      ),
    );
    if (!context.mounted || action == null) return;
    final state = AppState.instance;
    switch (action) {
      case 'open':
        pickPage ? Navigator.pop(context, b.page) : openReader(context, b.page);
      case 'rename':
        final title = await showDialog<String>(
          context: context,
          builder: (_) => _RenameDialog(initial: b.title),
        );
        if (title != null) state.renameBookmark(b, title);
      case 'delete':
        final index = state.bookmarks.indexOf(b);
        state.removeBookmark(b);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(
            content: Text('Deleted "${b.title}"'),
            action: SnackBarAction(
              label: 'UNDO',
              onPressed: () => state.restoreBookmark(index, b),
            ),
          ));
    }
  }
}

class _EmptyBookmarks extends StatelessWidget {
  const _EmptyBookmarks();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.bookmarks_outlined, size: 64, color: AppColors.primary),
          SizedBox(height: 14),
          Text('No bookmarks yet',
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDark)),
          SizedBox(height: 8),
          Text(
            'Tap + to bookmark a page, or tap the tag icon while reading.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15.5, color: AppColors.primaryDark),
          ),
        ]),
      ),
    );
  }
}

/// Dialog for a new bookmark: page number and title. The title follows the
/// page ("Surah …") until the user types their own.
class BookmarkDialog extends StatefulWidget {
  final int? initialPage;
  const BookmarkDialog({super.key, this.initialPage});

  @override
  State<BookmarkDialog> createState() => _BookmarkDialogState();
}

class _BookmarkDialogState extends State<BookmarkDialog> {
  late final int _max = QuranRepo.instance.pageCount;
  late final TextEditingController _page = TextEditingController(
      text: '${(widget.initialPage ?? AppState.instance.lastPage).clamp(1, _max)}');
  late final TextEditingController _title =
      TextEditingController(text: AppState.defaultTitle(int.parse(_page.text)));
  bool _titleEdited = false;
  String? _error;

  @override
  void dispose() {
    _page.dispose();
    _title.dispose();
    super.dispose();
  }

  void _pageChanged(String v) {
    final n = int.tryParse(v.trim());
    setState(() {
      _error = null;
      if (!_titleEdited && n != null && n >= 1 && n <= _max) {
        _title.text = AppState.defaultTitle(n);
      }
    });
  }

  void _save() {
    final n = int.tryParse(_page.text.trim());
    if (n == null || n < 1 || n > _max) {
      setState(() => _error = 'Enter a page from 1 to $_max');
      return;
    }
    Navigator.pop(context, (n, _title.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add bookmark'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(
          controller: _page,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: 'Page number',
            hintText: '1 – $_max',
            errorText: _error,
          ),
          onChanged: _pageChanged,
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Title'),
          onChanged: (_) => _titleEdited = true,
          onSubmitted: (_) => _save(),
        ),
      ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
        TextButton(onPressed: _save, child: const Text('SAVE')),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  final String initial;
  const _RenameDialog({required this.initial});

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _ctl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename bookmark'),
      content: TextField(
        controller: _ctl,
        autofocus: true,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Title'),
        onSubmitted: (v) => Navigator.pop(context, v),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
        TextButton(
            onPressed: () => Navigator.pop(context, _ctl.text),
            child: const Text('SAVE')),
      ],
    );
  }
}
