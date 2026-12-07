# Project summary: Kanzul Iman app

Read this first: it describes the whole project, so a new conversation does not
need to read the codebase. Open a file only when you need to change it.

## What it is

**Kanzul Iman** is a multi-purpose Islamic Android app built with Flutter
(Dart; the package name is `holy_quran`). The home screen is a dashboard of
modules:

| Module | Status | Code |
|---|---|---|
| Holy Quran: 13-line Indo-Pak Mushaf, page-curl turning, recitation | Done | `lib/reader/`, `lib/screens/` |
| Translation: Kanzul Iman (Imam Ahmad Raza Khan), English and Hindi, search, verse recitation | Done (English and Hindi) | `lib/features/translation/` |
| Namaz Tracker: log the five daily prayers, history, Qaza Umri calculator | Done | `lib/features/namaz/` |
| Prayer Times: offline times by city or GPS, any date, monthly timetable, azan alerts, Qibla, home widget, PDF | Done | `lib/features/prayer_times/` |
| Tasbeeh: counters with targets, Tasbeeh-e-Fatima sequence | Done | `lib/features/tasbeeh/` |
| Islamic Calendar: Hijri month grid, Islamic days and nights, upcoming events | Done | `lib/features/calendar/` |
| Ramadan: Sehri/Iftar countdown, fasting and Taraweeh tracker, dashboard card in Ramadan | Done | `lib/features/ramadan/` |
| Duas & Adhkar: morning/evening adhkar, after salah, daily life, Quranic duas, Durood | Done | `lib/features/duas/` |
| Reading progress: translation bookmarks, continue reading, daily goal, khatam tracker | Done | `lib/features/progress/` |

- **Repo:** https://github.com/Kanzul-Iman-App/Kanzul-Iman-app, branch `main`.
- **Local path:** `c:\Users\annus\OneDrive\Desktop\New folder\holy_quran`.
- **Latest APK:** `c:\Users\annus\OneDrive\Desktop\New folder\HolyQuran.apk`.

## Working rules (from the user)

- **Push after every feature:** commit and push to the repo above. Never
  force-push.
- **Translations:** use only Kanzul Iman by Imam Ahmad Raza Khan, in Hindi and
  English. No other translation or source is acceptable.
- **Keep out of git:** keystores, `android/key.properties` and
  `local.properties`. Do not ship the QuranWBW font.
- **Tests:** never skip, delete or modify an existing test; the user counts
  that as a failure. Add new tests freely. If an existing test breaks, fix the
  code. The plan for the current feature batch is in `ROADMAP.md`.
- **Copyright:** the translation texts are Dawat-e-Islami editions. The user
  should get Dawat-e-Islami's permission before publishing.

## Code map

- **App start, `lib/main.dart`:**
  - Starts loading data without awaiting it, then shows
    `SplashScreen(ready, next: DashboardScreen)`.
  - The splash (`lib/screens/splash_screen.dart`) is an animated logo. It moves
    on to the dashboard once both its animation and `ready` have finished.
- **Modules:**
  - `lib/features/app_feature.dart` defines `AppFeature` (id, title, subtitle,
    icon, `builder`, `init`).
  - `lib/features/registry.dart` holds the list `kFeatures`.
  - To add a module, put its screens in a new folder under `lib/features/` and
    add one entry to `kFeatures`.
  - A feature without a `builder` shows as "Coming soon".
  - `init` loads the module's saved state when the app starts.
- **Quran data:**
  - Data sources:
    - `assets/data/quran_indopak.json`: the Indo-Pak text.
    - `assets/data/pages.json`: the 846-page layout. Every juz is exactly 28
      pages.
  - Code:
    - `lib/data/quran_repo.dart` reads both files (`QuranRepo`, `MushafPageData`,
      `PageLine`).
    - `surah_meta.dart` and `juz_meta.dart` hold the surah and juz names and
      verse counts.
- **Reader:**
  - `reader_screen.dart`: the screen and its toolbar.
  - `mushaf_page.dart` and `ornaments.dart`: page drawing.
  - `page_curl.dart`: the page-curl animation.
  - `layout.dart`: page layout.
  - `recitation.dart`: ayah-by-ayah audio streaming with `just_audio`.
  - Font: `DigitalKhattIndoPak.otf` (OFL licence).
- **Other screens** in `lib/screens/`: dashboard, Quran home menu, surah index,
  juz index, bookmarks, settings, about, splash.
- **Shared UI:** `lib/ui/` (`theme.dart`, `widgets.dart`, `ornate_frame.dart`).
- **Saved state** (`shared_preferences`):
  - `AppState` (`lib/data/app_state.dart`) keeps bookmarks, the reciter, the
    page animation (curl or slide) and other settings.
  - `NamazStore` saves under the key `namaz.days`.
  - `TranslationStore` handles the translation module's state.

