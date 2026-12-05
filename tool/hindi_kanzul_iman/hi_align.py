"""Place verse boundaries in the extracted Hindi text by aligning it, word by word,
with the Urdu Kanz ul Iman (the Hindi edition is the same translation in
Devanagari). Detected verse markers are used to snap and cross-check.

Usage: hi_align.py hi_extract.json urdu_ref.txt counts.json out_prefix
"""
import sys, json, re, unicodedata
import numpy as np

sys.stdout.reconfigure(encoding='utf-8')
ext = json.load(open(sys.argv[1], encoding='utf-8'))
COUNTS = json.load(open(sys.argv[3]))
outp = sys.argv[4]

urdu = {}
for line in open(sys.argv[2], encoding='utf-8'):
    s, a, t = line.rstrip('\n').split('|', 2)
    urdu.setdefault(int(s), {})[int(a)] = t

# --- phonetic skeletons ---------------------------------------------------
U = {'ب': 'b', 'پ': 'p', 'ت': 't', 'ٹ': 'T', 'ث': 's', 'ج': 'j', 'چ': 'c', 'ح': 'h', 'خ': 'x',
     'د': 'd', 'ڈ': 'D', 'ذ': 'z', 'ر': 'r', 'ڑ': 'R', 'ز': 'z', 'ژ': 'z', 'س': 's', 'ش': 'S',
     'ص': 's', 'ض': 'z', 'ط': 't', 'ظ': 'z', 'ع': '', 'غ': 'g', 'ف': 'f', 'ق': 'k', 'ک': 'k',
     'ك': 'k', 'گ': 'g', 'ل': 'l', 'م': 'm', 'ن': 'n', 'ں': 'n', 'و': 'v', 'ہ': 'h', 'ھ': 'h',
     'ه': 'h', 'ۃ': 'h', 'ة': 'h', 'ی': 'y', 'ي': 'y', 'ے': 'y', 'ئ': 'y', 'ۓ': 'y', 'ء': '',
     'ا': '', 'آ': '', 'أ': '', 'إ': '', 'ٰ': '', 'ؤ': 'v'}
H = {'क': 'k', 'ख': 'k', 'ग': 'g', 'घ': 'g', 'च': 'c', 'छ': 'c', 'ज': 'j', 'झ': 'j', 'ट': 'T',
     'ठ': 'T', 'ड': 'D', 'ढ': 'D', 'त': 't', 'थ': 't', 'द': 'd', 'ध': 'd', 'न': 'n', 'प': 'p',
     'फ': 'p', 'ब': 'b', 'भ': 'b', 'म': 'm', 'य': 'y', 'र': 'r', 'ल': 'l', 'व': 'v', 'श': 'S',
     'स': 's', 'ह': 'h', 'ं': 'n', 'ँ': 'n',
     'ी': 'y', 'े': 'y', 'ै': 'y', 'ू': 'v', 'ो': 'v', 'ौ': 'v',
     'ई': 'y', 'ए': 'y', 'ऐ': 'y', 'ऊ': 'v', 'ओ': 'v', 'औ': 'v'}
NUKTA_MAP = {'क': 'k', 'ख': 'x', 'ग': 'g', 'ज': 'z', 'फ': 'f', 'ड': 'R', 'ढ': 'R'}


def sk_urdu(w):
    w = unicodedata.normalize('NFC', w)
    return ''.join(U.get(ch, '') for ch in w)


def sk_hindi(w):
    out = []
    chars = list(w)
    for i, ch in enumerate(chars):
        if ch == '़':
            continue
        nk = i + 1 < len(chars) and chars[i + 1] == '़'
        if nk and ch in NUKTA_MAP:
            out.append(NUKTA_MAP[ch])
        else:
            out.append(H.get(ch, ''))
    return ''.join(out)


def lev(a, b):
    if a == b: return 0
    if not a or not b: return max(len(a), len(b))
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        cur = [i]
        for j, cb in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca != cb)))
        prev = cur
    return prev[-1]


def sim(a, b):
    if not a and not b: return 0.5
    if not a or not b: return 0.0
    return 1 - lev(a, b) / max(len(a), len(b))


def words_urdu(t):
    t = re.sub(r'\[\d+\]', ' ', t)
    return [w for w in re.split(r'[\s،۔؟!:؛,.()\-–“”"\'’]+', t) if w]


def words_hindi(t):
    return [w for w in re.split(r'[\s,।?!:;()\-–“”"\'’]+', t) if w]


