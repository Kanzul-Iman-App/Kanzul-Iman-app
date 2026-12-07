/// Islamic days and nights of the year, by Hijri month and day (pure Dart).
///
/// An Islamic day begins at Maghrib, so a "night" event such as Shab-e-Barat
/// starts on the evening before its Gregorian day; [IslamicEvent.nightBefore]
/// marks those.
library;

enum EventImportance {
  /// Eids, Ramadan, the great nights: coloured in the calendar.
  major,

  /// Other well-known days, such as the Urs of the saints.
  normal,

  /// Recurring markers, such as Ayyam-ul-Bid.
  minor,
}

class IslamicEvent {
  /// Hijri month 1..12, or null for an event in every month.
  final int? month;
  final int day;
  final String title;
  final String description;
  final EventImportance importance;

  /// The observance begins at Maghrib on the previous evening.
  final bool nightBefore;

  /// Months a monthly event ([month] null) is left out of.
  final Set<int> exceptMonths;

  const IslamicEvent({
    required this.month,
    required this.day,
    required this.title,
    required this.description,
    this.importance = EventImportance.normal,
    this.nightBefore = false,
    this.exceptMonths = const {},
  });

  bool get isMajor => importance == EventImportance.major;
  bool get isMinor => importance == EventImportance.minor;
  bool get recurringMonthly => month == null;

  bool occursOn(int hMonth, int hDay) =>
      day == hDay &&
      (month == null ? !exceptMonths.contains(hMonth) : month == hMonth);

  @override
  String toString() => 'IslamicEvent($day/${month ?? '*'} $title)';
}

const _maghribNote = 'Islamic days begin at Maghrib, so this night begins '
    'at Maghrib on the previous evening.';

const _bidNote = 'The "white days" (13th, 14th and 15th): fasting on them '
    'is a recommended Sunnah.';

