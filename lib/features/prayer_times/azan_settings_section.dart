import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import 'azan_service.dart';
import 'prayer_settings_screen.dart' show SettingsSection;
import 'prayer_store.dart';

/// The "Azan notifications" box on the Prayer Time Settings screen.
class AzanSettingsSection extends StatefulWidget {
  const AzanSettingsSection({super.key});

  @override
  State<AzanSettingsSection> createState() => _AzanSettingsSectionState();
}

class _AzanSettingsSectionState extends State<AzanSettingsSection>
    with WidgetsBindingObserver {
  final _svc = AzanService.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _svc.init(); // no-op if already started
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Back from the system "Alarms & reminders" screen.
    if (state == AppLifecycleState.resumed) _svc.recheckExact();
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)
        ?.showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _setEnabled(bool on) async {
    final granted = await _svc.setEnabled(on);
    if (on && !granted) {
      _snack(
        'Notifications are blocked. Allow them for Kanzul Iman in '
        'the phone\'s settings.',
      );
    } else if (on && PrayerStore.instance.city == null) {
      _snack('Choose a city first to get prayer time notifications.');
    }
  }

  Future<int?> _chooseMinutes(String title, List<int> choices, int selected) {
    return showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(title),
        children: [
          RadioGroup<int>(
            groupValue: selected,
            onChanged: (v) => Navigator.of(context).pop(v),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final m in choices)
                  RadioListTile<int>(value: m, title: Text(_minutesLabel(m))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _minutesLabel(int m) => m == 0 ? 'Off' : '$m minutes before';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_svc, PrayerStore.instance]),
      builder: (context, _) {
        final s = _svc.settings;
        final on = s.enabled;
        final noCity = PrayerStore.instance.city == null;
        return SettingsSection(
          title: 'AZAN NOTIFICATIONS',
          children: [
            SwitchListTile(
              title: const Text('Prayer time notifications'),
              subtitle: Text(
                noCity && on
                    ? 'Choose a city to start'
                    : 'A notification when each prayer time begins',
              ),
              value: on,
              onChanged: _setEnabled,
            ),
            if (on) ...[
              const Divider(height: 1),
              for (final slot in AzanSettings.prayerSlots)
                SwitchListTile(
                  dense: true,
                  title: Text(
                    '${slot.label}  ${slot.labelUr}',
                    style: const TextStyle(fontSize: 16),
                  ),
                  value: s.isOn(slot),
                  onChanged: (v) => _svc.update(s.withPrayer(slot, v)),
                ),
              const Divider(height: 1),
              ListTile(
                title: const Text('Reminder before prayer'),
                subtitle: Text(_minutesLabel(s.reminderMinutes)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final m = await _chooseMinutes(
                    'Reminder before prayer',
                    AzanSettings.reminderChoices,
                    s.reminderMinutes,
                  );
                  if (m != null) {
                    _svc.update(_svc.settings.copyWith(reminderMinutes: m));
                  }
                },
              ),
              const Divider(height: 1),
              ListTile(
                title: const Text('Sehri reminder'),
                subtitle: Text(
                  s.sehriMinutes == 0
                      ? 'Off'
                      : '${s.sehriMinutes} minutes before Sehri ends (Fajr)',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final m = await _chooseMinutes(
                    'Sehri reminder',
                    AzanSettings.sehriChoices,
                    s.sehriMinutes,
                  );
                  if (m != null) {
                    _svc.update(_svc.settings.copyWith(sehriMinutes: m));
                  }
                },
              ),
              SwitchListTile(
                title: const Text('Iftar notification'),
                subtitle: const Text('At Maghrib; useful in Ramadan'),
                value: s.iftar,
                onChanged: (v) => _svc.update(s.copyWith(iftar: v)),
              ),
              if (_svc.canScheduleExact == false) ...[
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.alarm, color: AppColors.primary),
                  title: const Text('Allow exact alarms'),
                  subtitle: const Text(
                    'Without this, notifications may come a few minutes late',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _svc.requestExactAlarms,
                ),
              ],
              const Divider(height: 1),
              ListTile(
                leading: const Icon(
                  Icons.notifications_active_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Send test notification'),
                onTap: () async {
                  await _svc.sendTest();
                  _snack('Test notification sent');
                },
              ),
            ],
          ],
        );
      },
    );
  }
}
