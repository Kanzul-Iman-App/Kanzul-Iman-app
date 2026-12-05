"""Extract the Hindi Kanz ul Iman translation verse by verse from the Dawat-e-Islami PDF.

Usage: hi_extract.py hi.pdf counts.json out_prefix [first_page last_page]
"""
import sys, os, json, re, math, fitz
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import hidec

src, counts_path, outp = sys.argv[1], sys.argv[2], sys.argv[3]
doc = fitz.open(src)
a = int(sys.argv[4]) if len(sys.argv) > 4 else 7
b = int(sys.argv[5]) if len(sys.argv) > 5 else doc.page_count
COUNTS = json.load(open(counts_path))          # list of 114 verse counts

MARK = '¶'


def bands(p):
    ims = [fitz.Rect(im['bbox']) for im in p.get_image_info()]
    return [r for r in ims if 70 < r.x0 < 100 and 380 < r.width < 440 and r.height > 30]


def page_markers(p, rects):
    out = []
    for r in rects:
        z = 150 / 72
        pix = p.get_pixmap(dpi=150, clip=r)
        import numpy as np, cv2
        img = np.frombuffer(pix.samples, np.uint8).reshape(pix.height, pix.width, pix.n)[:, :, :3]
        gray = cv2.cvtColor(img, cv2.COLOR_RGB2GRAY)
        circles = cv2.HoughCircles(cv2.medianBlur(gray, 3), cv2.HOUGH_GRADIENT, dp=1, minDist=15,
                                   param1=120, param2=18, minRadius=9, maxRadius=17)
        if circles is None: continue
        h, w = gray.shape
        for x, y, rad in circles[0]:
            if not (6.0 <= rad / z <= 8.8): continue
            y0, y1 = int(y - rad * 0.55), int(y + rad * 0.55); x0, x1 = int(x - rad * 0.55), int(x + rad * 0.55)
            inner = float((gray[max(y0, 0):y1, max(x0, 0):x1] < 140).mean()) if y1 > y0 and x1 > x0 else 0
            if rad / z < 7.2 and inner < 0.15: continue
            hits = 0
            for k in range(72):
                an = 2 * math.pi * k / 72
                for dr in (-2, -1, 0, 1, 2):
                    xx = int(round(x + (rad + dr) * math.cos(an))); yy = int(round(y + (rad + dr) * math.sin(an)))
                    if 0 <= xx < w and 0 <= yy < h and gray[yy, xx] < 140:
                        hits += 1; break
            if hits / 72 >= 0.97:
                out.append((r.x0 + x / z, r.y0 + y / z))
    return out


def is_intro(t):
    return t.lstrip().startswith('सूरए') and ('मक्किय्या' in t or 'मदनिय्या' in t) and ('आय' in t or 'रुकू' in t)


def page_intros(p):
    """Surah intro lines anywhere on the page (large print): list of (baseline, text)."""
    out = []
    for blk in p.get_text('rawdict')['blocks']:
        for l in blk.get('lines', []):
            sp = [s for s in l['spans'] if s['font'].startswith('BBharati')]
            if not sp or max(s['size'] for s in sp) < 12: continue
            t = hidec.decode([ord(c['c']) for s in sp for c in s['chars']])
            if is_intro(t): out.append((l['bbox'][3], t))
    return sorted(out)


def page_lines(p, rects):
    """Hindi lines inside the Arabic bands: list of (y, [(x0, x1, text)])."""
    import collections
    rows = []
    blocks = p.get_text('rawdict')['blocks']
    sz = collections.Counter()
    for blk in blocks:
        for l in blk.get('lines', []):
            top = l['bbox'][1]
            if any(r.y0 - 2 <= top <= r.y1 - 15 for r in rects):
                for s in l['spans']:
                    if s['font'].startswith('BBharati'): sz[round(s['size'], 1)] += len(s['chars'])
    main = sz.most_common(1)[0][0] if sz else None
    for blk in blocks:
        for l in blk.get('lines', []):
            top = l['bbox'][1]
            if not any(r.y0 - 2 <= top <= r.y1 + 2 for r in rects): continue
            big = max((s for s in l['spans'] if s['font'].startswith('BBharati')), key=lambda s: len(s['chars']), default=None)
            if big is None: continue
            deep = any(r.y0 - 2 <= top <= r.y1 - 10 for r in rects)
            if not deep and main is not None and abs(big['size'] - main) > 0.3: continue
            for s in l['spans']:
                if not s['font'].startswith('BBharati'): continue
                # split into words at spaces
                word = []
                for c in s['chars'] + [None]:
                    if c is None or ord(c['c']) == 0x20:
                        if word:
                            codes = [ord(ch['c']) for ch in word]
                            rows.append((s['bbox'][3], word[0]['bbox'][0], word[-1]['bbox'][2],
                                         hidec.decode(codes)))
                        word = []
                    else:
                        word.append(c)
    # group into lines by baseline
    rows.sort(key=lambda r: (round(r[0]), r[1]))
    lines = []
    for y, x0, x1, t in rows:
        if lines and abs(lines[-1][0] - y) < 4:
            lines[-1][1].append((x0, x1, t))
        else:
            lines.append([y, [(x0, x1, t)]])
    for L in lines: L[1].sort()
    return lines