const List<IslamicEvent> kIslamicEvents = [
  // Muharram
  IslamicEvent(
    month: 1,
    day: 1,
    title: 'Islamic New Year',
    description: 'The first day of Muharram begins the new Hijri year, counted '
        'from the Hijrah of the Holy Prophet ﷺ from Makkah to Madinah.',
    importance: EventImportance.major,
  ),
  IslamicEvent(
    month: 1,
    day: 10,
    title: 'Ashura',
    description: 'Day of Ashura, remembering the martyrdom of Imam Husain '
        'and the people of Karbala. Fasting is recommended on the 9th and '
        '10th (or the 10th and 11th). Night worship begins at Maghrib on '
        'the 9th.',
    importance: EventImportance.major,
  ),
  // Safar
  IslamicEvent(
    month: 2,
    day: 25,
    title: 'Urs-e-Ala Hazrat',
    description: 'Urs of Ala Hazrat Imam Ahmad Raza Khan (passed away on '
        '25 Safar 1340 AH), the translator of Kanzul Iman.',
  ),
  // Rabi-ul-Awwal
  IslamicEvent(
    month: 3,
    day: 12,
    title: 'Eid Milad-un-Nabi ﷺ',
    description: 'The blessed birth of the Holy Prophet Muhammad ﷺ. '
        'Celebrated with Mehfil-e-Milad, Durood and Naat; the night of the '
        '12th begins at Maghrib on the 11th.',
    importance: EventImportance.major,
    nightBefore: true,
  ),
  // Rabi-ul-Akhir
  IslamicEvent(
    month: 4,
    day: 11,
    title: 'Gyarhwin Sharif',
    description: 'Urs of Ghaus-e-Azam Shaikh Abdul Qadir Jilani, observed '
        'with Fatiha and Niyaz.',
  ),
  // Rajab
  IslamicEvent(
    month: 7,
    day: 6,
    title: 'Urs of Khwaja Gharib Nawaz',
    description: 'Urs of Khwaja Moinuddin Chishti Ajmeri, Gharib Nawaz '
        '(Chhati Sharif), observed at Ajmer Sharif.',
  ),
  IslamicEvent(
    month: 7,
    day: 27,
    title: 'Shab-e-Meraj',
    description: 'The night of the Isra and Meraj of the Holy Prophet ﷺ. '
        'The 27th night begins at Maghrib on the 26th of Rajab.',
    importance: EventImportance.major,
    nightBefore: true,
  ),
  // Sha'ban
  IslamicEvent(
    month: 8,
    day: 15,
    title: 'Shab-e-Barat',
    description: 'The night of forgiveness, between the 14th and 15th of '
        'Sha\'ban: it begins at Maghrib on the 14th. Fasting on the 15th is '
        'recommended.',
    importance: EventImportance.major,
    nightBefore: true,
  ),
  // Ramadan
  IslamicEvent(
    month: 9,
    day: 1,
    title: 'Ramadan begins',
    description: 'The first fast of Ramadan. Taraweeh begins the night '
        'before, at Isha on the evening the moon is sighted.',
    importance: EventImportance.major,
    nightBefore: true,
  ),
  IslamicEvent(
    month: 9,
    day: 17,
    title: 'Ghazwa-e-Badr',
    description: 'Anniversary of the Battle of Badr (17 Ramadan 2 AH), the '
        'first great victory of Islam.',
  ),
  IslamicEvent(
    month: 9,
    day: 21,
    title: '21st night of Ramadan',
    description: 'An odd night of the last ten nights; seek Laylat-ul-Qadr. '
        '$_maghribNote',
    nightBefore: true,
  ),
  IslamicEvent(
    month: 9,
    day: 23,
    title: '23rd night of Ramadan',
    description: 'An odd night of the last ten nights; seek Laylat-ul-Qadr. '
        '$_maghribNote',
    nightBefore: true,
  ),
  IslamicEvent(
    month: 9,
    day: 25,
    title: '25th night of Ramadan',
    description: 'An odd night of the last ten nights; seek Laylat-ul-Qadr. '
        '$_maghribNote',
    nightBefore: true,
  ),
  IslamicEvent(
    month: 9,
    day: 27,
    title: 'Laylat-ul-Qadr (27th night)',
    description: 'The 27th night, the most likely Night of Power, better '
        'than a thousand months. It begins at Maghrib on the 26th of '
        'Ramadan.',
    importance: EventImportance.major,
    nightBefore: true,
  ),
  IslamicEvent(
    month: 9,
    day: 29,
    title: '29th night of Ramadan',
    description: 'An odd night of the last ten nights; seek Laylat-ul-Qadr. '
        '$_maghribNote',
    nightBefore: true,
  ),
  // Shawwal
  IslamicEvent(
    month: 10,
    day: 1,
    title: 'Eid-ul-Fitr',
    description: 'Eid after Ramadan. Give Sadaqat-ul-Fitr before the Eid '
        'prayer. Fasting is not allowed on this day.',
    importance: EventImportance.major,
  ),
  // Dhul-Hijjah
  IslamicEvent(
    month: 12,
    day: 8,
    title: 'Hajj begins (Yawm-ut-Tarwiyah)',
    description: 'The pilgrims go to Mina; the days of Hajj are the 8th to '
        'the 13th of Dhul-Hijjah.',
  ),
  IslamicEvent(
    month: 12,
    day: 9,
    title: 'Day of Arafah',
    description: 'The pilgrims stand at Arafat. Fasting is recommended for '
        'those not on Hajj. Takbir-e-Tashreeq is said after every fard '
        'prayer from Fajr today to Asr on the 13th.',
    importance: EventImportance.major,
  ),
  IslamicEvent(
    month: 12,
    day: 10,
    title: 'Eid-ul-Adha',
    description: 'Eid of sacrifice. Qurbani may be done from after the Eid '
        'prayer on the 10th until sunset on the 12th.',
    importance: EventImportance.major,
  ),
  IslamicEvent(
    month: 12,
    day: 11,
    title: 'Days of Tashreeq · Qurbani',
    description: 'Second day of Qurbani; the pilgrims stone the Jamarat at '
        'Mina. Fasting is not allowed.',
  ),
  IslamicEvent(
    month: 12,
    day: 12,
    title: 'Days of Tashreeq · last day of Qurbani',
    description: 'Qurbani ends at sunset today. Fasting is not allowed.',
  ),
  IslamicEvent(
    month: 12,
    day: 13,
    title: 'Days of Tashreeq · Hajj ends',
    description: 'The last day of Hajj; Takbir-e-Tashreeq ends after Asr. '
        'Fasting is not allowed.',
  ),
  // Every month
  // Ramadan is fasted anyway; the 13th of Dhul-Hijjah may not be fasted.
  IslamicEvent(
    month: null,
    day: 13,
    title: 'Ayyam-ul-Bid',
    description: _bidNote,
    importance: EventImportance.minor,
    exceptMonths: {9, 12},
  ),
  IslamicEvent(
    month: null,
    day: 14,
    title: 'Ayyam-ul-Bid',
    description: _bidNote,
    importance: EventImportance.minor,
    exceptMonths: {9},
  ),
  IslamicEvent(
    month: null,
    day: 15,
    title: 'Ayyam-ul-Bid',
    description: _bidNote,
    importance: EventImportance.minor,
    exceptMonths: {9},
  ),
];

/// The events on a Hijri month and day, major first.
List<IslamicEvent> eventsOn(int hMonth, int hDay,
    {bool includeMinor = true, List<IslamicEvent> events = kIslamicEvents}) {
  final list = [
    for (final e in events)
      if (e.occursOn(hMonth, hDay) && (includeMinor || !e.isMinor)) e,
  ];
  list.sort((a, b) => a.importance.index.compareTo(b.importance.index));
  return list;
}
