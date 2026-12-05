# Translations

The app offers only **Kanzul Iman**, the Quran translation of Imam Ahmad Raza Khan, in English and Hindi. Each language is one JSON file in this folder:

| Language | File |
|---|---|
| English | `kanzul_iman_en.json` |
| Hindi | `kanzul_iman_hi.json` |

Until a file is added, the app shows the Arabic text with a "not added yet" note.

## Adding the text

Write the translation as a UTF-8 text file with one verse per line, `surah|ayah|text`:

```
1|1|...
1|2|...
```

A tab can be used instead of `|`. Lines that start with `#` are ignored. Then convert it:

```sh
dart run tool/import_translation.dart --lang en --in kanzul_iman_en.txt --translator "..." --source "..."
```

The tool checks every surah and ayah number, reports any missing verses, and writes the JSON file here.

## JSON format

```json
{
  "id": "kanzul_iman_en",
  "language": "en",
  "title": "Kanzul Iman",
  "translator": "Imam Ahmad Raza Khan",
  "source": "Publisher and edition the text was taken from",
  "verses": { "1:1": "...", "1:2": "..." }
}
```

Use only text you have permission to publish, and have it proofread against the printed edition.
