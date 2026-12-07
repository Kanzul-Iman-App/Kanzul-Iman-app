import 'dart:async';

import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import '../prayer_times/prayer_store.dart';
import '../prayer_times/prayer_times_screen.dart' show clockText;
import 'ramadan_calc.dart';
import 'ramadan_screen.dart';

/// Compact Sehri / Iftar card for the dashboard. Shown only in Ramadan (or
/// the last 3 days of Sha'ban) when a city is set; otherwise it takes no
/// space at all.
class RamadanDashboardCard extends StatefulWidget {
  const RamadanDashboardCard({super.key});

  @override
  State<RamadanDashboardCard> createState() => _RamadanDashboardCardState();
}

class _RamadanDashboardCardState extends State<RamadanDashboardCard> {
  final prayer = PrayerStore.instance;
  Timer? _ticker;

  /// While the card is hidden: wakes the card at the next local midnight, so
  /// it appears when Ramadan draws near without restarting the app.
  Timer? _midnight;

  @override
  void dispose() {
    _ticker?.cancel();
    _midnight?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  /// Ticks once a second only while the card is shown and its route is
  /// visible ([TickerMode] is off under a covering route).
  void _setTicking(bool on) {
    if (on && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _refresh());
    } else if (!on && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  /// Arms (or drops) the midnight wake-up while the card is hidden.
  void _setMidnight(bool on) {
    _midnight?.cancel();
    _midnight = null;
    final city = prayer.city;
    if (!on || city == null) return;
    final now = RamadanClock.nowIn(city);
    final wait = nextMidnight(now).difference(now) + const Duration(seconds: 1);
    _midnight = Timer(wait, () {
      _midnight = null;
      _refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final visible = TickerMode.valuesOf(context).enabled;
    return ListenableBuilder(
      listenable: prayer,
      builder: (context, _) {
        final card = _card(context);
        _setTicking(card != null && visible);
        _setMidnight(card == null);
        return card ?? const SizedBox.shrink();
      },
    );
  }

  Widget? _card(BuildContext context) {
    final city = prayer.city;
    if (city == null) return null;
    final now = RamadanClock.nowIn(city);
    final info = RamadanInfo.of(
      DateTime(now.year, now.month, now.day),
      adjust: prayer.settings.hijriAdjust,
    );
    if (info == null || !info.showDashboardCard) return null;
    final FastTimes t;
    try {
      t = FastTimes.compute(city, prayer.settings, now);
    } catch (_) {
      return null;
    }
    final title = info.isRamadan
        ? 'Ramadan day ${info.day}'
        : info.daysUntil == 1
        ? 'Ramadan begins tomorrow'
        : 'Ramadan begins in ${info.daysUntil} days';
    final countdown = cardCountdown(info, t, now);
    final line =
        'Sehri ends ${clockText(context, t.today.sehriEnds)} · '
        'Iftar ${clockText(context, t.today.iftar)}'
        '${countdown == null ? '' : ' · $countdown'}';
    return Padding(
      key: const ValueKey('ramadan-card'),
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.primaryDark,
        elevation: 2,
        shadowColor: Colors.black54,
        borderRadius: BorderRadius.circular(3),
        child: InkWell(
          borderRadius: BorderRadius.circular(3),
          splashColor: Colors.white24,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const RamadanScreen()),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                const Icon(
                  Icons.nightlight_round,
                  color: Colors.white,
                  size: 28,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        line,
                        key: const ValueKey('ramadan-card-line'),
                        style: const TextStyle(
                          color: AppColors.subtitle,
                          fontSize: 13,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