## Translations

- **File format:** each translation is
  `assets/translations/kanzul_iman_<lang>.json`, containing
  `{id, language, title, translator, source, verses: {"s:a": text}}`.
- **Registering:** list each translation in `kTranslations` in
  `lib/features/translation/translation_data.dart`.
- **Importing:** run
  `dart run tool/import_translation.dart --lang en|hi --in file.txt --translator ... --source ...`.
  The input file has one verse per line, as `surah|ayah|text`.
- **Verse numbering:** the app numbers Al-Fatihah the Hafs way: 1:1 is the
  Bismillah. Indo-Pak editions number it 1–7 without the Bismillah, so their
  verses 6 and 7 together make the app's 1:7.
- **English:**
  - Contents: all 6,236 verses, from dawateislami.net.
  - Script: `tool/fetch_kanzul_iman_en.py`.
  - The site's translation type 3 is the English Kanz ul Iman. The site's
    labels are mixed up; type 8 is Kanz ul Irfan.
- **Hindi:**
  - Contents: 6,217 verses. The 19 muqatta'at-only verses, such as 2:1, have no
    translation, as in the printed edition.
  - Source: Dawat-e-Islami's Hindi Kanz ul Iman PDF. The site's Hindi (type 6)
    is Kanz ul Irfan and is not used.
  - Pipeline: `tool/hindi_kanzul_iman/` (see its README). It decodes the legacy
    B-Bharati font, finds verse circles in the Arabic picture, and aligns the
    text against the Urdu Kanz ul Iman, which is a reference only and not
    shipped. The text was made by machine and should be proofread.

- **Search:**
  - Code: `translation_search.dart` (pure Dart, with the index built in an
    isolate through `compute`) and `translation_search_screen.dart`.
  - It searches English, Hindi and the Arabic text, with all words required.
    It also takes "phrases", references such as `2:255` and surah names.
  - Recent searches are saved under `translation.recent_searches`.
  - Tapping a result opens `TranslationReaderScreen(surah:, ayah:)`, which
    scrolls to that verse and highlights it.
- **Recitation in the reader:**
  - `translation_audio.dart` holds `TranslationAudioController` and the
    `VersePlayer` interface. Tests swap in a fake through `createVersePlayer`.
  - The audio comes from everyayah, through `Recitation.verseUrl`.
  - The reader has a play button on each verse and a mini player with repeat
    (×1/3/5/∞), speed and follow settings.

## Prayer Times

- **Calculation:** on the device with the `adhan` package. No internet is needed.
  - Defaults: Karachi method (Fajr and Isha at 18°), Hanafi Asr.
  - Settings: method, Asr school, high-latitude rule, per-prayer minute
    offsets, Hijri ±days.
- **Code** (`lib/features/prayer_times/`):
  - `prayer_calc.dart` (pure Dart):
    - `PrayerSlot` (fajr, sunrise, dhuhr, asr, maghrib, isha) and
      `PrayerSettings`.
    - `DayTimes`: TZ times plus the extras (Sehri, Iftar, Ishraq, Chasht,
      Zawal, makruh windows), with `current` and `next`.
    - `PrayerCalc.forDay` and `forMonth`, and the Hijri helpers.
  - `prayer_store.dart`: `PrayerStore`, saved under the keys `prayer.city` and
    `prayer.settings`.
  - `city_db.dart`: `CityDb` reads `assets/data/cities.json.gz`. This is
    GeoNames cities15000 (CC-BY 4.0, credit needed): 31,811 cities with their
    IANA time zones. Build it with `tool/cities/build_cities.py`.
  - Screens: `prayer_times_screen.dart` (today or any date, countdown),
    `city_picker_screen.dart` (GPS or country → state → city, plus search),
    `monthly_timetable_screen.dart` and `prayer_settings_screen.dart`.
- **Time zone:** times are shown in the selected city's zone (`timezone`
  package), not the phone's.
- **Start-up:** `prayer_module.dart` `initPrayerModule` (the registry `init`)
  awaits the store, then starts `AzanService` and `PrayerWidgetService`
  without waiting for them.
- **Azan notifications** (`azan_settings.dart`, `azan_service.dart`,
  `azan_settings_section.dart`):
  - Uses `flutter_local_notifications`, with settings saved under
    `prayer.azan`.
  - The pure planner `planAzanNotifications` schedules 30 days ahead, in UTC.
    Ids are `day*20 + slot`.
  - The window is refilled on every app start and on every change.
  - Notifications use the default sound; no azan recording is bundled.
  - The build turns on core library desugaring, with compileSdk ≥ 37.
