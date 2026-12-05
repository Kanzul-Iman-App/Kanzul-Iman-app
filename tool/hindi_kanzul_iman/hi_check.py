"""Flag Hindi verses whose first/last words do not match the Urdu verse.
Usage: hi_check.py hi_aligned.json urdu_ref.txt"""
import sys, json, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.argv, args = sys.argv[:1] + ['x', sys.argv[2], 'x', 'x'], sys.argv[1:]
import importlib.util
src = open(os.path.join(os.path.dirname(__file__), 'hi_align.py'), encoding='utf-8').read()
src = src[:src.index('def align(')]
src = src.replace("ext = json.load(open(sys.argv[1], encoding='utf-8'))", '').replace("COUNTS = json.load(open(sys.argv[3]))", '')
exec(src)
import re as _r
_wh = words_hindi
def words_hindi(t): return _wh(_r.sub(r'\([^()]*\)', ' ', t))
h = json.load(open(args[0], encoding='utf-8'))
bad = 0; total = 0
def edge_sim(a, b):
    if not a or not b: return 1.0 if not a and not b else 0.0
    return sum(max(sim(x, y) for y in b) for x in a) / len(a)
for s, vs in h.items():
    s = int(s)
    for a, t in enumerate(vs, 1):
        hw = [sk_hindi(w) for w in words_hindi(t)]
        uw = [sk_urdu(w) for w in words_urdu(urdu[s][a])]
        total += 1
        if not hw and not uw: continue
        st = edge_sim(hw[:3], uw[:5]); en = edge_sim(hw[-3:], uw[-5:])
        ratio = len(hw) / max(len(uw), 1)
        if st < 0.55 or en < 0.55 or not (0.6 < ratio < 1.6):
            bad += 1
            print(f'{s}:{a}\tstart {st:.2f} end {en:.2f} words {len(hw)}/{len(uw)}\t{t[:50]} … {t[-40:]}')
print('flagged', bad, 'of', total, file=sys.stderr)
