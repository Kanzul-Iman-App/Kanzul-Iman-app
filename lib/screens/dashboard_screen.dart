import 'package:flutter/material.dart';

import '../data/app_state.dart';
import '../features/app_feature.dart';
import '../features/ramadan/ramadan_card.dart';
import '../features/registry.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';
import 'about.dart';
import 'settings_screen.dart';

/// The app's home: one tile per module, inside the ornate frame.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  void _open(BuildContext context, AppFeature f) {
    final builder = f.builder;
    if (builder == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 2),
            content: Text('${f.title} is coming soon, in sha Allah.'),
          ),
        );
      return;
    }
    Navigator.push(context, MaterialPageRoute(builder: builder));
  }

  @override
  Widget build(BuildContext context) {
    return FramedScaffold(
      title: 'Kanzul Iman',
      showBack: false,
      actions: [
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert),
          tooltip: 'More options',
          onSelected: (v) {
            switch (v) {
              case 'night':
                AppState.instance.setNightMode(!AppState.instance.nightMode);
              case 'settings':
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const SettingsScreen()),
                );
              case 'about':
                showAbout(context);
            }
          },
          itemBuilder: (_) => [
            CheckedPopupMenuItem(
              value: 'night',
              checked: AppState.instance.nightMode,
              child: const Text('Night reading mode'),
            ),
            const PopupMenuItem(value: 'settings', child: Text('Settings')),
            const PopupMenuItem(value: 'about', child: Text('About')),
          ],
        ),
      ],
      // The Ramadan card takes no space outside Ramadan, so the grid then
      // fills the frame exactly as before.
      child: Column(
        children: [
          const RamadanDashboardCard(),
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) {
                const gap = 12.0;
                const columns = 2;
                final rows = (kFeatures.length / columns).ceil().clamp(1, 4);
                final tileW = (c.maxWidth - gap * (columns - 1)) / columns;
                final tileH = ((c.maxHeight - gap * (rows - 1)) / rows).clamp(
                  120.0,
                  260.0,
                );
                return GridView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: kFeatures.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: gap,
                    crossAxisSpacing: gap,
                    childAspectRatio: tileW / tileH,
                  ),
                  itemBuilder: (context, i) => FeatureTile(
                    feature: kFeatures[i],
                    onTap: () => _open(context, kFeatures[i]),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Blue dashboard tile in the style of the menu buttons.
class FeatureTile extends StatelessWidget {
  final AppFeature feature;
  final VoidCallback onTap;
  const FeatureTile({super.key, required this.feature, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final dim = !feature.available;
    return Material(
      color: AppColors.primary,
      elevation: 2,
      shadowColor: Colors.black54,
      borderRadius: BorderRadius.circular(3),
      child: InkWell(
        borderRadius: BorderRadius.circular(3),
        splashColor: Colors.white24,
        onTap: onTap,
        child: Opacity(
          opacity: dim ? 0.6 : 1,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(feature.icon, color: Colors.white, size: 44),
                const SizedBox(height: 10),
                Text(
                  feature.title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    shadows: [
                      Shadow(
                        color: Colors.black26,
                        blurRadius: 2,
                        offset: Offset(0, 1),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  feature.subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.subtitle,
                    fontSize: 13,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
