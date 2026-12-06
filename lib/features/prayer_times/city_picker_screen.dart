import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'city_db.dart';
import 'prayer_store.dart';

/// Finds the user's city by GPS and saves it. Shows messages for a disabled
/// location service or a denied permission. Returns the saved city, or null.
///
/// The stored city keeps the exact GPS coordinates, with the name, state,
/// country and time zone of the nearest bundled city.
Future<City?> useMyLocation(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  void say(String msg, {SnackBarAction? action}) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(content: Text(msg), action: action));
  }

  try {
    if (!await Geolocator.isLocationServiceEnabled()) {
      say('Location is turned off.',
          action: SnackBarAction(
              label: 'SETTINGS', onPressed: Geolocator.openLocationSettings));
      return null;
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied) {
      say('Location permission denied. You can choose your city instead.');
      return null;
    }
    if (perm == LocationPermission.deniedForever) {
      say('Location permission is blocked. Allow it in the app settings.',
          action: SnackBarAction(
              label: 'SETTINGS', onPressed: Geolocator.openAppSettings));
      return null;
    }
    say('Finding your location…');
    final results = await Future.wait([
      Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 30),
        ),
      ),
      CityDb.instance.load(),
    ]);
    final pos = results[0] as Position;
    final near = CityDb.instance.nearest(pos.latitude, pos.longitude);
    final city = City(
      name: near.name,
      countryCode: near.countryCode,
      countryName: near.countryName,
      state: near.state,
      lat: pos.latitude,
      lng: pos.longitude,
      timeZone: near.timeZone,
      population: near.population,
    );
    await PrayerStore.instance.setCity(city);
    say('Location set: ${city.label}');
    return city;
  } catch (e) {
    say('Could not get your location. Please choose your city.');
    debugPrint('useMyLocation: $e');
    return null;
  }
}

/// Choose the city for prayer times: GPS, search, or browse
/// country → state → city. Pops with the chosen [City].
class CityPickerScreen extends StatefulWidget {
  const CityPickerScreen({super.key});

  @override
  State<CityPickerScreen> createState() => _CityPickerScreenState();
}

class _CityPickerScreenState extends State<CityPickerScreen> {
  late Future<void> _loading = CityDb.instance.load();
  final _query = TextEditingController();
  Country? _country;
  String? _state;
  bool _locating = false;

  @override
  void initState() {
    super.initState();
    _query.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _choose(City c) async {
    await PrayerStore.instance.setCity(c);
    if (mounted) Navigator.of(context).pop(c);
  }

  Future<void> _locate() async {
    setState(() => _locating = true);
    final c = await useMyLocation(context);
    if (!mounted) return;
    setState(() => _locating = false);
    if (c != null) Navigator.of(context).pop(c);
  }

  void _open({Country? country, String? state}) => setState(() {
        if (country != null) _country = country;
        _state = state;
        _query.clear();
      });

  /// Back goes up one level (city → state → country) before leaving.
  void _up() => setState(() {
        if (_state != null &&
            CityDb.instance.statesOf(_country!.code).length > 1) {
          _state = null;
        } else {
          _country = null;
          _state = null;
        }
        _query.clear();
      });

  String get _title => _state != null && _state!.isNotEmpty
      ? _state!
      : _country?.name ?? 'Choose city';

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: _country == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _up();
      },
      child: FramedScaffold(
        title: _title,
        showBanner: false,
        child: FutureBuilder<void>(
          future: _loading,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Text('Could not load the city list.',
                      style: TextStyle(color: AppColors.primaryDark)),
                  TextButton(
                    onPressed: () => setState(
                        () => _loading = CityDb.instance.load()),
                    child: const Text('RETRY'),
                  ),
                ]),
              );
            }
            return Column(children: [
              if (_country == null) ...[
                _LocateButton(busy: _locating, onTap: _locate),
                const SizedBox(height: 8),
              ],
              _SearchField(
                controller: _query,
                hint: _country == null
                    ? 'Search city or country'
                    : _state == null
                        ? 'Search in ${_country!.name}'
                        : 'Filter cities',
              ),
              const SizedBox(height: 8),
              Expanded(child: _list()),
            ]);
          },
        ),
      ),
    );
  }

  Widget _list() {
    final db = CityDb.instance;
    final q = _query.text.trim();
    final ql = q.toLowerCase();
    final rows = <Widget>[];

    Widget cityTile(City c) => BlueTile(
          title: c.name,
          subtitle: [if (c.state.isNotEmpty) c.state, c.countryName]
              .join(', '),
          onTap: () => _choose(c),
        );

    if (_country == null) {
      final countries = db.countries
          .where((c) => ql.isEmpty || c.name.toLowerCase().contains(ql))
          .toList();
      if (q.isNotEmpty) {
        rows.addAll(db.search(q, limit: 30).map(cityTile));
      }
      rows.addAll(countries.map((c) => BlueTile(
            title: c.name,
            subtitle: 'Country · ${c.code}',
            trailing: const Icon(Icons.chevron_right, color: Colors.white70),
            onTap: () {
              final states = db.statesOf(c.code);
              _open(
                  country: c,
                  state: states.length == 1 ? states.first : null);
            },
          )));
    } else if (_state == null) {
      final code = _country!.code;
      if (q.isNotEmpty) {
        rows.addAll(db.search(q, countryCode: code, limit: 30).map(cityTile));
      }
      rows.addAll(db
          .statesOf(code)
          .where((s) => ql.isEmpty || s.toLowerCase().contains(ql))
          .map((s) => BlueTile(
                title: s.isEmpty ? 'Other' : s,
                subtitle: _country!.name,
                trailing:
                    const Icon(Icons.chevron_right, color: Colors.white70),
                onTap: () => _open(state: s),
              )));
    } else {
      rows.addAll(db
          .citiesOf(_country!.code, _state!)
          .where((c) => ql.isEmpty || c.name.toLowerCase().contains(ql))
          .map(cityTile));
    }

    if (rows.isEmpty) {
      return const Center(
          child: Text('No matches',
              style: TextStyle(color: AppColors.primaryDark, fontSize: 16)));
    }
    return BlueList(
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i],
    );
  }
}

class _LocateButton extends StatelessWidget {
  final bool busy;
  final VoidCallback onTap;
  const _LocateButton({required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      elevation: 2,
      borderRadius: BorderRadius.circular(3),
      child: InkWell(
        onTap: busy ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          child: Row(children: [
            busy
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4, color: Colors.white))
                : const Icon(Icons.my_location, color: Colors.white),
            const SizedBox(width: 12),
            const Text('Use my location',
                style: TextStyle(color: Colors.white, fontSize: 16.5)),
          ]),
        ),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  const _SearchField({required this.controller, required this.hint});

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        hintText: hint,
        isDense: true,
        filled: true,
        fillColor: Colors.white,
        prefixIcon: const Icon(Icons.search),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Clear',
                icon: const Icon(Icons.clear),
                onPressed: controller.clear),
        border: const OutlineInputBorder(
          borderSide: BorderSide(color: AppColors.tileBorder),
        ),
      ),
    );
  }
}
