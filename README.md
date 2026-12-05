# Kanzul-Iman-app

**Holy Quran** is an Android app, built with Flutter, for reading the Quran in the printed 13-line Indo-Pak Mushaf style. Pages turn with a realistic page-curl animation.

## Features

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

## Build

```sh
flutter pub get
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk`. It is signed with the debug key, so before publishing on Google Play, set up a release keystore in `android/app/build.gradle.kts`.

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
