import 'package:flutter/material.dart';

import '../screens/quran_home_screen.dart';
import 'app_feature.dart';

/// The modules on the dashboard, in display order.
final List<AppFeature> kFeatures = [
  AppFeature(
    id: 'quran',
    title: 'Holy Quran',
    subtitle: '13-line Indo-Pak Mushaf',
    icon: Icons.menu_book,
    builder: (_) => const QuranHomeScreen(),
  ),
  const AppFeature(
    id: 'prayer_times',
    title: 'Prayer Times',
    subtitle: 'Coming soon',
    icon: Icons.access_time,
  ),
];
