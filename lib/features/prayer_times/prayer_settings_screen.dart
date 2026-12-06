import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'azan_settings_section.dart';
import 'prayer_calc.dart';
import 'prayer_store.dart';

/// Calculation settings: method, Asr school, high-latitude rule, per-prayer
/// minute offsets and the Hijri date adjustment.
class PrayerSettingsScreen extends StatelessWidget {
  const PrayerSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = PrayerStore.instance;
    return FramedScaffold(
      title: 'Prayer Time Settings',
      showBanner: false,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final s = store.settings;
          void update(PrayerSettings n) => store.updateSettings(n);
          return ListView(
            padding: EdgeInsets.zero,
            children: [
              SettingsSection(title: 'CALCULATION', children: [
                ListTile(
                  title: const Text('Calculation method'),
                  subtitle: Text(s.method.label),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final m = await _choose<CalcMethodChoice>(context,
                        title: 'Calculation method',
                        values: CalcMethodChoice.values,
                        selected: s.method,
                        label: (m) => m.label);
                    if (m != null) update(s.copyWith(method: m));
                  },
                ),
                const Divider(height: 1),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                  child: Text('Asr time',
                      style: Theme.of(context).textTheme.titleMedium),
                ),
                RadioGroup<bool>(
                  groupValue: s.hanafiAsr,
                  onChanged: (v) => update(s.copyWith(hanafiAsr: v)),
                  child: const Column(children: [
                    RadioListTile<bool>(
                      value: true,
                      title: Text('Hanafi'),
                      subtitle: Text('Shadow twice an object\'s length'),
                    ),
                    RadioListTile<bool>(
                      value: false,
                      title: Text('Shafi\'i, Maliki, Hanbali'),
                      subtitle: Text('Shadow equal to an object\'s length'),
                    ),
                  ]),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('High-latitude rule'),
                  subtitle: Text(s.highLatitudeRule.label),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () async {
                    final r = await _choose<HighLatRule>(context,
                        title: 'High-latitude rule',
                        values: HighLatRule.values,
                        selected: s.highLatitudeRule,
                        label: (r) => r.label);
                    if (r != null) update(s.copyWith(highLatitudeRule: r));
                  },
                ),
              ]),
              const SizedBox(height: 12),
              SettingsSection(
                title: 'ADJUST TIMES (MINUTES)',
                children: [
                  for (final slot in PrayerSlot.values)
                    _Stepper(
                      label: '${slot.label}  ${slot.labelUr}',
                      value: s.offsetOf(slot),
                      min: -30,
                      max: 30,
                      signed: true,
                      onChanged: (v) => update(s.withOffset(slot, v)),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              SettingsSection(title: 'HIJRI DATE', children: [
                _Stepper(
                  label: 'Adjust days',
                  value: s.hijriAdjust,
                  min: -2,
                  max: 2,
                  signed: true,
                  onChanged: (v) => update(s.copyWith(hijriAdjust: v)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Text(
                    'Today: ${PrayerCalc.hijriString(DateTime.now(), adjust: s.hijriAdjust)}',
                    style: const TextStyle(
                        color: AppColors.primaryDark,
                        fontStyle: FontStyle.italic),
                  ),
                ),
              ]),
              // ───────────────────────────────────────────────────────────
              // PHASE 2 HOOK: "Azan notifications" settings section.
              // Replace _azanNotificationSection below with the real
              // section (it is already placed in the list here).
              // ───────────────────────────────────────────────────────────
              ..._azanNotificationSection(context),
              const SizedBox(height: 12),
              Center(
                child: TextButton.icon(
                  icon: const Icon(Icons.restart_alt),
                  label: const Text('Reset to defaults'),
                  onPressed: () => update(const PrayerSettings()),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// PHASE 2 HOOK: the Azan notification settings (azan_settings_section.dart).
  List<Widget> _azanNotificationSection(BuildContext context) =>
      const [SizedBox(height: 12), AzanSettingsSection()];

  static Future<T?> _choose<T>(BuildContext context,
      {required String title,
      required List<T> values,
      required T selected,
      required String Function(T) label}) {
    return showDialog<T>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(title),
        children: [
          RadioGroup<T>(
            groupValue: selected,
            onChanged: (v) => Navigator.of(context).pop(v),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final v in values)
                RadioListTile<T>(value: v, title: Text(label(v))),
            ]),
          ),
        ],
      ),
    );
  }
}

/// A titled white box of settings, used by the Prayer Times settings.
class SettingsSection extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const SettingsSection(
      {super.key, required this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(left: 2, bottom: 4),
        child: Text(title,
            style: const TextStyle(
                color: AppColors.primaryDark,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6)),
      ),
      Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(3),
          side: const BorderSide(color: AppColors.tileBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children),
      ),
    ]);
  }
}

class _Stepper extends StatelessWidget {
  final String label;
  final int value, min, max;
  final bool signed;
  final ValueChanged<int> onChanged;
  const _Stepper({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.signed = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 16, right: 4),
      child: Row(children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
        IconButton(
          tooltip: 'Less',
          icon: const Icon(Icons.remove_circle_outline),
          color: AppColors.primary,
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        SizedBox(
          width: 36,
          child: Text(signed && value > 0 ? '+$value' : '$value',
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        IconButton(
          tooltip: 'More',
          icon: const Icon(Icons.add_circle_outline),
          color: AppColors.primary,
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ]),
    );
  }
}
