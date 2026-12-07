import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../features/progress/progress_screen.dart';
import '../ui/widgets.dart';
import 'about.dart';
import 'bookmarks_screen.dart';
import 'juz_index_screen.dart';
import 'settings_screen.dart';
import 'surah_index_screen.dart';

/// Home of the Quran module: the menu of the original Holy Quran app.
class QuranHomeScreen extends StatelessWidget {
  const QuranHomeScreen({super.key});

  void _push(BuildContext context, Widget screen) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => screen));

  @override
  Widget build(BuildContext context) {
    final items = <(String, VoidCallback)>[
      ('Resume', () => openReader(context, AppState.instance.lastPage)),
      ('Juz Index', () => _push(context, const JuzIndexScreen())),
      ('Surah Index', () => _push(context, const SurahIndexScreen())),
      (
        'Go to page #',
        () async {
          final p = await askPageNumber(context);
          if (p != null && context.mounted) openReader(context, p);
        }
      ),
      ('Bookmarks', () => _push(context, const BookmarksScreen())),
      ('Settings', () => _push(context, const SettingsScreen())),
    ];

    return FramedScaffold(
      title: 'Holy Quran',
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert),
          tooltip: 'More options',
          onSelected: (v) {
            switch (v) {
              case 'night':
                AppState.instance.setNightMode(!AppState.instance.nightMode);
              case 'progress':
                _push(context, const ProgressScreen());
              case 'settings':
                _push(context, const SettingsScreen());
              case 'about':
                showAbout(context);
            }
          },
          itemBuilder: (_) => [
            CheckedPopupMenuItem(
                value: 'night',
                checked: AppState.instance.nightMode,
                child: const Text('Night reading mode')),
            const PopupMenuItem(
                value: 'progress', child: Text('Reading progress')),
            const PopupMenuItem(value: 'settings', child: Text('Settings')),
            const PopupMenuItem(value: 'about', child: Text('About')),
          ],
        ),
      ],
      child: Column(children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: 12),
          Expanded(child: MenuButton(label: items[i].$1, onTap: items[i].$2)),
        ],
      ]),
    );
  }
}