stream = []      # tokens: words, MARK, ('SURAH',) , ('BISM',)
log = []
for pg in range(a, b):
    p = doc[pg]
    rects = bands(p)
    intros = page_intros(p); done_y = []
    lines = page_lines(p, rects) if rects else []
    mks = page_markers(p, rects) if rects else []
    # attach each marker to the first Hindi line below it
    per_line = {i: [] for i in range(len(lines))}
    for mx, my in mks:
        cand = [i for i, L in enumerate(lines) if my < L[0] <= my + 60]
        if not cand:
            log.append(f'p{pg}: marker at {mx:.0f},{my:.0f} has no line'); continue
        per_line[min(cand, key=lambda i: lines[i][0])].append(mx)
    for i, (y, words) in enumerate(lines):
        text = ' '.join(w[2] for w in words)
        while intros and intros[0][0] < y + 2:
            iy, it = intros.pop(0)
            stream.append(('SURAH', pg, it)); done_y.append(iy)
        if is_intro(text) or ('आयत' in text and 'रुकू' in text and ('मक्किय्या' in text or 'मदनिय्या' in text)):
            if not any(abs(d - y) < 6 for d in done_y):
                stream.append(('SURAH', pg, text)); done_y.append(y)
            continue
        if text.startswith('अल्लाह के नाम से शुरू'):
            stream.append(('BISM', pg, text))
            # in Al-Fatihah this line is verse 1 and carries a marker
            if per_line[i]:
                stream.extend(w[2] for w in words); stream.append(MARK)
            continue
        cuts = []
        L0, L1 = min(r.x0 for r in rects), max(r.x1 for r in rects)
        # gaps: (left, right, index of the word after the gap)
        gaps = [(L0, words[0][0], 0)]
        gaps += [(words[k][1], words[k + 1][0], k + 1) for k in range(len(words) - 1)]
        gaps.append((words[-1][1], L1, len(words)))
        for mx in per_line[i]:
            target = L0 + L1 - mx
            near = [g for g in gaps if abs((g[0] + g[1]) / 2 - target) <= 70]
            if not near:
                near = [min(gaps, key=lambda g: abs((g[0] + g[1]) / 2 - target))]
            def width(g):
                w = g[1] - g[0]
                if g[2] in (0, len(words)): w = max(w, 15)
                return w
            g = max(near, key=lambda g: (round(width(g)), -abs((g[0] + g[1]) / 2 - target)))
            cuts.append(g[2])
        cuts.sort()
        k = 0
        for wi, (x0, x1, t) in enumerate(words):
            while k < len(cuts) and cuts[k] == wi:
                stream.append(MARK); k += 1
            stream.append(t)
        while k < len(cuts):
            stream.append(MARK); k += 1
    for _, t in intros: stream.append(('SURAH', pg, t))
    if pg % 50 == 0: print('page', pg, file=sys.stderr)

# split into surahs and verses
surahs = []
cur = None
for tok in stream:
    if isinstance(tok, tuple):
        if tok[0] == 'SURAH':
            cur = {'page': tok[1], 'intro': tok[2], 'verses': [[]]}
            surahs.append(cur)
        elif tok[0] == 'BISM' and cur is None:
            cur = {'page': tok[1], 'intro': '(Fatihah)', 'verses': [[]]}
            surahs.append(cur)
        continue
    if cur is None: continue
    if tok == MARK:
        cur['verses'].append([])
    else:
        cur['verses'][-1].append(tok)

json.dump(surahs, open(outp + '.json', 'w', encoding='utf-8'), ensure_ascii=False)
with open(outp + '.log', 'w', encoding='utf-8') as f:
    f.write('\n'.join(log) + '\n')
    for n, s in enumerate(surahs, 1):
        got = len([v for v in s['verses'] if v])
        exp = COUNTS[n - 1] if n <= 114 else -1
        f.write(f"{n}\tp{s['page']}\t{got}\t{exp}\t{'OK' if got == exp else 'MISMATCH'}\t{s['intro'][:60]}\n")
print('surahs', len(surahs), file=sys.stderr)