def align(hs, us, band=250):
    """Global alignment; returns list of (i, j) matched index pairs."""
    n, m = len(hs), len(us)
    NEG = -1e9
    GAP = -0.45
    score = np.full((n + 1, m + 1), NEG, dtype=np.float32)
    back = np.zeros((n + 1, m + 1), dtype=np.int8)
    score[0, 0] = 0
    ratio = m / max(n, 1)
    simcache = {}
    for i in range(0, n + 1):
        c = int(i * ratio)
        lo, hi = max(0, c - band), min(m, c + band)
        for j in range(lo, hi + 1):
            if i == 0 and j == 0: continue
            best, arg = NEG, 0
            if i > 0 and j > 0 and score[i - 1, j - 1] > NEG / 2:
                key = (hs[i - 1], us[j - 1])
                s = simcache.get(key)
                if s is None:
                    s = simcache[key] = sim(*key)
                v = score[i - 1, j - 1] + (2.2 * s - 1.0)
                if v > best: best, arg = v, 1
            if i > 0 and score[i - 1, j] > NEG / 2:
                v = score[i - 1, j] + GAP
                if v > best: best, arg = v, 2
            if j > 0 and score[i, j - 1] > NEG / 2:
                v = score[i, j - 1] + GAP
                if v > best: best, arg = v, 3
            score[i, j] = best; back[i, j] = arg
    pairs = []
    i, j = n, m
    while i > 0 or j > 0:
        a = back[i, j]
        if a == 1:
            pairs.append((i - 1, j - 1)); i -= 1; j -= 1
        elif a == 2: i -= 1
        elif a == 3: j -= 1
        else: break
    return pairs[::-1]


result = {}
report = []
for sn, s in enumerate(ext, 1):
    if sn > 114: break
    n_verses = COUNTS[sn - 1] if sn != 1 else 7   # Al-Fatihah in the Indo-Pak count (Bismillah apart)
    # Hindi words with marker cut positions
    hw, cuts = [], set()
    for vi, v in enumerate(s['verses']):
        for w in v:
            hw.append(w)
        cuts.add(len(hw))
    cuts.discard(0); cuts.discard(len(hw))
    hsk = [sk_hindi(w) for w in hw]
    # Urdu words with verse ends
    us, uend = [], []
    for a in range(1, n_verses + 1):
        for w in words_urdu(urdu[sn][a]):
            us.append(sk_urdu(w))
        uend.append(len(us))
    # align skeleton tokens (Hindi words may contain several tokens? keep 1:1)
    pairs = align(hsk, us)
    h_of_u = {}
    for i, j in pairs:
        if sim(hsk[i], us[j]) >= 0.5:
            h_of_u[j] = i
    bounds = []
    for k in range(n_verses - 1):
        e = uend[k]                  # Urdu words [0, e) belong to verses 1..k+1
        left = [h_of_u[j] for j in range(max(0, e - 6), e) if j in h_of_u]
        right = [h_of_u[j] for j in range(e, min(len(us), e + 6)) if j in h_of_u]
        if left and right and max(left) + 1 == min(right) and left[-1] == max(left) and right[0] == min(right)                 and e - 1 in h_of_u and e in h_of_u:
            est = ('exact', min(right))
        elif left and right:
            est = (max(left) + 1 + min(right)) / 2
        elif left:
            est = max(left) + 1
        elif right:
            est = min(right)
        else:
            est = None
        bounds.append(est)
    final, status = [], []
    prev = 0
    for k, est in enumerate(bounds):
        if est is None:
            final.append(None); status.append('none'); continue
        if isinstance(est, tuple):
            b = max(est[1], prev); final.append(b); prev = b
            status.append('marker' if b in cuts else 'exact'); continue
        near = [c for c in cuts if abs(c - est) <= 2.01 and c >= prev]
        if near:
            b = min(near, key=lambda c: abs(c - est)); status.append('marker')
        else:
            b = int(round(est)); status.append('align')
        b = max(b, prev)
        final.append(b); prev = b
    # fill unknowns by interpolation
    for k, b in enumerate(final):
        if b is None:
            lo = next((final[x] for x in range(k - 1, -1, -1) if final[x] is not None), 0)
            final[k] = lo
    edges = [0] + final + [len(hw)]
    verses = [' '.join(hw[edges[k]:edges[k + 1]]) for k in range(n_verses)]
    unused = sorted(c for c in cuts if c not in final)
    result[sn] = verses
    n_al = status.count('align')
    report.append(f'{sn}\tverses {n_verses}\tmarker-snapped {status.count("marker")}\talign-only {n_al}\t'
                  f'markers unused {len(unused)}\thindi words {len(hw)} urdu words {len(us)}')
    for k, st in enumerate(status):
        if st not in ('marker', 'exact'):
            report.append(f'   {sn}:{k + 1}|{k + 2} {st} est={bounds[k]} -> {final[k]}')
    print(report[-1 - sum(1 for st in status if st not in ('marker', 'exact'))], file=sys.stderr)

json.dump(result, open(outp + '.json', 'w', encoding='utf-8'), ensure_ascii=False)
open(outp + '.report.txt', 'w', encoding='utf-8').write('\n'.join(report) + '\n')
