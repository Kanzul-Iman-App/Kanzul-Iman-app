"""Downloads the English Kanz ul Iman from Dawat-e-Islami's online Quran as
surah|ayah|text lines, ready for tool/import_translation.dart.

    python tool/fetch_kanzul_iman_en.py kanzul_iman_en.txt

On dawateislami.net/quran this is translation type 3 (shown there as
"Kanz ul Iman"); it is the text of the book "An English Translation of
Kanz ul Iman: The Treasure of Faith" (Maktaba-tul-Madina). Al-Fatihah is
renumbered to the app's count: 1:1 is the Bismillah and 1:7 joins the site's
1.6 and 1.7.
"""
import html, json, re, sys, time, urllib.request

BASE = 'https://www.dawateislami.net/quran'
BOX = re.compile(r'<div class="ayahTranslateBox" id="ayah-\d+" data-ayat-number="(\d+)">'
                 r'(.*?)(?=<div class="ayahTranslateBox" |\Z)', re.S)


def get(url):
    for _ in range(4):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
            return urllib.request.urlopen(req, timeout=60).read().decode('utf-8-sig')
        except Exception as e:  # retry on network errors
            print('retry', url, e, file=sys.stderr)
            time.sleep(3)
    sys.exit('failed: ' + url)


def main(out):
    page = get(f'{BASE}/surah-al-baqarah/translation-4')
    slugs = json.loads(re.search(r'let surahList = (\[.*?\]);', page).group(1))
    assert len(slugs) == 114
    verses = {}
    for s, slug in enumerate(slugs, 1):
        p = 1
        while True:
            d = json.loads(get(f'{BASE}/3/surah-{slug}/translation/ajax/{p}'))
            for m in BOX.finditer(d['html']):
                a, body = int(m.group(1)), m.group(2)
                sid = re.search(r'data-surah-id="(\d+)"', body)
                if a and (not sid or int(sid.group(1)) != s):
                    sys.exit(f'unexpected verse in surah {s}: {a}')
                t = re.search(r'<p class="ayahTranslaBtnp[^"]*"[^>]*>(.*?)</p>', body, re.S).group(1)
                verses[(s, a)] = re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', '', t))).strip()
            if not d.get('hasMore'):
                break
            p += 1
            time.sleep(0.3)
        print(s, slug, file=sys.stderr)
        time.sleep(0.3)
    # Al-Fatihah to the app's numbering.
    f = {1: verses[(1, 0)], 7: verses[(1, 6)] + ' ' + verses[(1, 7)]}
    for k in range(2, 7):
        f[k] = verses[(1, k - 1)]
    for k in range(1, 8):
        verses[(1, k)] = f[k]
    with open(out, 'w', encoding='utf-8', newline='\n') as o:
        for (s, a), t in sorted(verses.items()):
            if a:
                o.write(f'{s}|{a}|{t}\n')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
