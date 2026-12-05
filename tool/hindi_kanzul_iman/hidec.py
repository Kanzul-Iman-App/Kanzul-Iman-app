"""Decode the B-Bharati legacy Hindi encoding (Kanz ul Iman Hindi PDF) to Unicode."""

# Half forms: completed to a full consonant by the vertical bar (0xa2).
HALF = {0x53: 'स', 0x7d: 'म', 0x78: 'ग', 0x7c: 'भ', 0xcf: 'ब', 0xc1: 'ज', 0xd3: 'च',
        0xe0: 'श', 0x2030: 'थ', 0x76: 'क', 0x79: 'त', 0x153: 'त्त',
        0xdb: 'झ', 0xcd: 'घ', 0x77: 'ख', 0x7e: 'ज', 0x2026: 'ज', 0x201e: 'स'}
# Half forms that never take the bar.
HALF_ONLY = {0x2039: 'न', 0xc3: 'व', 0xcb: 'ल', 0xc4: 'य', 0x152: 'प', 0x160: 'ध'}
FULL = {0xb1: 'व', 0xb2: 'य', 0xb6: 'ख', 0xbc: 'त', 0xc0: 'छ', 0xc5: 'ट', 0xc6: 'ठ',
        0xc7: 'ड', 0xc9: 'ढ', 0xce: 'द', 0xd0: 'प', 0xda: 'र', 0xdc: 'क', 0xc8: 'फ', 0xe3: 'ह',
        0xdd: 'न', 0x48: 'ल', 0x7a: 'फ', 0x7b: 'ध', 0x2122: 'च', 0xa4: 'ह',
        0x4c: 'रु', 0x4d: 'रू', 0x52: 'क्र', 0x5e: 'ट्ट', 0x61: 'ड्ड', 0x67: 'द्द', 0x6e: 'ठ्ठ',
        0xba: 'ख्र', 0x70: 'श्च'}
VOWEL = {0xa5: 'अ', 0xa7: 'इ', 0xa9: 'उ', 0xaa: 'ऊ', 0xbb: 'ए'}
MATRA = {0xa2: 'ा', 0xe8: 'ी', 0xe9: 'ु', 0xea: 'ू', 0xef: 'े', 0xf1: 'ै', 0xb4: 'ं', 0xe6: 'ं', 0xf5: 'ॅ'}
PUNCT = {0x20: ' ', 0x21: '!', 0x28: '(', 0x29: ')', 0x2c: ',', 0x2d: '-', 0x2e: '.', 0x3a: ':',
         0x3f: '?', 0x4a: '।', 0x5b: '[', 0x5d: ']', 0x2019: '’', 0x201c: '“', 0x201d: '”'}
DROP = {0x55}            # right half of क/फ, drawn with the left half
PRE_I = {0xe7: 'ि', 0x3c: 'ि', 0xf4: 'िं'}
NUKTA, RAKAR, HALANT, REPH = 0x47, 0xed, 0xec, 0xfc


def decode(codes, unknown=None):
    """codes: list of ints (glyph codes as PyMuPDF reports them)."""
    sylls = []           # each syllable: [text, kind]  kind: C (consonant-led), V, P
    pend_i = None
    i, n = 0, len(codes)
    while i < n:
        c = codes[i]
        if c in DROP:
            i += 1; continue
        if c in PRE_I:
            pend_i = PRE_I[c]; i += 1; continue
        if c in HALF or c in HALF_ONLY or c in FULL:
            cl = ''
            while i < n:
                c = codes[i]
                if c in DROP: i += 1; continue
                if c == NUKTA and cl: cl += '़'; i += 1; continue
                if c in HALF:
                    j = i + 1
                    nk = ''
                    while j < n and codes[j] in (NUKTA,) + tuple(DROP):
                        if codes[j] == NUKTA: nk = '़'
                        j += 1
                    if j < n and codes[j] == 0xa2:
                        cl += HALF[c] + nk; i = j + 1; break
                    cl += HALF[c] + nk + '्'; i = j; continue
                if c in HALF_ONLY:
                    cl += HALF_ONLY[c] + '्'; i += 1; continue
                if c in FULL:
                    cl += FULL[c]; i += 1
                    while i < n and codes[i] in (NUKTA,) + tuple(DROP):
                        if codes[i] == NUKTA: cl += '़'
                        i += 1
                    break
                break
            while i < n and codes[i] in (RAKAR, HALANT):
                cl += '्र' if codes[i] == RAKAR else '्'; i += 1
            if pend_i:
                cl += pend_i; pend_i = None
            sylls.append([cl, 'C']); continue
        if c in MATRA or c == RAKAR or c == HALANT:
            m = MATRA.get(c) or ('्र' if c == RAKAR else '्')
            if sylls: sylls[-1][0] += m
            else: sylls.append([m, 'P'])
            i += 1; continue
        if c == NUKTA:
            if sylls: sylls[-1][0] += '़'
            i += 1; continue
        if c == REPH:
            if sylls and sylls[-1][0] == 'इ':
                sylls[-1][0] = 'ई'
            elif sylls and sylls[-1][1] in ('C', 'V'):
                sylls[-1][0] = 'र्' + sylls[-1][0]
            else:
                sylls.append(['{reph}', 'P'])
            i += 1; continue
        if c == 0x5a:   # reph + anusvara
            if sylls and sylls[-1][1] in ('C', 'V'):
                sylls[-1][0] = 'र्' + sylls[-1][0] + 'ं'
            i += 1; continue
        if c in VOWEL:
            sylls.append([VOWEL[c], 'V']); i += 1; continue
        if c in PUNCT:
            sylls.append([PUNCT[c], 'P']); i += 1; continue
        if unknown is not None:
            unknown[c] = unknown.get(c, 0) + 1
        sylls.append(['{%02x}' % c, 'P']); i += 1
    if pend_i:
        sylls.append(['{i}', 'P'])
    return normalize(''.join(s[0] for s in sylls))


import re as _re
def normalize(s):
    s = _re.sub('([क-ह])ा़', r'\1़ा', s)
    s = s.replace('ाॅ', 'ॉ')
    for a, b in (('ाे', 'ो'), ('ाै', 'ौ'), ('अो', 'ओ'), ('अौ', 'औ'), ('अा', 'आ'),
                 ('एे', 'ऐ'), ('ि़', '़ि'), ('ंा', 'ां'), ('ंे', 'ें'), ('ंै', 'ैं'),
                 ('ंो', 'ों'), ('ंौ', 'ौं'), ('ंी', 'ीं'), ('ंू', 'ूं'), ('ंु', 'ुं')):
        s = s.replace(a, b)
    return s
