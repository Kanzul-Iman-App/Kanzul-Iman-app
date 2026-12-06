// Azan notification settings and the pure "what to schedule" planner.
// Pure Dart (no Flutter, no plugin), so it is unit-tested without a device;
// AzanService turns the plan into platform calls.
import 'package:timezone/timezone.dart' as tz;

import 'city_db.dart';
import 'prayer_calc.dart';

/// The user's azan notification choices. Immutable; saved by AzanService
/// under the shared_preferences key `prayer.azan`.
class AzanSettings {
  /// Master switch. Off until the user turns it on (that is when the
  /// notification permission is asked for).
  final bool enabled;

  /// Prayers that get a notification at their time (never sunrise).
  final Set<PrayerSlot> prayers;

  /// A reminder this many minutes before each enabled prayer; 0 = off.
  final int reminderMinutes;

  /// A Sehri reminder this many minutes before Fajr (end of sehri); 0 = off.
  final int sehriMinutes;

  /// A notification at Iftar (Maghrib).
  final bool iftar;

  static const prayerSlots = [
    PrayerSlot.fajr,
    PrayerSlot.dhuhr,
    PrayerSlot.asr,
    PrayerSlot.maghrib,
    PrayerSlot.isha,
  ];
  static const reminderChoices = [0, 5, 10, 15, 30];
  static const sehriChoices = [0, 15, 30, 45, 60];

  const AzanSettings({
    this.enabled = false,
    this.prayers = const {
      PrayerSlot.fajr,
      PrayerSlot.dhuhr,
      PrayerSlot.asr,
      PrayerSlot.maghrib,
      PrayerSlot.isha,
    },
    this.reminderMinutes = 0,
    this.sehriMinutes = 0,
    this.iftar = false,
  });

  bool isOn(PrayerSlot s) => prayers.contains(s);

  AzanSettings copyWith({
    bool? enabled,
    Set<PrayerSlot>? prayers,
    int? reminderMinutes,
    int? sehriMinutes,
    bool? iftar,
  }) => AzanSettings(
    enabled: enabled ?? this.enabled,
    prayers: prayers ?? this.prayers,
    reminderMinutes: reminderMinutes ?? this.reminderMinutes,
    sehriMinutes: sehriMinutes ?? this.sehriMinutes,
    iftar: iftar ?? this.iftar,
  );

  /// A copy with one prayer switched on or off.
  AzanSettings withPrayer(PrayerSlot s, bool on) =>
      copyWith(prayers: on ? {...prayers, s} : ({...prayers}..remove(s)));

  Map<String, dynamic> toJson() => {
    'enabled': enabled,
    'prayers': [
      for (final s in prayerSlots)
        if (prayers.contains(s)) s.name,
    ],
    'reminder': reminderMinutes,
    'sehri': sehriMinutes,
    'iftar': iftar,
  };

