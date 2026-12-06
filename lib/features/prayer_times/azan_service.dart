// Azan notifications: schedules the plan from azan_settings.dart with
// flutter_local_notifications. Android only; elsewhere it is a no-op.
import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'azan_settings.dart';
import 'prayer_calc.dart';
import 'prayer_store.dart';

export 'azan_settings.dart';

/// Keeps the next [kAzanPlanDays] (30) days of prayer notifications
/// scheduled, plus a final "open the app" notice.
///
/// Call [init] once at app (module) start: it loads the settings, refills the
/// rolling 30-day window and reschedules whenever the city or the calculation
/// settings change. The plugin's boot receiver restores scheduled
/// notifications after a reboot.
class AzanService extends ChangeNotifier {
  AzanService._();
  static final AzanService instance = AzanService._();

  static const kSettingsKey = 'prayer.azan';

  // Channels. A channel's sound and importance are fixed once it is created
  // on the device, so a new sound needs a new channel id.
  static const _azanChannel = AndroidNotificationChannel(
    'azan',
    'Prayer times',
    description: 'A notification when each prayer time begins',
    importance: Importance.high,
    // Default notification sound. No azan recording is bundled (licensing).
    // To use one later: add android/app/src/main/res/raw/azan.mp3, keep it in
    // res/raw/azan_keep.xml, change the id above (e.g. 'azan_sound') and set
    //   sound: RawResourceAndroidNotificationSound('azan'),
    // here and in _details() below.
  );
  static const _reminderChannel = AndroidNotificationChannel(
    'prayer_reminders',
    'Prayer reminders',
    description: 'Reminders before prayer, Sehri and Iftar',
    importance: Importance.defaultImportance,
  );
  static const _icon = 'ic_stat_azan'; // res/drawable/ic_stat_azan.xml

  final _plugin = FlutterLocalNotificationsPlugin();
  AzanSettings _settings = const AzanSettings();
  SharedPreferences? _prefs;
  Future<void>? _initFuture;
  bool _ready = false; // plugin initialised (Android only)
  bool? _canExact;
  Timer? _debounce;
  Future<void> _queue = Future.value();

  AzanSettings get settings => _settings;

  /// Whether exact alarms are allowed; null if unknown (not Android, or not
  /// initialised yet). When false, notifications may come a few minutes late.
  bool? get canScheduleExact => _canExact;

  // dart:io's Platform, not defaultTargetPlatform: widget tests report
  // Android there but have no plugin.
  static bool get _isAndroid => !kIsWeb && Platform.isAndroid;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  /// Loads the settings, initialises the plugin and schedules the next
  /// 30 days. Safe to call more than once (later calls return the first
  /// call's future); never throws.
  Future<void> init() => _initFuture ??= _init();

  Future<void> _init() async {
    try {
      await _loadSettings();
      final store = PrayerStore.instance;
      if (store.city == null) await store.load();
      if (_isAndroid) {
        PrayerCalc.ensureTimeZones();
        await _plugin.initialize(
          settings: const InitializationSettings(
            android: AndroidInitializationSettings(_icon),
          ),
        );
        final a = _android;
        await a?.createNotificationChannel(_azanChannel);
        await a?.createNotificationChannel(_reminderChannel);
        _ready = true;
        // Only where scheduling is possible (keeps widget tests timer-free).
        store.addListener(_onPrayerChanged);
        await _refreshExact();
      }
      notifyListeners();
      await reschedule();
    } catch (e, st) {
      debugPrint('AzanService.init failed: $e\n$st');
    }
  }

