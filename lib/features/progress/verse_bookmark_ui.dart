import 'package:flutter/material.dart';

import '../../data/surah_meta.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import '../translation/translation_reader_screen.dart';
import 'progress_store.dart';

String verseRef(int surah, int ayah) =>
    '${kSurahs[surah - 1].nameEn} $surah:$ayah';

/// Bookmarks or un-bookmarks a verse, with a snack bar (and undo on remove).
void toggleVerseBookmark(BuildContext context, int surah, int ayah) {
  final store = ReadingProgressStore.instance;
  final m = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
  final old = store.bookmarkOf(surah, ayah);
  if (old != null) {
    final index = store.bookmarks.indexOf(old);
    store.removeBookmark(surah, ayah);
    m.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: Text('Bookmark removed — ${verseRef(surah, ayah)}'),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () => store.restoreBookmark(index, old),
        ),
      ),
    );
  } else {
    store.addBookmark(surah, ayah);
    m.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 2),
        content: Text('Bookmarked ${verseRef(surah, ayah)}'),
      ),
    );
  }
}

/// Asks for a note and bookmarks the verse with it (or updates the note).
Future<void> editVerseBookmarkNote(
  BuildContext context,
  int surah,
  int ayah,
) async {
  final store = ReadingProgressStore.instance;
  final note = await showDialog<String>(
    context: context,
    builder: (_) => _NoteDialog(
      title: verseRef(surah, ayah),
      initial: store.bookmarkOf(surah, ayah)?.note ?? '',
    ),
  );
  if (note == null) return;
  store.addBookmark(surah, ayah, note: note);
}

class _NoteDialog extends StatefulWidget {
  final String title, initial;
  const _NoteDialog({required this.title, required this.initial});

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  late final _ctl = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Bookmark ${widget.title}'),
      content: TextField(
        key: const Key('verse-note-field'),
        controller: _ctl,
        autofocus: true,
        maxLines: 3,
        minLines: 1,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Note (optional)'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('CANCEL'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _ctl.text),
          child: const Text('SAVE'),
        ),
      ],
    );
  }
}

String? _short(String? note) {
  if (note == null) return null;
  final one = note.replaceAll(RegExp(r'\s+'), ' ');
  return one.length <= 32 ? one : '${one.substring(0, 31)}…';
}

void openVerse(BuildContext context, int surah, int ayah) => Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => TranslationReaderScreen(surah: surah, ayah: ayah),
  ),
);

/// The Translation's verse bookmarks: tap to open, swipe to delete,
/// long-press for the note.
class VerseBookmarkList extends StatelessWidget {
  /// Inside another scrolling list (the progress screen).
  final bool embedded;
  const VerseBookmarkList({super.key, this.embedded = false});

  @override
  Widget build(BuildContext context) {
    final store = ReadingProgressStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final list = store.bookmarks;
        if (list.isEmpty) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.bookmark_border, size: 48, color: AppColors.primary),
                SizedBox(height: 8),
                Text(
                  'No verse bookmarks yet',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primaryDark,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Tap the bookmark icon on a verse in the Translation.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.primaryDark),
                ),
              ],
            ),
          );
        }
        final tiles = [
          for (final (i, b) in list.indexed)
            Dismissible(
              key: ValueKey('vb-${b.surah}:${b.ayah}'),
              direction: DismissDirection.endToStart,
              background: Container(
                color: Colors.red,
                alignment: Alignment.centerRight,
                padding: const EdgeInsets.only(right: 20),
                child: const Icon(Icons.delete, color: Colors.white),
              ),
              onDismissed: (_) {
                store.removeBookmark(b.surah, b.ayah);
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text('Deleted ${verseRef(b.surah, b.ayah)}'),
                      action: SnackBarAction(
                        label: 'UNDO',
                        onPressed: () => store.restoreBookmark(i, b),
                      ),
                    ),
                  );
              },
              child: Padding(
                padding: const EdgeInsets.only(bottom: 1),
                child: BlueTile(
                  title: verseRef(b.surah, b.ayah),
                  subtitle: _short(b.note) ?? 'Verse ${b.ayah}',
                  arabic: null,
                  trailing: IconButton(
                    tooltip: 'Edit note',
                    icon: const Icon(Icons.edit_note, color: Colors.white),
                    onPressed: () =>
                        editVerseBookmarkNote(context, b.surah, b.ayah),
                  ),
                  onTap: () => openVerse(context, b.surah, b.ayah),
                  onLongPress: () =>
                      editVerseBookmarkNote(context, b.surah, b.ayah),
                ),
              ),
            ),
        ];
        return ListView(
          shrinkWrap: embedded,
          physics: embedded ? const NeverScrollableScrollPhysics() : null,
          padding: EdgeInsets.zero,
          children: tiles,
        );
      },
    );
  }
}

/// The verse bookmarks on their own screen (from the Bookmarks screen).
class TranslationBookmarksScreen extends StatefulWidget {
  const TranslationBookmarksScreen({super.key});

  @override
  State<TranslationBookmarksScreen> createState() =>
      _TranslationBookmarksScreenState();
}

class _TranslationBookmarksScreenState
    extends State<TranslationBookmarksScreen> {
  @override
  void initState() {
    super.initState();
    ReadingProgressStore.instance.load();
  }

  @override
  Widget build(BuildContext context) {
    return const FramedScaffold(
      title: 'Translation bookmarks',
      child: VerseBookmarkList(),
    );
  }
}
