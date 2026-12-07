# Roadmap: 8 new features

**Status: complete (December 2026).**

- Phase commits: aa83d14, 3485673, 6a61a86, dbd1fe4.
- Review fixes: e52c4b2.
- Tests: 292, all passing. No existing test was modified, skipped or deleted.

This roadmap covers 8 features in four phases. Each phase builds two features that don't touch the same files, so two agents build them in parallel.

## Gate after every phase

A phase passes only if all of these hold:

1. **Analysis:** `flutter analyze` reports no issues.
2. **Tests:** the full `flutter test` suite passes.
3. **Existing tests untouched:** no existing test is skipped, deleted or modified. `git diff --name-status <phase start> -- test/` must list only added files, and no new `skip:` may appear.
4. **Committed:** the phase is committed and pushed, and CLAUDE.md is updated.

## Phases

| Phase | Features | Where |
|---|---|---|
| 1 | **Tasbeeh counter**: counts, targets (33/33/34, 100, custom), vibration, saved counters | new module `lib/features/tasbeeh/` |
| 1 | **Islamic calendar**: Hijri month view with Islamic dates (Ramadan, Eids, Ashura, Milad-un-Nabi ﷺ, Shab-e-Meraj, Shab-e-Barat, Gyarhwin Sharif, Urs-e-Ala Hazrat) | new module `lib/features/calendar/` |
| 2 | **Ramadan mode**: Sehri and Iftar countdown, fasting tracker, Taraweeh tracker, dashboard card | new module `lib/features/ramadan/`, plus the dashboard |
| 2 | **Qaza calculator**: estimate qaza from the age of bulugh, then log each one as it's made up | `lib/features/namaz/` (new files) |
| 3 | **Translation search**: search the English and Hindi Kanzul Iman, then jump to the verse | `lib/features/translation/` (search screen, home entry) |
| 3 | **Translation with recitation**: verse-by-verse audio in the translation reader, highlighting the verse being recited | `lib/features/translation/translation_reader_screen.dart` |
| 4 | **Bookmarks and progress**: continue reading for the Mushaf and Translation, daily reading goal, khatam tracker, dashboard card | new `lib/features/progress/`, plus the readers and dashboard |
| 4 | **Duas and adhkar**: morning and evening adhkar, duas after salah, duas for daily life, with hadith references | new module `lib/features/duas/` |

## Final step

1. A reviewer agent checks all 8 features, and its findings are fixed.
2. The phase gate is run again.
3. The release APK is built and copied to `..\HolyQuran.apk`.