  Future<void> _loadSettings() async {
    final p = _prefs = await SharedPreferences.getInstance();
    final s = p.getString(kSettingsKey);
    _settings = const AzanSettings();
    if (s == null) return;
    try {
      _settings = AzanSettings.fromJson(jsonDecode(s) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('AzanService: bad saved settings: $e');
    }
  }

  void _onPrayerChanged() {
    // The offset steppers change settings on every tap; wait for a pause.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), reschedule);
  }

  Future<void> _refreshExact() async {
    if (!_ready) return;
    try {
      _canExact = await _android?.canScheduleExactNotifications();
    } catch (_) {
      _canExact = null;
    }
  }

  /// Saves new settings and reschedules.
  Future<void> update(AzanSettings s) async {
    if (s == _settings) return;
    _settings = s;
    notifyListeners();
    final p = _prefs ??= await SharedPreferences.getInstance();
    await p.setString(kSettingsKey, jsonEncode(s.toJson()));
    await reschedule();
  }

  /// Turns the master switch on or off. Turning it on asks for the
  /// notification permission (Android 13+); returns false if it was refused
  /// (the setting is saved anyway, so it works once the user allows it).
  Future<bool> setEnabled(bool on) async {
    // Wait for init, or the permission prompt would be skipped (_ready false).
    final pending = _initFuture;
    if (pending != null) await pending;
    var granted = true;
    if (on && _ready) {
      try {
        granted = await _android?.requestNotificationsPermission() ?? true;
      } catch (e) {
        debugPrint('AzanService: permission request failed: $e');
      }
      await _refreshExact();
    }
    await update(_settings.copyWith(enabled: on));
    return granted;
  }

  /// Opens the system "Alarms & reminders" screen (Android 12+/14+).
  Future<void> requestExactAlarms() async {
    if (!_ready) return;
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (e) {
      debugPrint('AzanService: exact alarm request failed: $e');
    }
    await _refreshExact();
    notifyListeners();
    await reschedule();
  }

  /// Re-checks the exact-alarm permission (e.g. when the user returns from
  /// system settings) and reschedules if it changed.
  Future<void> recheckExact() async {
    final before = _canExact;
    await _refreshExact();
    if (before != _canExact) {
      notifyListeners();
      await reschedule();
    }
  }

  /// Cancels everything and schedules the next 30 days. Calls are queued so
  /// two reschedules never interleave; the queue never holds an error, so
  /// one failure does not block later reschedules. Never throws.
  Future<void> reschedule() {
    final next = _queue.then((_) => _reschedule()).catchError((
      Object e,
      StackTrace st,
    ) {
      debugPrint('AzanService.reschedule failed: $e\n$st');
    });
    return _queue = next;
  }

  Future<void> _reschedule() async {
    if (!_ready) return;
    try {
      final store = PrayerStore.instance;
      final plan = planAzanNotifications(
        city: store.city,
        prayer: store.settings,
        azan: _settings,
        now: DateTime.now().add(const Duration(seconds: 5)),
      );
      await _plugin.cancelAll();
      final mode = _canExact == true
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
      var ok = 0;
      for (final n in plan) {
        try {
          // In UTC: the plugin hands Android a local time plus a zone name,
          // and older phones may not know newer zone ids (or have outdated
          // DST rules). The instant is the same.
          await _plugin.zonedSchedule(
            id: n.id,
            scheduledDate: tz.TZDateTime.from(n.time, tz.UTC),
            title: n.title,
            body: n.body,
            notificationDetails: _details(n.kind),
            androidScheduleMode: mode,
          );
          ok++;
        } catch (e) {
          debugPrint('AzanService: could not schedule ${n.id}: $e');
        }
      }
      debugPrint(
        'AzanService: scheduled $ok of ${plan.length} notifications '
        '(${mode.name})',
      );
    } catch (e, st) {
      debugPrint('AzanService.reschedule failed: $e\n$st');
    }
  }

  static NotificationDetails _details(AzanKind kind) {
    final ch =
        kind == AzanKind.reminder ||
            kind == AzanKind.sehri ||
            kind == AzanKind.notice
        ? _reminderChannel
        : _azanChannel;
    final high = ch.importance == Importance.high;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        ch.id,
        ch.name,
        channelDescription: ch.description,
        importance: ch.importance,
        priority: high ? Priority.high : Priority.defaultPriority,
        icon: _icon,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
        // sound: RawResourceAndroidNotificationSound('azan'), // see above
      ),
    );
  }

  /// Shows a notification now, describing the next prayer.
  Future<void> sendTest() async {
    if (!_ready) return;
    final city = PrayerStore.instance.city;
    var title = 'Azan notifications are working';
    var body = 'Choose a city to get prayer time notifications';
    try {
      if (city != null) {
        try {
          final now = PrayerCalc.nowIn(city);
          final today = PrayerCalc.forDay(
            city,
            DateTime(now.year, now.month, now.day),
            PrayerStore.instance.settings,
          );
          final next = today.next(now, includeSunrise: false);
          title = '${next.slot.label} · ${formatClock(next.time)}';
          body =
              'Test: this is how the ${next.slot.label} notification will '
              'look (${city.name})';
        } catch (_) {
          body = 'Prayer times cannot be calculated for ${city.name} today';
        }
      }
      await _plugin.show(
        id: kTestNotificationId,
        title: title,
        body: body,
        notificationDetails: _details(AzanKind.azan),
      );
    } catch (e) {
      debugPrint('AzanService.sendTest failed: $e');
    }
  }
}
