import 'package:flutter/material.dart';

import '../screens/quran_home_screen.dart';
import 'app_feature.dart';
import 'calendar/calendar_screen.dart';
import 'duas/duas_home_screen.dart';
import 'namaz/namaz_store.dart';
import 'namaz/namaz_tracker_screen.dart';
import 'prayer_times/prayer_module.dart';
import 'progress/progress_store.dart';
import 'prayer_times/prayer_times_screen.dart';
import 'ramadan/ramadan_screen.dart';
import 'ramadan/ramadan_store.dart';
import 'tasbeeh/tasbeeh_screen.dart';
import 'tasbeeh/tasbeeh_store.dart';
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
    init: ReadingProgressStore.instance.load,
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
    init: initPrayerModule,
  ),
  AppFeature(
    id: 'tasbeeh',
    title: 'Tasbeeh',
    subtitle: 'Digital counter',
    icon: Icons.touch_app,
    builder: (_) => const TasbeehScreen(),
    init: TasbeehStore.instance.load,
  ),
  AppFeature(
    id: 'calendar',
    title: 'Islamic Calendar',
    subtitle: 'Hijri dates, Islamic days',
    icon: Icons.calendar_month,
    builder: (_) => const IslamicCalendarScreen(),
  ),
  AppFeature(
    id: 'ramadan',
    title: 'Ramadan',
    subtitle: 'Sehri, Iftar, fasts, Taraweeh',
    icon: Icons.nightlight_round,
    builder: (_) => const RamadanScreen(),
    init: RamadanStore.instance.load,
  ),
  AppFeature(
    id: 'duas',
    title: 'Duas & Adhkar',
    subtitle: 'Morning, evening, daily duas',
    icon: Icons.volunteer_activism,
    builder: (_) => const DuasHomeScreen(),
    init: initDuasModule,
  ),
];
