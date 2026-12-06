import 'package:flutter/material.dart';

import '../screens/quran_home_screen.dart';
import 'app_feature.dart';
import 'namaz/namaz_store.dart';
import 'namaz/namaz_tracker_screen.dart';
import 'prayer_times/prayer_store.dart';
import 'prayer_times/prayer_times_screen.dart';
import 'translation/translation_data.dart';
import 'translation/translation_home_screen.dart';

/// The modules on the dashboard, in display order.
final List<AppFeature> kFeatures = [
  AppFeature(
    id: 'quran',
    title: 'Holy Quran',
    subtitle: '13-line Indo-Pak Mushaf',
    icon: Icons.menu_book,
    builder: (_) => const QuranHomeScreen(),
  ),
  AppFeature(
    id: 'translation',
    title: 'Translation',
    subtitle: 'Kanzul Iman · English, हिन्दी',
    icon: Icons.translate,
    builder: (_) => const TranslationHomeScreen(),
    init: TranslationStore.instance.load,
  ),
  AppFeature(
    id: 'namaz',
    title: 'Namaz Tracker',
    subtitle: 'Log your five daily prayers',
    icon: Icons.task_alt,
    builder: (_) => const NamazTrackerScreen(),
    init: NamazStore.instance.load,
  ),
  AppFeature(
    id: 'prayer_times',
    title: 'Prayer Times',
    subtitle: 'Daily times, monthly timetable',
    icon: Icons.access_time,
    builder: (_) => const PrayerTimesScreen(),
    init: PrayerStore.instance.load,
  ),
];
