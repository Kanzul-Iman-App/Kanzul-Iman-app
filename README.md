# Kanzul-Iman-app

**Kanzul Iman** is a multi-purpose Islamic app for Android, built with Flutter. Each part of the app is a module on the home dashboard.

| Module | Status |
|---|---|
| Holy Quran: 13-line Indo-Pak Mushaf with page-curl turning | Done |
| Translation: Kanzul Iman by Imam Ahmad Raza Khan, English and Hindi | Done (English and Hindi) |
| Namaz Tracker | Done |
| Prayer Times | Done |

## Adding a module

1. Put the module's screens in their own folder under `lib/features/`, for example `lib/features/prayer_times/`.
2. Add an `AppFeature` to `kFeatures` in `lib/features/registry.dart`, with a title, subtitle, icon and `builder`.
3. If the module saves settings, give the feature an `init` function. It runs once when the app starts.

A feature without a `builder` appears on the dashboard as "Coming soon".

## Holy Quran module

- **Mushaf reader:** 846 pages in the 13-line Indo-Pak layout.
  - A title page comes first, then Al-Fatihah on page 2 and Al-Baqarah on page 3.
  - Every juz starts at the top of a page and fills exactly 28 pages.
- **Page turning:**
  - Page curl: drag a page edge or corner, or tap the left or right side of the page.
  - Slide animation as an alternative.
- **Reader toolbar:**
  - settings;
  - go to a surah, juz, page or bookmark;
  - recitation;
  - night mode;
  - bookmark the current page.
- **Recitation:** streamed from everyayah.com, with 7 reciters and optional continuous play. Needs an internet connection.
- **Home menu:** Resume, Juz Index, Surah Index, Go to page #, Bookmarks and Settings, inside the ornate blue frame.
- **Bookmarks:**
  - add bookmarks with the + button;
  - open, rename or delete a bookmark by long-pressing it, with undo after a delete.
- **Settings:** page-turn animation, night reading mode, keep screen on, reciter, continuous recitation, clear bookmarks.
- **Continue reading:** a banner at the bottom of every screen.

## Translation module

The module offers only **Kanzul Iman**, the translation of Imam Ahmad Raza Khan, in English and Hindi.
- **Screens:** a surah list with an English / Hindi switch, and an ayah-by-ayah reader. The reader shows the Arabic and the translation, and can copy an ayah or open it in the Mushaf. Text size and showing the Arabic are adjustable.
- **English:** included, all 6236 verses. The text is Dawat-e-Islami's "An English Translation of Kanz ul Iman: The Treasure of Faith" (Maktaba-tul-Madina), taken from their online Quran with `tool/fetch_kanzul_iman_en.py`.
- **Hindi:** included, 6217 verses (the 19 verses of muqatta'at letters only, such as 2:1, have no translation, as in the printed edition). The text is from Dawat-e-Islami's Hindi edition "कन्ज़ुल ईमान मअ़ ख़ज़ाइनुल इ़रफ़ान" (Maktaba-tul-Madina). It was decoded from the PDF and split into verses by machine, so it should be proofread against the printed edition; [tool/hindi_kanzul_iman/README.md](tool/hindi_kanzul_iman/README.md) explains how.
- Each language is one file in `assets/translations/`, made with `tool/import_translation.dart` from a plain text file with one verse per line. [assets/translations/README.md](assets/translations/README.md) describes the format.

## Namaz Tracker module

- Mark each of the five daily prayers, for any day, as prayed on time, prayed as qaza, or missed.
- See daily progress, the day streak, the month's on-time rate and the number of qaza prayers left to make up.
- Browse past days in a week strip and a month calendar.

Everything is stored on the device.

## Prayer Times module

- **Location:** choose a city (country → state → city, or search), or use the phone's GPS. The times are shown in that city's time zone.
- **Calculation:** done on the device, with no internet needed. The default is the Karachi method with Hanafi Asr. Settings let you change the method, the Asr school, the high-latitude rule, minute offsets for each prayer, and the Hijri date.
- **Day view:** today or any date, with a countdown to the next prayer. It also shows Sehri, Iftar, Ishraq, Chasht, Zawal and the makruh times.
- **Monthly timetable:** for any month and year, and can be shared as a PDF.
- **Azan notifications:** can be turned on or off for each prayer. Optional reminders before each prayer, and Sehri and Iftar alerts.
- **Qibla compass and home-screen widget:** the widget shows the next prayer.

## Build

```sh
flutter pub get
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. It is signed with the debug key, so before publishing on Google Play, set up a release keystore in `android/app/build.gradle.kts`.

### App icon and splash screen

The launcher icons, the launch-screen logo, the web icons and `assets/images/logo.png` are all made from `tool/branding/logo_source.jpg`:

```sh
python tool/make_icons.py tool/branding/logo_source.jpg
```

When the app opens, the logo grows from the system launch screen with a golden glow, a light sweeps across it and the app name fades in (`lib/screens/splash_screen.dart`). The app loads its data while this plays.

### Regenerating the pagination

`assets/data/pages.json` is generated from the Quran text using the bundled font:

```sh
flutter test test/tools/paginate_test.dart
```

The tools in `test/tools/` also render preview images of the screens to `build/preview/`.

## Credits

- **Font:** DigitalKhatt IndoPak, © 2024 Amine Anane and © 2024 Tarteel Inc., under the SIL Open Font License 1.1 (see [assets/fonts/OFL.txt](assets/fonts/OFL.txt)).
- **Quran text (Indo-Pak script):** `db_font2.json` from [quran8vs/IndoPak](https://github.com/quran8vs/IndoPak).
- **Recitation audio:** [everyayah.com](https://everyayah.com).
- **Prayer times:** [Adhan](https://github.com/batoulapps/adhan-dart) (MIT). City list from [GeoNames](https://www.geonames.org) (CC BY 4.0).
- **English and Hindi Kanzul Iman:** Dawat-e-Islami, Maktaba-tul-Madina ([dawateislami.net](https://www.dawateislami.net/quran)).
