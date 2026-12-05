"""Download a Dawat-e-Islami translation as surah|ayah|text lines.

Usage: fetch_urdu_reference.py <folder with a saved surah page, baqarah4.html> out.txt <type>
Type 1 is the Urdu Kanz ul Iman, used only as the alignment reference for the Hindi.
"""
import json, re, html, sys, time, urllib.request
web = sys.argv[1]; out = sys.argv[2]; T = sys.argv[3]
page = open(f'{web}/baqarah4.html', encoding='utf-8').read()
slugs = json.loads(re.search(r'let surahList = (\[.*?\]);', page).group(1))
assert len(slugs) == 114, len(slugs)
box = re.compile(r'<div class="ayahTranslateBox" id="ayah-(\d+)" data-ayat-number="(\d+)">(.*?)(?=<div class="ayahTranslateBox" |\Z)', re.S)
def get(url):
    for attempt in range(4):
        try:
            req = urllib.request.Request(url, headers={'User-Agent': 'Mozilla/5.0'})
            return urllib.request.urlopen(req, timeout=60).read().decode('utf-8-sig')
        except Exception as e:
            print('retry', url, e, file=sys.stderr); time.sleep(3)
    raise SystemExit('failed ' + url)
verses = {}
for s, slug in enumerate(slugs, 1):
    p = 1
    while True:
        d = json.loads(get(f'https://www.dawateislami.net/quran/{T}/surah-{slug}/translation/ajax/{p}'))
        for m in box.finditer(d['html']):
            a = int(m.group(2)); body = m.group(3)
            sid = re.search(r'data-surah-id="(\d+)"', body)
            if a == 0: continue
            assert sid and int(sid.group(1)) == s, (s, a)
            t = re.search(r'<p class="ayahTranslaBtnp[^"]*"[^>]*>(.*?)</p>', body, re.S).group(1)
            t = html.unescape(re.sub(r'<[^>]+>', '', t))
            verses[(s, a)] = re.sub(r'\s+', ' ', t).strip()
        if not d.get('hasMore'): break
        p += 1; time.sleep(0.3)
    print(s, slug, sum(1 for k in verses if k[0] == s), file=sys.stderr)
    time.sleep(0.3)
with open(out, 'w', encoding='utf-8', newline='\n') as f:
    for (s, a), t in sorted(verses.items()):
        f.write(f'{s}|{a}|{t}\n')
print('total', len(verses), file=sys.stderr)
