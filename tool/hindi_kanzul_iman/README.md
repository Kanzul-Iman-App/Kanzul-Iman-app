# Hindi Kanz ul Iman: how `kanzul_iman_hi.json` was made

**Source.** The text comes from Dawat-e-Islami's Hindi edition, *कन्ज़ुल ईमान मअ़
ख़ज़ाइनुल इ़रफ़ान* (Maktaba-tul-Madina). That PDF has 1,225 pages and is the only
Hindi Kanz ul Iman available. The Hindi on dawateislami.net is Kanz ul Irfan, a
different translation, so it is not used.

**The PDF is hard to read by machine:**

- The Hindi is stored in an old, non-Unicode font encoding (B-Bharati).
- Verse numbers appear only as circles inside a picture of the Arabic text.

The scripts below rebuild the verse-by-verse text in five steps:

| Step | Script | What it does |
|---|---|---|
| 1 | `hi_extract.py hi.pdf counts.json out` | Converts the B-Bharati glyphs to Unicode (`hidec.py`). It keeps the translation lines and drops the commentary. It finds surah starts from their intro lines, and verse ends from the circles in the Arabic picture. |
| 2 | `fetch_urdu_reference.py web/ urdu.txt 1` | Downloads the Urdu Kanz ul Iman from dawateislami.net. This is used only as a reference and is not shipped. The Hindi edition is the same translation written in Devanagari. |
| 3 | `hi_align.py out.json urdu.txt counts.json aligned` | Matches the Hindi word by word against the Urdu, by sound, and places every verse boundary. Where the match is exact it beats the circle position; otherwise the boundary snaps to the nearest circle. |
| 4 | `hi_fix.py aligned.json urdu.txt fixed.json` | Removes four places where commentary leaked into the text (11:58, 53:13, 66:3, 114:6). It inserts three Arabic phrases that the PDF prints as pictures (28:27, 55:4, 68:18), and keeps bracketed explanations inside one verse. Each boundary is moved by up to 3 words if that fits the Urdu clearly better. |
| 5 | `hi_build.py fixed.json out.json kanzul_iman_hi.txt` | Writes `surah\|ayah\|text` lines in the app's numbering, then `tool/import_translation.dart --lang hi` turns them into the JSON. |

`hi_check.py fixed.json urdu.txt` lists verses whose first or last words don't
match the Urdu.

- **Last run:** 51 of 6,236 verses were flagged. Those checked by hand differ only
  in wording at the verse ending, for example a bracketed explanation the Urdu
  doesn't have.
- **Verses left empty:** 19 verses have no translation, because they contain only
  the muqatta'at letters (2:1 الم, 42:1–2 حم / عسق, ...). They are empty in the
  Urdu as well.

**Al-Fatihah numbering.** The app counts the Bismillah as 1:1, while the Hindi
edition numbers 1:1–1:7 without it. `hi_build.py` maps between the two: Hindi 1:6
and 1:7 together become the app's 1:7.

**Requirements:** Python 3 with PyMuPDF, OpenCV (`opencv-python-headless`) and
NumPy.

**Before publishing:** this text was produced by machine. Have it proofread
against the printed edition, and get Dawat-e-Islami's permission to publish it.