- **Qibla** (`qibla_screen.dart`):
  - The bearing comes from adhan's `Qibla`, the heading from `flutter_compass`.
  - On Android the heading is corrected by the magnetic declination, from the
    `kanzul_iman/geomag` channel in `MainActivity.kt`.
- **Home-screen widget:**
  - Dart side: `prayer_widget_service.dart` uses `home_widget` to save
    `pw_city`, `pw_hijri` and `pw_data`.
  - `pw_data` is JSON holding the upcoming times.
  - Android side: `PrayerWidgetProvider.kt`, with the files
    `res/layout/prayer_widget.xml` and `res/xml/prayer_widget_info.xml`.
  - It picks the next prayer itself, and refreshes through an RTC alarm and
    every 30 minutes.
- **PDF:** `timetable_pdf.dart` builds the monthly table with the `pdf`
  package. It is Latin text only, because of the built-in fonts, and is shared
  with `printing`.

## Tasbeeh and Islamic Calendar

- **Tasbeeh:**
  - `TasbeehStore` saves under keys starting with `tasbeeh.`.
  - It has six built-in counters (they can't be edited) and custom ones.
  - When a round reaches its target, the count resets and the round count goes
    up by one.
  - Tasbeeh-e-Fatima mode counts 33/33/34 across the first three built-in
    counters.
  - The vibration uses `HapticFeedback`.
- **Calendar:**
  - `islamic_events.dart` holds the event list.
  - `hijri_month.dart` has the Hijri↔Gregorian helpers: Umm al-Qura through the
    `hijri` package, for 1356–1500 AH.
  - It applies `PrayerStore.settings.hijriAdjust`.
  - Weeks start on Monday.

## Ramadan and Qaza Umri

- **Ramadan:**
  - `RamadanStore` saves under the key `ramadan.years`, with one record per
    Hijri year: a fast status and a Taraweeh count (0, 8, 12 or 20 rakats) per
    day.
  - `ramadan_calc.dart` holds `RamadanInfo` and `FastTimes`. `RamadanClock.now`
    can be replaced in tests.
  - `RamadanDashboardCard` appears above the dashboard grid only in Ramadan or
    the last 3 days of Sha'ban, and only when a city is set.
  - The dashboard shows up to 4 rows of tiles.
- **Qaza Umri** (in `lib/features/namaz/`):
  - `qaza_calculator.dart` (pure Dart) counts 6 per day: 5 fard plus Witr. It
    starts from the age of bulugh, and takes out haiz and nifas for women.
  - `QazaStore` saves under the key `namaz.qaza_plan`, separate from
    `namaz.days`, and loads the first time its screen opens.
  - It opens from the Namaz Tracker's app bar, through the restore icon.

## Duas and reading progress

- **Duas:**
  - `duas_data.dart` holds 66 entries in 7 categories.
  - A Quranic dua stores only its verse reference. It is shown with the
    Arabic from `QuranRepo` and the bundled Kanzul Iman translation. Never
    write another translation for one.
  - A hadith dua stores its Arabic, transliteration, meaning and source.
    These should be checked by a scholar.
  - `DuasStore` saves under `duas.favourites`, `duas.counts` (daily) and
    `duas.translit`.
- **Progress:**
  - `ReadingProgressStore` saves under keys starting with `progress.`, and
    loads through the Quran feature's `init`. It holds the last-read verse,
    verse bookmarks, the Mushaf page log, the goal and streak, and the khatam
    (846 pages).
  - `page_read_tracker.dart`: a page counts as read after 3 s, or when the user
    turns past it after 1 s.
  - `ResumeBanner` in `lib/ui/widgets.dart` offers "Continue Translation" when
    the Translation was used last.
  - Entry points: the "Reading progress" item in the Quran home menu, and the
    "Translation bookmarks" button on the Bookmarks screen.
  - `AppState`'s `lastPage` and `bookmarks` are unchanged.

## Branding

- `tool/make_icons.py tool/branding/logo_source.jpg` regenerates everything
  from the logo:
  - `assets/images/logo.png`;
  - the Android launcher and adaptive icons;
  - `splash_logo` for the native splash;
  - the web favicon and icons.
- The native splash background is black.

## Commands (Windows, Git Bash)

- **Flutter:** `/c/src/flutter/bin/flutter` (dart is
  `/c/src/flutter/bin/dart`).
- **Tests:** `flutter test`.
  - `test/tools/` contains render tests that write preview PNGs of pages and
    screens.
- **Release APK:**
  - Build with `JAVA_HOME="/c/Program Files/Android/Android Studio/jbr" flutter build apk --release`.
  - Copy `build/app/outputs/flutter-apk/app-release.apk` to
    `..\HolyQuran.apk`.
- **Python:** run repo scripts with `python -P`.
- **Commits:** end each commit message with
  `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.

Keep this file up to date when you add a feature.
