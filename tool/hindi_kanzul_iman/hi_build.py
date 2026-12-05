"""Write the aligned Hindi verses as surah|ayah|text in the app's numbering.

Usage: hi_build.py hi_aligned.json hi_extract.json out.txt
"""
import sys, json, re
sys.stdout.reconfigure(encoding='utf-8')
al = json.load(open(sys.argv[1], encoding='utf-8'))
ext = json.load(open(sys.argv[2], encoding='utf-8'))


def clean(t):
    t = re.sub(r'\s+', ' ', t).strip()
    t = re.sub(r'\s+([,।?!:;)])', r'\1', t)
    t = re.sub(r'\(\s+', '(', t)
    return t


rows = {}
for s, verses in al.items():
    s = int(s)
    for a, t in enumerate(verses, 1):
        rows[(s, a)] = clean(t)
# Al-Fatihah: 1:1 is the Bismillah, 1:7 joins the Indo-Pak 6 and 7.
bism = 'अल्लाह के नाम से शुरूअ़ जो बहुत मेह्रबान रह़मत वाला'
f = {1: bism, 7: rows[(1, 6)] + ' ' + rows[(1, 7)]}
for k in range(2, 7):
    f[k] = rows[(1, k - 1)]
for k in range(1, 8):
    rows[(1, k)] = f[k]
unknown = [k for k, t in rows.items() if '{' in t]
empty = [k for k, t in rows.items() if not t]
with open(sys.argv[3], 'w', encoding='utf-8', newline='\n') as o:
    for (s, a), t in sorted(rows.items()):
        if t:
            o.write(f'{s}|{a}|{t}\n')
print('verses', len(rows), 'written', len(rows) - len(empty), 'empty', empty[:20], 'with unknown glyphs', unknown[:20])
