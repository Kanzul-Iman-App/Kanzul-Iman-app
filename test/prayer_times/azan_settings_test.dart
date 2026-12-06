import 'package:flutter_test/flutter_test.dart';
import 'package:holy_quran/features/prayer_times/azan_settings.dart';
import 'package:holy_quran/features/prayer_times/city_db.dart';
import 'package:holy_quran/features/prayer_times/prayer_calc.dart';

const karachi = City(
  name: 'Karachi',
  countryCode: 'PK',
  countryName: 'Pakistan',
  state: 'Sindh',
  lat: 24.8608,
  lng: 67.0104,
  timeZone: 'Asia/Karachi',
);

const on = AzanSettings(enabled: true);

void main() {
  // 1 June 2026, 00:30 in Karachi (UTC+5) = 31 May 19:30 UTC.
  final midnight = DateTime.utc(2026, 5, 31, 19, 30);

  // The full plan, including the final keep-alive notice.
  List<PlannedNotification> full(AzanSettings a, {DateTime? now}) =>
      planAzanNotifications(
        city: karachi,
        prayer: const PrayerSettings(),
        azan: a,
        now: now ?? midnight,
      );

  // The prayer-related notifications only (no keep-alive notice).
  List<PlannedNotification> plan(AzanSettings a, {DateTime? now}) => [
    for (final n in full(a, now: now))
      if (n.kind != AzanKind.notice) n,
  ];

  const days = kAzanPlanDays;

  group('AzanSettings', () {
    test('defaults: off, all five prayers on, extras off', () {
      const d = AzanSettings();
      expect(d.enabled, isFalse);
      expect(d.prayers, AzanSettings.prayerSlots.toSet());
      expect(d.prayers.contains(PrayerSlot.sunrise), isFalse);
      expect(d.reminderMinutes, 0);
      expect(d.sehriMinutes, 0);
      expect(d.iftar, isFalse);
      expect(AzanSettings.fromJson(const {}), d);
    });

    test('json round trip', () {
      final s = const AzanSettings(
        enabled: true,
        reminderMinutes: 10,
        sehriMinutes: 30,
        iftar: true,
      ).withPrayer(PrayerSlot.asr, false);
      final back = AzanSettings.fromJson(s.toJson());
      expect(back, s);
      expect(back.isOn(PrayerSlot.asr), isFalse);
      expect(back.hashCode, s.hashCode);
    });

    test('bad values fall back', () {
      final s = AzanSettings.fromJson(const {
        'enabled': 'yes',
        'prayers': ['fajr', 'sunrise', 'nonsense'],
        'reminder': 7,
        'sehri': 'x',
      });
      expect(s.enabled, isFalse);
      expect(s.prayers, {PrayerSlot.fajr});
      expect(s.reminderMinutes, 0);
      expect(s.sehriMinutes, 0);
    });
  });

  group('planAzanNotifications', () {
    test('master off or no city: nothing', () {
      expect(plan(const AzanSettings()), isEmpty);
      expect(
        planAzanNotifications(
          city: null,
          prayer: const PrayerSettings(),
          azan: on,
          now: midnight,
        ),
        isEmpty,
      );
    });

    test('five per day for 30 days, at the prayer times', () {
      expect(days, 30);
      final p = plan(on);
      expect(p, hasLength(5 * days));
      final day0 = PrayerCalc.forDay(
        karachi,
        DateTime(2026, 6, 1),
        const PrayerSettings(),
      );
      expect(p.first.time, day0.fajr);
      expect(p.first.title, 'Fajr · ${formatClock(day0.fajr)}');
      expect(p.first.body, "It's time for Fajr prayer (Karachi)");
      expect(p.first.time.location.name, 'Asia/Karachi');
      final lastDay = PrayerCalc.forDay(
        karachi,
        DateTime(2026, 6, days), // 30 June
        const PrayerSettings(),
      );
      expect(p.last.time, lastDay.isha);
      // Nothing beyond the 30-day window.
      expect(
        p.every(
          (n) => n.time.isBefore(lastDay.isha.add(const Duration(seconds: 1))),
        ),
        isTrue,
      );
      // At most 12 a day stays below Android's 500-alarm limit.
      final most = full(
        on.copyWith(reminderMinutes: 5, sehriMinutes: 15, iftar: true),
      );
      expect(most.length, lessThan(500));
    });

    test('per-prayer toggles', () {
      final p = plan(
        on.withPrayer(PrayerSlot.asr, false).withPrayer(PrayerSlot.isha, false),
      );
      expect(p, hasLength(3 * days));
      expect(p.any((n) => n.title.startsWith('Asr')), isFalse);
      expect(p.any((n) => n.title.startsWith('Isha')), isFalse);
    });

    test('reminders, sehri and iftar', () {
      final p = plan(
        on.copyWith(reminderMinutes: 10, sehriMinutes: 30, iftar: true),
      );
      final day0 = PrayerCalc.forDay(
        karachi,
        DateTime(2026, 6, 1),
        const PrayerSettings(),
      );
      final asrRem = p.firstWhere((n) => n.title == 'Asr in 10 minutes');
      expect(asrRem.time, day0.asr.subtract(const Duration(minutes: 10)));
      expect(asrRem.kind, AzanKind.reminder);
      final sehri = p.firstWhere((n) => n.kind == AzanKind.sehri);
      expect(sehri.time, day0.fajr.subtract(const Duration(minutes: 30)));
      // Iftar is merged into Maghrib's notification.
      expect(p.where((n) => n.kind == AzanKind.iftar), isEmpty);
      expect(
        p.where((n) => n.title.startsWith('Iftar · Maghrib')),
        hasLength(days),
      );
      expect(p, hasLength(days * (5 + 5 + 1)));

      // With Maghrib off, Iftar gets its own notification.
      final q = plan(
        on.withPrayer(PrayerSlot.maghrib, false).copyWith(iftar: true),
      );
      final iftars = q.where((n) => n.kind == AzanKind.iftar).toList();
      expect(iftars, hasLength(days));
      expect(iftars.first.time, day0.maghrib);
    });

    test('ids are unique and stable', () {
      final all = full(
        on
            .copyWith(reminderMinutes: 5, sehriMinutes: 15, iftar: true)
            .withPrayer(PrayerSlot.maghrib, false),
      );
      final ids = all.map((n) => n.id).toSet();
      expect(ids.length, all.length);
      expect(ids.contains(kTestNotificationId), isFalse);
      expect(kKeepAliveNotificationId, isNot(kTestNotificationId));
      final p = [
        for (final n in all)
          if (n.kind != AzanKind.notice) n,
      ];
      // Planned ids stay below both special ids.
      expect(
        p.every((n) => n.id >= 0 && n.id < days * kIdsPerDay),
        isTrue,
      );
      expect(days * kIdsPerDay, lessThanOrEqualTo(kKeepAliveNotificationId));
      expect(p.first.id, 0 * kIdsPerDay + kSehriSlot);
      expect(p.firstWhere((n) => n.title.startsWith('Fajr ·')).id, 0);
      expect(p.last.id, (days - 1) * kIdsPerDay + 4); // last day's Isha
      // Sorted by time.
      for (var i = 1; i < p.length; i++) {
        expect(p[i].time.isBefore(p[i - 1].time), isFalse);
      }
    });

    test('past times are skipped', () {
      final day0 = PrayerCalc.forDay(
        karachi,
        DateTime(2026, 6, 1),
        const PrayerSettings(),
      );
      // Just after today's Asr: Fajr, Zuhr and Asr of today are gone.
      final p = plan(on, now: day0.asr.add(const Duration(minutes: 1)));
      expect(p, hasLength(5 * days - 3));
      expect(p.first.title, startsWith('Maghrib'));
      expect(p.first.id, 3);
      expect(p.every((n) => n.time.isAfter(day0.asr)), isTrue);
    });

    test('final keep-alive notice after the last day', () {
      final all = full(on);
      final notices = all.where((n) => n.kind == AzanKind.notice).toList();
      expect(notices, hasLength(1));
      final n = notices.single;
      expect(identical(all.last, n), isTrue);
      expect(n.id, kKeepAliveNotificationId);
      expect(
        n.body,
        'Open Kanzul Iman to keep prayer notifications coming',
      );
      // 1 July 2026, 10:00 in Karachi: the day after the 30th day.
      expect(n.time.location.name, 'Asia/Karachi');
      expect([n.time.year, n.time.month, n.time.day], [2026, 7, 1]);
      expect(n.time.hour, kKeepAliveHour);
      expect(n.time.isAfter(all[all.length - 2].time), isTrue);
      // None when nothing else is planned.
      expect(full(const AzanSettings()), isEmpty);
      expect(full(on.copyWith(prayers: const {})), isEmpty);
    });

    test('a shorter window still ends with the notice', () {
      final p = planAzanNotifications(
        city: karachi,
        prayer: const PrayerSettings(),
        azan: on,
        now: midnight,
        days: 7,
      );
      expect(p, hasLength(36));
      expect(p.last.kind, AzanKind.notice);
      expect([p.last.time.month, p.last.time.day], [6, 8]);
    });
  });
}
