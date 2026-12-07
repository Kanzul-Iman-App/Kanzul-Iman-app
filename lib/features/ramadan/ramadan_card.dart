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

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Ticks once a second only while the card is shown.
  void _setTicking(bool on) {
    if (on && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!on && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: prayer,
      builder: (context, _) {
        final card = _card(context);
        _setTicking(card != null);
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
    final line =
        'Sehri ends ${clockText(context, t.today.sehriEnds)} · '
        'Iftar ${clockText(context, t.today.iftar)} · ${t.countdown(now)}';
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
