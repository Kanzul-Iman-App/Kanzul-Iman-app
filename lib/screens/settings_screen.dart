import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'about.dart';

String animationLabel(PageAnimation a) => switch (a) {
      PageAnimation.curl => 'Page curl (like a real book)',
      PageAnimation.slide => 'Slide',
    };

/// Settings in the app's blue-tile style.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    return FramedScaffold(
      title: 'Settings',
      child: ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          final tiles = <Widget>[
            BlueTile(
              title: 'Page turn animation',
              subtitle: animationLabel(s.animation),
              trailing: const Icon(Icons.chevron_right, color: Colors.white70),
              onTap: () => pickAnimation(context),
            ),
            BlueTile(
              title: 'Night reading mode',
              subtitle: 'Light text on a dark page',
              trailing: Switch(value: s.nightMode, onChanged: s.setNightMode),
              onTap: () => s.setNightMode(!s.nightMode),
            ),
            BlueTile(
              title: 'Keep screen on',
              subtitle: 'While the Quran is open',
              trailing: Switch(value: s.keepScreenOn, onChanged: s.setKeepScreenOn),
              onTap: () => s.setKeepScreenOn(!s.keepScreenOn),
            ),
            BlueTile(
              title: 'Reciter',
              subtitle: s.reciter.name,
              trailing: const Icon(Icons.chevron_right, color: Colors.white70),
              onTap: () => pickReciter(context),
            ),
            BlueTile(
              title: 'Continuous recitation',
              subtitle: 'Turn the page and keep reciting',
              trailing: Switch(
                  value: s.autoContinueAudio, onChanged: s.setAutoContinueAudio),
              onTap: () => s.setAutoContinueAudio(!s.autoContinueAudio),
            ),
            BlueTile(
              title: 'Clear all bookmarks',
              subtitle: switch (s.bookmarks.length) {
                0 => 'No bookmarks',
                1 => '1 bookmark',
                final n => '$n bookmarks',
              },
              onTap: s.bookmarks.isEmpty ? null : () => _confirmClear(context),
            ),
            BlueTile(
              title: 'About',
              subtitle: 'Holy Quran $kAppVersion',
              onTap: () => showAbout(context),
            ),
          ];
          return BlueList(
            shrinkWrap: true,
            itemCount: tiles.length,
            itemBuilder: (_, i) => tiles[i],
          );
        },
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear all bookmarks?'),
        content: const Text('This deletes every saved bookmark.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false), child: const Text('CANCEL')),
          TextButton(
              onPressed: () => Navigator.pop(c, true), child: const Text('CLEAR')),
        ],
      ),
    );
    if (ok == true) AppState.instance.clearBookmarks();
  }
}

/// Single-choice dialog; returns the chosen value or null.
Future<T?> _choose<T>(BuildContext context, String title, T current,
    List<(T, String)> options) {
  return showDialog<T>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(title),
      children: [
        for (final (value, label) in options)
          ListTile(
            leading: Icon(
              value == current
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              color: AppColors.primary,
            ),
            title: Text(label),
            onTap: () => Navigator.pop(c, value),
          ),
      ],
    ),
  );
}

Future<void> pickAnimation(BuildContext context) async {
  final s = AppState.instance;
  final v = await _choose(context, 'Page turn animation', s.animation, [
    for (final a in PageAnimation.values) (a, animationLabel(a)),
  ]);
  if (v != null) s.setAnimation(v);
}

Future<void> pickReciter(BuildContext context) async {
  final s = AppState.instance;
  final v = await _choose(context, 'Reciter', s.reciterId, [
    for (final r in kReciters) (r.id, r.name),
  ]);
  if (v != null) s.setReciter(v);
}

/// Quick settings shown from the reader's toolbar.
class ReaderSettingsSheet extends StatelessWidget {
  const ReaderSettingsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppState.instance;
    final theme = Theme.of(context);
    return Theme(
      // The app-wide switch colours are made for the blue tiles; use colours
      // that show on a white sheet.
      data: theme.copyWith(
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStateProperty.resolveWith((st) =>
              st.contains(WidgetState.selected)
                  ? AppColors.primary
                  : Colors.grey.shade50),
          trackColor: WidgetStateProperty.resolveWith((st) =>
              st.contains(WidgetState.selected)
                  ? AppColors.primary.withValues(alpha: 0.45)
                  : Colors.black26),
        ),
      ),
      child: ListenableBuilder(
        listenable: s,
        builder: (context, _) => SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const ListTile(
              title: Text('Settings',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Row(children: [
                const Expanded(child: Text('Page turn', style: TextStyle(fontSize: 16))),
                for (final a in PageAnimation.values)
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(a == PageAnimation.curl ? 'Page curl' : 'Slide'),
                      selected: s.animation == a,
                      selectedColor: AppColors.light,
                      onSelected: (_) => s.setAnimation(a),
                    ),
                  ),
              ]),
            ),
            SwitchListTile(
              title: const Text('Night reading mode'),
              value: s.nightMode,
              onChanged: s.setNightMode,
            ),
            SwitchListTile(
              title: const Text('Keep screen on'),
              value: s.keepScreenOn,
              onChanged: s.setKeepScreenOn,
            ),
            ListTile(
              title: const Text('Reciter'),
              subtitle: Text(s.reciter.name),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => pickReciter(context),
            ),
            SwitchListTile(
              title: const Text('Continuous recitation'),
              subtitle: const Text('Turn the page and keep reciting'),
              value: s.autoContinueAudio,
              onChanged: s.setAutoContinueAudio,
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
  }
}
