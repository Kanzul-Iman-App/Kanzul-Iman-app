"""Clean up aligned Hindi verses: remove leaked commentary, keep bracketed
glosses inside one verse, and nudge boundaries (up to 3 words) to fit the Urdu.
Usage: hi_fix.py hi_aligned.json urdu_ref.txt out.json"""
import sys, json, os
args = sys.argv[1:]
sys.argv = sys.argv[:1] + ['x', args[1], 'x', 'x']
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'hi_align.py'), encoding='utf-8').read()
src = src[:src.index('def align(')]
src = src.replace("ext = json.load(open(sys.argv[1], encoding='utf-8'))", '').replace("COUNTS = json.load(open(sys.argv[3]))", '')
exec(src)
import re as _r
_wh = words_hindi
def words_hindi(t): return _wh(_r.sub(r'\([^()]*\)', ' ', t))
h = json.load(open(args[0], encoding='utf-8'))

# 1. Commentary that leaked into the translation (checked by hand).
def cut(s, a, start, end_incl, keep_end=''):
    t = h[str(s)][a - 1]
    i = t.index(start); j = t.index(end_incl, i) + len(end_incl)
    h[str(s)][a - 1] = t[:i] + keep_end + t[j:]
cut(11, 58, ': मेरी दा’वत से', 'कही थी । ')
cut(53, 13, ': अ़ाम मुफ़स्सिरीन', 'अपनी ', '')
cut(66, 3, 'है या येह मा’ना', 'दो रुकूअ़, ', '')
t = h['114'][5]; h['114'][5] = t[:t.index('जिन्न और आदमी') + len('जिन्न और आदमी')]

# 1b. Arabic phrases that the Hindi edition prints as small pictures of Arabic
# script; inserted in Arabic script, spelled as in the Urdu Kanz ul Iman.
def ins(s, a, before, phrase):
    t = h[str(s)][a - 1]; i = t.index(before) if before else 0
    h[str(s)][a - 1] = t[:i] + phrase + ' ' + t[i:]
ins(28, 27, 'तुम मुझे नेकों में', 'اِنْ شَآءَ اللّٰهُ تَعَالٰی')
ins(55, 4, '', 'مَا كَانَ وَمَا يَكُوْن')
ins(68, 18, 'न कहा', 'اِنْ شَآءَ اللّٰه')

# 2. Bracketed glosses split across verses.
moved = 0
for s, vs in h.items():
    for k in range(len(vs) - 1):
        a, b = vs[k].split(), vs[k + 1].split()
        if ' '.join(a).count('(') > ' '.join(a).count(')') and b:
            for n, w in enumerate(b):
                if '(' in w: break
                if ')' in w:
                    vs[k] = ' '.join(a + b[:n + 1]); vs[k + 1] = ' '.join(b[n + 1:]); moved += 1; break

# 2b. Verses that are empty in the Urdu (muqatta'at letters only) stay empty:
# their Hindi moves on to the next verse.
emptied = []
for s, vs in h.items():
    for k in range(len(vs) - 1):
        if not urdu[int(s)][k + 1].strip() and vs[k].strip():
            vs[k + 1] = (vs[k] + ' ' + vs[k + 1]).strip(); vs[k] = ''; emptied.append(f'{s}:{k + 1}')
print('emptied', emptied, file=sys.stderr)

# 3. Nudge boundaries.
def edge(a, b):
    if not a or not b: return 1.0 if not a and not b else 0.0
    return sum(max(sim(x, y) for y in b) for x in a) / len(a)
def score(words, s, v, side, L=10):
    hc = ''.join(sk_hindi(w) for w in words_hindi(' '.join(words)))
    uc = ''.join(sk_urdu(w) for w in words_urdu(urdu[s][v]))
    if not uc: return 1.0 if not hc else 0.0
    n = min(L, len(uc))
    return sim(hc[-n:], uc[-n:]) if side == 'end' else sim(hc[:n], uc[:n])
def balanced(ws):
    t = ' '.join(ws); return t.count('(') == t.count(')')
nudged = []
for s, vs in h.items():
    s = int(s)
    for k in range(len(vs) - 1):
        a, b = vs[k].split(), vs[k + 1].split()
        if not a or not b: continue
        base = score(a, s, k + 1, 'end') + score(b, s, k + 2, 'start')
        best, bd = base, 0
        for d in range(-3, 4):
            if d == 0: continue
            na, nb = (a + b[:d], b[d:]) if d > 0 else (a[:d], a[d:] + b)
            if not na or not nb or not balanced(na) or not balanced(nb): continue
            sc = score(na, s, k + 1, 'end') + score(nb, s, k + 2, 'start')
            if sc > best + 0.2: best, bd = sc, d
        if bd:
            na, nb = (a + b[:bd], b[bd:]) if bd > 0 else (a[:bd], a[bd:] + b)
            vs[k], vs[k + 1] = ' '.join(na), ' '.join(nb)
            nudged.append(f'{s}:{k + 1}|{k + 2} {bd:+d}')
json.dump(h, open(args[2], 'w', encoding='utf-8'), ensure_ascii=False)
print('brackets moved', moved, 'nudged', len(nudged), ' '.join(nudged), file=sys.stderr)
