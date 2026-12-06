import 'dart:async';

import 'azan_service.dart';
import 'prayer_store.dart';
import 'prayer_widget_service.dart';

/// Start-up for the Prayer Times module (awaited once at app start): loads
/// the saved city and settings, then starts the azan scheduler and the
/// home-screen widget updater in the background, so plugin start-up never
/// holds up the splash screen. Neither service throws.
Future<void> initPrayerModule() async {
  await PrayerStore.instance.load();
  unawaited(AzanService.instance.init());
  unawaited(PrayerWidgetService.instance.init());
}
