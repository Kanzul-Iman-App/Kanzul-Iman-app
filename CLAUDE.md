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
| Translation: Kanzul Iman (Imam Ahmad Raza Khan), English and Hindi | Done (English and Hindi) | `lib/features/translation/` |
| Namaz Tracker: log the five daily prayers, history | Done | `lib/features/namaz/` |
| Prayer Times: offline times by city or GPS, any date, monthly timetable | Done (Phase 1) | `lib/features/prayer_times/` |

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