  factory AzanSettings.fromJson(Map<String, dynamic> j) {
    const d = AzanSettings();
    int choice(Object? v, List<int> choices) =>
        v is num && choices.contains(v.toInt()) ? v.toInt() : 0;
    final p = j['prayers'];
    return AzanSettings(
      enabled: j['enabled'] is bool ? j['enabled'] as bool : d.enabled,
      prayers: p is List
          ? {
              for (final s in prayerSlots)
                if (p.contains(s.name)) s,
            }
          : d.prayers,
      reminderMinutes: choice(j['reminder'], reminderChoices),
      sehriMinutes: choice(j['sehri'], sehriChoices),
      iftar: j['iftar'] is bool ? j['iftar'] as bool : d.iftar,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AzanSettings &&
      other.enabled == enabled &&
      other.reminderMinutes == reminderMinutes &&
      other.sehriMinutes == sehriMinutes &&
      other.iftar == iftar &&
      other.prayers.length == prayers.length &&
      other.prayers.containsAll(prayers);

  @override
  int get hashCode => Object.hash(
    enabled,
    reminderMinutes,
    sehriMinutes,
    iftar,
    Object.hashAll(prayerSlots.where(prayers.contains)),
  );
}

/// What a notification is for; reminders go to a quieter channel.
/// [notice] is the "open the app" reminder after the last scheduled day.
enum AzanKind { azan, reminder, sehri, iftar, notice }

/// One notification to schedule.
class PlannedNotification {
  final int id;

  /// An absolute instant, in the city's time zone.
  final tz.TZDateTime time;
  final String title;
  final String body;
  final AzanKind kind;
  const PlannedNotification(
    this.id,
    this.time,
    this.title,
    this.body,
    this.kind,
  );

  @override
  String toString() => 'PlannedNotification($id, $time, $title, $body)';
}

/// Days scheduled ahead. At most 12 notifications a day, so at most 360
/// alarms (+1 notice), well below Android's limit of 500 per app.
const kAzanPlanDays = 30;

/// Ids: [kIdsPerDay] per day, so day d uses d*20 .. d*20+19 (at most 599 for
/// [kAzanPlanDays] days).
/// Slot 0–4: the five prayers (Fajr..Isha); 5–9: the reminders before them;
/// 10: Sehri; 11: Iftar (only when Maghrib's own notification is off,
/// otherwise Iftar is merged into it).
const kIdsPerDay = 20;
const kSehriSlot = 10;
const kIftarSlot = 11;

/// The id of the "Send test notification" one (outside the schedule's range).
const kTestNotificationId = 9999;

/// The id of the "open the app to keep notifications coming" notice, shown
/// after the last scheduled day (outside the schedule's range).
const kKeepAliveNotificationId = 9998;

/// Local hour of the keep-alive notice, on the day after the last one.
const kKeepAliveHour = 10;

/// Everything to schedule for [days] days starting with today at the city,
/// skipping times not after [now], plus one [AzanKind.notice] at
/// [kKeepAliveHour] on the day after the last day, asking the user to open
/// the app (which refills the window). A day whose times cannot be
/// calculated is skipped. Empty when there is no city or the master switch
/// is off.
List<PlannedNotification> planAzanNotifications({
  required City? city,
  required PrayerSettings prayer,
  required AzanSettings azan,
  required DateTime now,
  int days = kAzanPlanDays,
}) {
  assert(days * kIdsPerDay <= kKeepAliveNotificationId);
  if (city == null || !azan.enabled) return const [];
  final loc = PrayerCalc.locationOf(city);
  final nowAt = tz.TZDateTime.from(now, loc);
  final out = <PlannedNotification>[];

  void add(
    int day,
    int slot,
    tz.TZDateTime t,
    String title,
    String body,
    AzanKind kind,
  ) {
    if (!t.isAfter(nowAt)) return;
    out.add(PlannedNotification(day * kIdsPerDay + slot, t, title, body, kind));
  }

  final place = city.name;
  for (var d = 0; d < days; d++) {
    final DayTimes dt;
    try {
      dt = PrayerCalc.forDay(
        city,
        DateTime(nowAt.year, nowAt.month, nowAt.day + d),
        prayer,
      );
    } catch (_) {
      continue; // e.g. no Fajr/Isha this far north: skip the day
    }
    for (var i = 0; i < AzanSettings.prayerSlots.length; i++) {
      final slot = AzanSettings.prayerSlots[i];
      if (!azan.isOn(slot)) continue;
      final t = dt.timeOf(slot);
      final clock = formatClock(t);
      final iftarToo = slot == PrayerSlot.maghrib && azan.iftar;
      add(
        d,
        i,
        t,
        iftarToo ? 'Iftar · Maghrib · $clock' : '${slot.label} · $clock',
        iftarToo
            ? "It's time for Iftar and Maghrib prayer ($place)"
            : "It's time for ${slot.label} prayer ($place)",
        AzanKind.azan,
      );
      if (azan.reminderMinutes > 0) {
        final m = azan.reminderMinutes;
        add(
          d,
          5 + i,
          t.subtract(Duration(minutes: m)),
          '${slot.label} in $m minutes',
          '${slot.label} is at $clock ($place)',
          AzanKind.reminder,
        );
      }
    }
    if (azan.sehriMinutes > 0) {
      final m = azan.sehriMinutes;
      add(
        d,
        kSehriSlot,
        dt.sehriEnds.subtract(Duration(minutes: m)),
        'Sehri ends in $m minutes',
        'Sehri ends at ${formatClock(dt.sehriEnds)} ($place)',
        AzanKind.sehri,
      );
    }
    if (azan.iftar && !azan.isOn(PrayerSlot.maghrib)) {
      add(
        d,
        kIftarSlot,
        dt.iftar,
        'Iftar · ${formatClock(dt.iftar)}',
        "It's time for Iftar ($place)",
        AzanKind.iftar,
      );
    }
  }
  out.sort((a, b) => a.time.compareTo(b.time));
  if (out.isNotEmpty) {
    var notice = tz.TZDateTime(
      loc,
      nowAt.year,
      nowAt.month,
      nowAt.day + days,
      kKeepAliveHour,
    );
    if (!notice.isAfter(out.last.time)) {
      notice = out.last.time.add(const Duration(hours: 1));
    }
    out.add(
      PlannedNotification(
        kKeepAliveNotificationId,
        notice,
        'Prayer notifications paused',
        'Open Kanzul Iman to keep prayer notifications coming',
        AzanKind.notice,
      ),
    );
  }
  return out;
}
