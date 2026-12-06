// CONTRACT (written by the monitor): the public API below is shared by every
// Prayer Times agent. The data agent implements the bodies; nobody changes the
// signatures without the monitor's say-so.
//
// Data: assets/data/cities.json.gz, built by tool/cities/build_cities.py from
// GeoNames cities15000 (CC-BY 4.0). See tool/cities/README.md for the format.

import 'dart:convert';
import 'dart:io' show GZipCodec;
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

/// One populated place from the bundled GeoNames list.
class City {
  final String name;
  final String countryCode; // ISO 3166-1 alpha-2, e.g. "PK"
  final String countryName; // e.g. "Pakistan"
  final String state; // first-level division, e.g. "Sindh"; '' if unknown
  final double lat;
  final double lng;
  final String timeZone; // IANA id, e.g. "Asia/Karachi"
  final int population;

  const City({
    required this.name,
    required this.countryCode,
    required this.countryName,
    required this.state,
    required this.lat,
    required this.lng,
    required this.timeZone,
    this.population = 0,
  });

  /// "Karachi, Sindh, Pakistan" (state left out when empty).
  String get label => [name, if (state.isNotEmpty) state, countryName]
      .join(', ');

  Map<String, dynamic> toJson() => {
        'name': name,
        'cc': countryCode,
        'country': countryName,
        'state': state,
        'lat': lat,
        'lng': lng,
        'tz': timeZone,
        'pop': population,
      };

  factory City.fromJson(Map<String, dynamic> j) => City(
        name: j['name'] as String? ?? '',
        countryCode: j['cc'] as String? ?? '',
        countryName: j['country'] as String? ?? '',
        state: j['state'] as String? ?? '',
        lat: (j['lat'] as num?)?.toDouble() ?? 0,
        lng: (j['lng'] as num?)?.toDouble() ?? 0,
        timeZone: j['tz'] as String? ?? 'UTC',
        population: (j['pop'] as num?)?.toInt() ?? 0,
      );
}

class Country {
  final String code; // ISO alpha-2
  final String name;
  const Country(this.code, this.name);
}

/// The bundled city list (assets/data/cities.json.gz), loaded on demand.
class CityDb {
  CityDb._();
  static final CityDb instance = CityDb._();

  static const _asset = 'assets/data/cities.json.gz';

  List<City> _cities = const []; // biggest first
  List<String> _folded = const []; // folded names, parallel to _cities
  List<Country> _countries = const [];
  Map<String, List<String>> _states = const {};
  Future<void>? _loading;
  bool _loaded = false;

  bool get loaded => _loaded;

  /// Reads and parses the asset once; later calls return at once.
  Future<void> load() => _loading ??= _load().catchError((Object e) {
        _loading = null; // allow a retry
        throw e;
      });

  Future<void> _load() async {
    final bytes = await rootBundle.load(_asset);
    final raw = GZipCodec().decode(bytes.buffer
        .asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
    final data = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;

    final countries = [
      for (final c in data['countries'] as List)
        Country(c[0] as String, c[1] as String),
    ];
    final tz = (data['tz'] as List).cast<String>();
    final states = <String, List<String>>{
      for (final e in (data['states'] as Map<String, dynamic>).entries)
        e.key: (e.value as List).cast<String>(),
    };

    final cities = <City>[];
    for (final r in data['cities'] as List) {
      final row = r as List;
      final country = countries[row[1] as int];
      final si = row[2] as int;
      cities.add(City(
        name: row[0] as String,
        countryCode: country.code,
        countryName: country.name,
        state: si < 0 ? '' : states[country.code]![si],
        lat: (row[3] as num).toDouble(),
        lng: (row[4] as num).toDouble(),
        timeZone: tz[row[5] as int],
        population: row[6] as int,
      ));
    }
    cities.sort((a, b) => b.population.compareTo(a.population));

    _cities = cities;
    _folded = [for (final c in cities) _fold(c.name)];
    _countries = countries..sort((a, b) => a.name.compareTo(b.name));
    _states = {
      for (final e in states.entries)
        e.key: [...e.value]..sort(),
    };
    _loaded = true;
  }

  /// All countries, sorted by name. Requires [load].
  List<Country> get countries => List.unmodifiable(_countries);

  /// The states of one country, sorted by name.
  List<String> statesOf(String countryCode) =>
      List.unmodifiable(_states[countryCode] ?? const <String>[]);

  /// The cities of one state, biggest first.
  List<City> citiesOf(String countryCode, String state) => [
        for (final c in _cities)
          if (c.countryCode == countryCode && c.state == state) c,
      ];

  /// Case- and accent-insensitive prefix/substring search over city names,
  /// best matches (prefix, then population) first.
  List<City> search(String query, {String? countryCode, int limit = 50}) {
    final q = _fold(query.trim());
    if (q.isEmpty || limit <= 0) return const [];
    final prefix = <City>[];
    final inner = <City>[];
    // _cities is already population-desc, so each bucket stays in that order.
    for (var i = 0; i < _cities.length; i++) {
      final c = _cities[i];
      if (countryCode != null && c.countryCode != countryCode) continue;
      final f = _folded[i];
      if (f.startsWith(q)) {
        prefix.add(c);
        if (prefix.length >= limit) break;
      } else if (inner.length < limit && f.contains(q)) {
        inner.add(c);
      }
    }
    return [...prefix, ...inner].take(limit).toList();
  }

  /// The city closest to a GPS fix (used to name it and find its time zone).
  City nearest(double lat, double lng) {
    if (_cities.isEmpty) {
      throw StateError('CityDb.load() has not finished');
    }
    const rad = math.pi / 180;
    final lat1 = lat * rad;
    final cosLat1 = math.cos(lat1);
    var best = _cities.first;
    var bestD = double.infinity;
    for (final c in _cities) {
      // Haversine without the final asin/sqrt (monotonic in distance).
      final dLat = (c.lat - lat) * rad;
      final dLng = (c.lng - lng) * rad;
      final s1 = math.sin(dLat / 2);
      final s2 = math.sin(dLng / 2);
      final h = s1 * s1 + cosLat1 * math.cos(c.lat * rad) * s2 * s2;
      if (h < bestD) {
        bestD = h;
        best = c;
      }
    }
    return best;
  }

  static const _from = 'àáâãäåāăąçćĉċčďđèéêëēĕėęěĝğġģĥħìíîïĩīĭįıĵķĺļľŀł'
      'ñńņňŉòóôõöøōŏőŕŗřśŝşšșţťŧțùúûüũūŭůűųŵýÿŷźżžß';
  static const _to = 'aaaaaaaaacccccddeeeeeeeeegggghhiiiiiiiiijklllllnnnnn'
      'ooooooooorrrsssssttttuuuuuuuuuuwyyyzzzs';
  static final Map<int, int> _foldMap = {
    for (var i = 0; i < _from.length; i++)
      _from.codeUnitAt(i): _to.codeUnitAt(i),
  };

  /// Lower-cases and strips common Latin diacritics; drops apostrophes.
  static String _fold(String s) {
    final out = StringBuffer();
    for (final u in s.toLowerCase().codeUnits) {
      if (u == 0x27 || u == 0x2019 || u == 0x2bb) continue; // ' ’ ʻ
      if (u < 0x80) {
        out.writeCharCode(u);
      } else {
        out.writeCharCode(_foldMap[u] ?? u);
      }
    }
    return out.toString();
  }
}
