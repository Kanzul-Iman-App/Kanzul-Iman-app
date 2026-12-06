"""Builds assets/data/cities.json.gz from GeoNames data (CC-BY 4.0).

Usage:
    python -I tool/cities/build_cities.py <work_dir> <output.json.gz>

Downloads cities15000.zip, admin1CodesASCII.txt and countryInfo.txt into
<work_dir> (skipped if already there) and writes a compact gzip JSON:

    {"v": 1,
     "countries": [[code, name], ...],          # sorted by code
     "tz": [ianaId, ...],
     "states": {code: [stateName, ...], ...},   # per country, sorted
     "cities": [[name, countryIdx, stateIdx, lat, lng, tzIdx, pop], ...]}

stateIdx indexes states[countries[countryIdx][0]]; -1 means no state.
Stdlib only.
"""
import csv
import gzip
import io
import json
import os
import sys
import urllib.request
import zipfile

BASE = 'https://download.geonames.org/export/dump/'
FILES = ['cities15000.zip', 'admin1CodesASCII.txt', 'countryInfo.txt']
# Sections of cities, historical, abandoned and destroyed places.
SKIP_CODES = {'PPLX', 'PPLH', 'PPLQ', 'PPLW', 'PPLCH'}
MUST_HAVE = [('Makkah', 'SA'), ('Madinah', 'SA'), ('Karachi', 'PK'),
             ('Lahore', 'PK'), ('New Delhi', 'IN'), ('Mumbai', 'IN'),
             ('Bareilly', 'IN'), ('Dhaka', 'BD'), ('London', 'GB'),
             ('Dubai', 'AE')]


def download(work):
    os.makedirs(work, exist_ok=True)
    for f in FILES:
        path = os.path.join(work, f)
        if os.path.exists(path) and os.path.getsize(path) > 0:
            continue
        print('downloading', f)
        req = urllib.request.Request(BASE + f,
                                     headers={'User-Agent': 'city-builder'})
        with urllib.request.urlopen(req, timeout=120) as r, \
                open(path, 'wb') as out:
            out.write(r.read())


def tsv_lines(text):
    for line in text.splitlines():
        if line and not line.startswith('#'):
            yield line.split('\t')


def main(work, out_path):
    download(work)
    with open(os.path.join(work, 'countryInfo.txt'), encoding='utf-8') as f:
        country_names = {r[0]: r[4] for r in tsv_lines(f.read()) if len(r) > 4}
    with open(os.path.join(work, 'admin1CodesASCII.txt'),
              encoding='utf-8') as f:
        admin1 = {}
        for r in tsv_lines(f.read()):
            if len(r) >= 3:
                admin1[r[0]] = r[1] or r[2]
    with zipfile.ZipFile(os.path.join(work, 'cities15000.zip')) as z:
        raw = z.read('cities15000.txt').decode('utf-8')

    rows = []
    for r in csv.reader(io.StringIO(raw), delimiter='\t',
                        quoting=csv.QUOTE_NONE):
        if len(r) < 19 or r[6] != 'P' or r[7] in SKIP_CODES:
            continue
        cc = r[8]
        if cc not in country_names or not r[17]:
            continue
        state = admin1.get(cc + '.' + r[10], '')
        rows.append((r[1], cc, state, round(float(r[4]), 4),
                     round(float(r[5]), 4), r[17], int(r[14] or 0)))

    codes = sorted({row[1] for row in rows})
    cidx = {c: i for i, c in enumerate(codes)}
    tzs = sorted({row[5] for row in rows})
    tidx = {t: i for i, t in enumerate(tzs)}
    states = {c: sorted({row[2] for row in rows if row[1] == c and row[2]})
              for c in codes}
    sidx = {c: {s: i for i, s in enumerate(v)} for c, v in states.items()}
    rows.sort(key=lambda row: -row[6])
    cities = [[n, cidx[c], sidx[c].get(s, -1), la, lo, tidx[t], p]
              for n, c, s, la, lo, t, p in rows]
    data = {'v': 1, 'countries': [[c, country_names[c]] for c in codes],
            'tz': tzs, 'states': {c: v for c, v in states.items() if v},
            'cities': cities}

    present = {(row[0], row[1]) for row in rows}
    missing = [m for m in MUST_HAVE if m not in present]
    if missing:
        sys.exit('missing required places: %r' % missing)

    blob = json.dumps(data, ensure_ascii=False, separators=(',', ':'))
    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    with open(out_path, 'wb') as f:
        # mtime=0 keeps the output byte-identical across rebuilds.
        f.write(gzip.compress(blob.encode('utf-8'), 9, mtime=0))
    print('%d cities, %d countries, %d time zones, %d bytes -> %s' % (
        len(cities), len(codes), len(tzs), os.path.getsize(out_path),
        out_path))


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
