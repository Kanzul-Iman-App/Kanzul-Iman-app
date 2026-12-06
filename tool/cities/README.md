# City list for Prayer Times

`build_cities.py` builds `assets/data/cities.json.gz`, the offline
country > state > city list (coordinates and IANA time zones) read by
`lib/features/prayer_times/city_db.dart`.

```
python -I tool/cities/build_cities.py <work_dir> assets/data/cities.json.gz
```

It downloads (if missing) `cities15000.zip`, `admin1CodesASCII.txt` and
`countryInfo.txt` from https://download.geonames.org/export/dump/ into
`<work_dir>`. Keep `<work_dir>` outside the repo. Stdlib only.

Kept: feature class P (populated places with population >= 15000), except
PPLX/PPLH/PPLQ/PPLW/PPLCH. The build fails if key places (Makkah, Madinah,
Karachi, Lahore, Bareilly, ...) are missing.

Format (gzip, compact JSON):

```
{"v":1,
 "countries":[["AE","United Arab Emirates"],...],   // sorted by code
 "tz":["Africa/Abidjan",...],
 "states":{"PK":["Balochistan",...]},               // sorted per country
 "cities":[[name, countryIdx, stateIdx, lat, lng, tzIdx, population],...]}
```

`stateIdx` indexes `states[countryCode]`; `-1` means no state. Lat/lng have
4 decimals. Cities are sorted by population, biggest first.

Data: GeoNames (https://www.geonames.org), CC-BY 4.0. Credit GeoNames in the
app's About/licences screen.
