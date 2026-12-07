import 'package:flutter/material.dart';

/// Shown in the module: the duas have not been checked by a scholar yet.
const kDuasScholarNote =
    'Please have the duas checked by a scholar before relying on them; '
    'report mistakes.';

/// The groups of the Duas & Adhkar module, in display order.
enum DuaCategory {
  morning('Morning adhkar', 'After Fajr, until sunrise', Icons.wb_sunny_outlined),
  evening('Evening adhkar', 'After Asr, until night', Icons.nights_stay_outlined),
  afterSalah('After salah', 'Adhkar after the fard prayers', Icons.mosque_outlined),
  dailyLife('Daily life', 'Sleeping, eating, home, masjid, travel',
      Icons.home_outlined),
  quranic('Quranic duas', 'Duas from the Holy Quran', Icons.menu_book),
  durood('Durood', 'Blessings upon the Prophet ﷺ', Icons.favorite_border),
  forgiveness('Forgiveness & distress', 'Istighfar, worry, hardship',
      Icons.healing_outlined);

  final String title;
  final String subtitle;
  final IconData icon;
  const DuaCategory(this.title, this.subtitle, this.icon);

  /// Morning and evening adhkar show a done/total progress.
  bool get hasProgress =>
      this == DuaCategory.morning || this == DuaCategory.evening;
}

/// A run of ayahs of one surah, both ends included.
class AyahRange {
  final int surah;
  final int from;
  final int to;
  const AyahRange(this.surah, this.from, [int? to]) : to = to ?? from;

  Iterable<int> get ayahs sync* {
    for (var a = from; a <= to; a++) {
      yield a;
    }
  }

  String get label => from == to ? '$surah:$from' : '$surah:$from-$to';
}

/// One dua or dhikr.
sealed class Dua {
  final String id;
  final String title;
  final DuaCategory category;

  /// When it is recited; may be empty.
  final String when;

  /// How many times it is recited (1 = once).
  final int count;

  const Dua({
    required this.id,
    required this.title,
    required this.category,
    this.when = '',
    this.count = 1,
  });

  bool get repeated => count > 1;
}

/// A dua from the Holy Quran. Only the reference is stored: the Arabic comes
/// from the app's Mushaf text (QuranRepo) and the meaning from the bundled
/// Kanzul Iman translation.
final class QuranicDua extends Dua {
  final List<AyahRange> ranges;

  /// Which words of the verse(s) make the dua, when it is only a part.
  final String note;

  /// Hadith for when or why it is recited; may be empty.
  final String source;

  const QuranicDua({
    required super.id,
    required super.title,
    required super.category,
    required this.ranges,
    super.when,
    super.count,
    this.note = '',
    this.source = '',
  });

  int get surah => ranges.first.surah;
  int get ayah => ranges.first.from;

  /// Every (surah, ayah) in order.
  Iterable<(int, int)> get verses sync* {
    for (final r in ranges) {
      for (final a in r.ayahs) {
        yield (r.surah, a);
      }
    }
  }

  String get reference => ranges.map((r) => r.label).join(', ');
}

/// A dua taught in the hadith, with its own text.
final class HadithDua extends Dua {
  final String arabic;
  final String transliteration;
  final String meaning;
  final String source;

  const HadithDua({
    required super.id,
    required super.title,
    required super.category,
    required this.arabic,
    required this.transliteration,
    required this.meaning,
    required this.source,
    super.when,
    super.count,
  });
}

/// Entries of one category, in order.
List<Dua> duasIn(DuaCategory c) =>
    [for (final d in kDuas) if (d.category == c) d];

Dua? duaById(String id) {
  for (final d in kDuas) {
    if (d.id == id) return d;
  }
  return null;
}

// Shared texts, used in both the morning and evening adhkar.
const _bismillahAlladhi =
    'بِسْمِ اللّٰهِ الَّذِيْ لَا يَضُرُّ مَعَ اسْمِهٖ شَيْءٌ فِي الْاَرْضِ وَلَا فِي السَّمَاءِ وَهُوَ السَّمِيْعُ الْعَلِيْمُ';
const _bismillahAlladhiTr =
    "Bismillahil-ladhi la yadurru ma'asmihi shay'un fil-ardi wa la fis-sama'i wa huwas-sami'ul-'alim.";
const _bismillahAlladhiMeaning =
    'In the name of Allah, with whose name nothing on the earth or in the heaven can cause harm, and He is the All-Hearing, the All-Knowing.';

const _raditu =
    'رَضِيْتُ بِاللّٰهِ رَبًّا، وَّبِالْاِسْلَامِ دِيْنًا، وَّبِمُحَمَّدٍ صَلَّى اللّٰهُ عَلَيْهِ وَسَلَّمَ نَبِيًّا';
const _radituTr =
    "Raditu billahi rabba, wa bil-islami dina, wa bi-Muhammadin sallallahu 'alayhi wa sallama nabiyya.";
const _radituMeaning =
    'I am pleased with Allah as my Lord, with Islam as my religion, and with Muhammad (peace and blessings be upon him) as my Prophet.';

const _subhanBihamdihi = 'سُبْحَانَ اللّٰهِ وَبِحَمْدِهٖ';

const _tahlil =
    'لَا اِلٰهَ اِلَّا اللّٰهُ وَحْدَهٗ لَا شَرِيْكَ لَهٗ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلٰى كُلِّ شَيْءٍ قَدِيْرٌ';
const _tahlilTr =
    "La ilaha illallahu wahdahu la sharika lah, lahul-mulku wa lahul-hamdu, wa huwa 'ala kulli shay'in qadir.";
const _tahlilMeaning =
    'There is no god but Allah, alone, without any partner. His is the kingdom and His is the praise, and He has power over everything.';

const _quls = [AyahRange(112, 1, 4), AyahRange(113, 1, 5), AyahRange(114, 1, 6)];

/// All entries. Ids are stable: favourites and counts are saved by id.
const List<Dua> kDuas = [
  // ---------------------------------------------------------------- Morning
  QuranicDua(
    id: 'm_kursi',
    title: 'Ayat al-Kursi',
    category: DuaCategory.morning,
    ranges: [AyahRange(2, 255)],
    when: 'Once in the morning.',
    source: "an-Nasa'i, 'Amal al-Yawm wal-Laylah",
  ),
  QuranicDua(
    id: 'm_quls',
    title: 'Surah al-Ikhlas, al-Falaq and an-Nas',
    category: DuaCategory.morning,
    ranges: _quls,
    count: 3,
    when: 'Each of the three surahs three times in the morning.',
    source: "Sunan Abi Dawud 5082; Jami' at-Tirmidhi 3575",
  ),
  HadithDua(
    id: 'm_asbahna',
    title: 'Asbahna wa asbahal-mulku lillah',
    category: DuaCategory.morning,
    arabic:
        'اَصْبَحْنَا وَاَصْبَحَ الْمُلْكُ لِلّٰهِ، وَالْحَمْدُ لِلّٰهِ، لَا اِلٰهَ اِلَّا اللّٰهُ وَحْدَهٗ لَا شَرِيْكَ لَهٗ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلٰى كُلِّ شَيْءٍ قَدِيْرٌ، رَبِّ اَسْاَلُكَ خَيْرَ مَا فِيْ هٰذَا الْيَوْمِ وَخَيْرَ مَا بَعْدَهٗ، وَاَعُوْذُ بِكَ مِنْ شَرِّ مَا فِيْ هٰذَا الْيَوْمِ وَشَرِّ مَا بَعْدَهٗ، رَبِّ اَعُوْذُ بِكَ مِنَ الْكَسَلِ وَسُوْءِ الْكِبَرِ، رَبِّ اَعُوْذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ وَعَذَابٍ فِي الْقَبْرِ',
    transliteration:
        "Asbahna wa asbahal-mulku lillah, wal-hamdu lillah, la ilaha illallahu wahdahu la sharika lah, lahul-mulku wa lahul-hamdu wa huwa 'ala kulli shay'in qadir. Rabbi as'aluka khayra ma fi hadhal-yawmi wa khayra ma ba'dah, wa a'udhu bika min sharri ma fi hadhal-yawmi wa sharri ma ba'dah. Rabbi a'udhu bika minal-kasali wa su'il-kibar. Rabbi a'udhu bika min 'adhabin fin-nari wa 'adhabin fil-qabr.",
    meaning:
        'We have entered the morning, and the whole kingdom belongs to Allah, and all praise is for Allah. There is no god but Allah, alone, without any partner; His is the kingdom and His is the praise, and He has power over everything. My Lord, I ask You for the good of this day and the good of what comes after it, and I seek refuge in You from the evil of this day and the evil of what comes after it. My Lord, I seek refuge in You from laziness and the misery of old age. My Lord, I seek refuge in You from punishment in the Fire and punishment in the grave.',
    source: 'Sahih Muslim 2723',
    when: 'Once in the morning.',
  ),
  HadithDua(
    id: 'm_bika',
    title: 'Allahumma bika asbahna',
    category: DuaCategory.morning,
    arabic:
        'اَللّٰهُمَّ بِكَ اَصْبَحْنَا، وَبِكَ اَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوْتُ، وَاِلَيْكَ النُّشُوْرُ',
    transliteration:
        'Allahumma bika asbahna, wa bika amsayna, wa bika nahya, wa bika namutu, wa ilaykan-nushur.',
    meaning:
        'O Allah, by You we enter the morning and by You we enter the evening, by You we live and by You we die, and to You is the rising (on the Day of Judgement).',
    source: "Jami' at-Tirmidhi 3391; Sunan Abi Dawud 5068",
    when: 'Once in the morning.',
  ),
  HadithDua(
    id: 'm_bismillah',
    title: 'Bismillahil-ladhi la yadurru',
    category: DuaCategory.morning,
    arabic: _bismillahAlladhi,
    transliteration: _bismillahAlladhiTr,
    meaning: _bismillahAlladhiMeaning,
    source: "Sunan Abi Dawud 5088; Jami' at-Tirmidhi 3388",
    count: 3,
    when: 'Three times in the morning.',
  ),
  HadithDua(
    id: 'm_raditu',
    title: 'Raditu billahi rabba',
    category: DuaCategory.morning,
    arabic: _raditu,
    transliteration: _radituTr,
    meaning: _radituMeaning,
    source: "Sunan Abi Dawud; Jami' at-Tirmidhi",
    count: 3,
    when: 'Three times in the morning.',
  ),
  HadithDua(
    id: 'm_subhan',
    title: 'SubhanAllahi wa bihamdihi',
    category: DuaCategory.morning,
    arabic: _subhanBihamdihi,
    transliteration: 'SubhanAllahi wa bihamdihi.',
    meaning: 'Glory be to Allah, and all praise is His.',
    source: 'Sahih Muslim 2692',
    count: 100,
    when: 'One hundred times in the morning.',
  ),
  HadithDua(
    id: 'm_tahlil',
    title: 'La ilaha illallahu wahdahu',
    category: DuaCategory.morning,
    arabic: _tahlil,
    transliteration: _tahlilTr,
    meaning: _tahlilMeaning,
    source: 'Sahih al-Bukhari 3293; Sahih Muslim 2691',
    count: 100,
    when: 'One hundred times in the day, best early in the day.',
  ),

  // ---------------------------------------------------------------- Evening
  QuranicDua(
    id: 'e_kursi',
    title: 'Ayat al-Kursi',
    category: DuaCategory.evening,
    ranges: [AyahRange(2, 255)],
    when: 'Once in the evening.',
    source: "an-Nasa'i, 'Amal al-Yawm wal-Laylah",
  ),
  QuranicDua(
    id: 'e_quls',
    title: 'Surah al-Ikhlas, al-Falaq and an-Nas',
    category: DuaCategory.evening,
    ranges: _quls,
    count: 3,
    when: 'Each of the three surahs three times in the evening.',
    source: "Sunan Abi Dawud 5082; Jami' at-Tirmidhi 3575",
  ),
  QuranicDua(
    id: 'e_baqarah',
    title: 'Last two verses of Surah al-Baqarah',
    category: DuaCategory.evening,
    ranges: [AyahRange(2, 285, 286)],
    when: 'At night; whoever recites them at night, they suffice him.',
    source: 'Sahih al-Bukhari 5009; Sahih Muslim 807',
  ),
  HadithDua(
    id: 'e_amsayna',
    title: 'Amsayna wa amsal-mulku lillah',
    category: DuaCategory.evening,
    arabic:
        'اَمْسَيْنَا وَاَمْسَى الْمُلْكُ لِلّٰهِ، وَالْحَمْدُ لِلّٰهِ، لَا اِلٰهَ اِلَّا اللّٰهُ وَحْدَهٗ لَا شَرِيْكَ لَهٗ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلٰى كُلِّ شَيْءٍ قَدِيْرٌ، رَبِّ اَسْاَلُكَ خَيْرَ مَا فِيْ هٰذِهِ اللَّيْلَةِ وَخَيْرَ مَا بَعْدَهَا، وَاَعُوْذُ بِكَ مِنْ شَرِّ مَا فِيْ هٰذِهِ اللَّيْلَةِ وَشَرِّ مَا بَعْدَهَا، رَبِّ اَعُوْذُ بِكَ مِنَ الْكَسَلِ وَسُوْءِ الْكِبَرِ، رَبِّ اَعُوْذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ وَعَذَابٍ فِي الْقَبْرِ',
    transliteration:
        "Amsayna wa amsal-mulku lillah, wal-hamdu lillah, la ilaha illallahu wahdahu la sharika lah, lahul-mulku wa lahul-hamdu wa huwa 'ala kulli shay'in qadir. Rabbi as'aluka khayra ma fi hadhihil-laylati wa khayra ma ba'daha, wa a'udhu bika min sharri ma fi hadhihil-laylati wa sharri ma ba'daha. Rabbi a'udhu bika minal-kasali wa su'il-kibar. Rabbi a'udhu bika min 'adhabin fin-nari wa 'adhabin fil-qabr.",
    meaning:
        'We have entered the evening, and the whole kingdom belongs to Allah, and all praise is for Allah. There is no god but Allah, alone, without any partner; His is the kingdom and His is the praise, and He has power over everything. My Lord, I ask You for the good of this night and the good of what comes after it, and I seek refuge in You from the evil of this night and the evil of what comes after it. My Lord, I seek refuge in You from laziness and the misery of old age. My Lord, I seek refuge in You from punishment in the Fire and punishment in the grave.',
    source: 'Sahih Muslim 2723',
    when: 'Once in the evening.',
  ),
  HadithDua(
    id: 'e_bika',
    title: 'Allahumma bika amsayna',
    category: DuaCategory.evening,
    arabic:
        'اَللّٰهُمَّ بِكَ اَمْسَيْنَا، وَبِكَ اَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوْتُ، وَاِلَيْكَ الْمَصِيْرُ',
    transliteration:
        'Allahumma bika amsayna, wa bika asbahna, wa bika nahya, wa bika namutu, wa ilaykal-masir.',
    meaning:
        'O Allah, by You we enter the evening and by You we enter the morning, by You we live and by You we die, and to You is the final return.',
    source: "Jami' at-Tirmidhi 3391; Sunan Abi Dawud 5068",
    when: 'Once in the evening.',
  ),
  HadithDua(
    id: 'e_bismillah',
    title: 'Bismillahil-ladhi la yadurru',
    category: DuaCategory.evening,
    arabic: _bismillahAlladhi,
    transliteration: _bismillahAlladhiTr,
    meaning: _bismillahAlladhiMeaning,
    source: "Sunan Abi Dawud 5088; Jami' at-Tirmidhi 3388",
    count: 3,
    when: 'Three times in the evening.',
  ),
  HadithDua(
    id: 'e_raditu',
    title: 'Raditu billahi rabba',
    category: DuaCategory.evening,
    arabic: _raditu,
    transliteration: _radituTr,
    meaning: _radituMeaning,
    source: "Sunan Abi Dawud; Jami' at-Tirmidhi",
    count: 3,
    when: 'Three times in the evening.',
  ),
  HadithDua(
    id: 'e_kalimat',
    title: "A'udhu bi-kalimatillahit-tammat",
    category: DuaCategory.evening,
    arabic: 'اَعُوْذُ بِكَلِمَاتِ اللّٰهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ',
    transliteration: "A'udhu bi-kalimatillahit-tammati min sharri ma khalaq.",
    meaning:
        'I seek refuge in the perfect words of Allah from the evil of what He has created.',
    source: "Sahih Muslim 2709; Jami' at-Tirmidhi",
    count: 3,
    when: 'Three times in the evening.',
  ),
  HadithDua(
    id: 'e_subhan',
    title: 'SubhanAllahi wa bihamdihi',
    category: DuaCategory.evening,
    arabic: _subhanBihamdihi,
    transliteration: 'SubhanAllahi wa bihamdihi.',
    meaning: 'Glory be to Allah, and all praise is His.',
    source: 'Sahih Muslim 2692',
    count: 100,
    when: 'One hundred times in the evening.',
  ),

  // ------------------------------------------------------------ After salah
  HadithDua(
    id: 's_astaghfir',
    title: 'Astaghfirullah',
    category: DuaCategory.afterSalah,
    arabic: 'اَسْتَغْفِرُ اللّٰهَ',
    transliteration: 'Astaghfirullah.',
    meaning: 'I seek the forgiveness of Allah.',
    source: 'Sahih Muslim 591',
    count: 3,
    when: 'Three times right after the salam.',
  ),
  HadithDua(
    id: 's_salam',
    title: 'Allahumma antas-salam',
    category: DuaCategory.afterSalah,
    arabic:
        'اَللّٰهُمَّ اَنْتَ السَّلَامُ وَمِنْكَ السَّلَامُ، تَبَارَكْتَ يَا ذَا الْجَلَالِ وَالْاِكْرَامِ',
    transliteration:
        "Allahumma antas-salamu wa minkas-salam, tabarakta ya dhal-jalali wal-ikram.",
    meaning:
        'O Allah, You are Peace and from You is peace. Blessed are You, O Owner of majesty and honour.',
    source: 'Sahih Muslim 591',
    when: 'After the salam, following the istighfar.',
  ),
  HadithDua(
    id: 's_tahlil',
    title: 'La mani\'a lima a\'tayta',
    category: DuaCategory.afterSalah,
    arabic:
        'لَا اِلٰهَ اِلَّا اللّٰهُ وَحْدَهٗ لَا شَرِيْكَ لَهٗ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، وَهُوَ عَلٰى كُلِّ شَيْءٍ قَدِيْرٌ، اَللّٰهُمَّ لَا مَانِعَ لِمَا اَعْطَيْتَ، وَلَا مُعْطِيَ لِمَا مَنَعْتَ، وَلَا يَنْفَعُ ذَا الْجَدِّ مِنْكَ الْجَدُّ',
    transliteration:
        "La ilaha illallahu wahdahu la sharika lah, lahul-mulku wa lahul-hamdu, wa huwa 'ala kulli shay'in qadir. Allahumma la mani'a lima a'tayta, wa la mu'tiya lima mana'ta, wa la yanfa'u dhal-jaddi minkal-jadd.",
    meaning:
        'There is no god but Allah, alone, without any partner. His is the kingdom and His is the praise, and He has power over everything. O Allah, none can hold back what You give, none can give what You hold back, and the riches of a rich man cannot benefit him against You.',
    source: 'Sahih al-Bukhari 844; Sahih Muslim 593',
    when: 'After each fard salah.',
  ),
  HadithDua(
    id: 's_subhanallah',
    title: 'SubhanAllah',
    category: DuaCategory.afterSalah,
    arabic: 'سُبْحَانَ اللّٰهِ',
    transliteration: 'SubhanAllah.',
    meaning: 'Glory be to Allah.',
    source: 'Sahih Muslim 596',
    count: 33,
    when: 'Thirty-three times after each fard salah.',
  ),
  HadithDua(
    id: 's_alhamdulillah',
    title: 'Alhamdulillah',
    category: DuaCategory.afterSalah,
    arabic: 'اَلْحَمْدُ لِلّٰهِ',
    transliteration: 'Alhamdulillah.',
    meaning: 'All praise is for Allah.',
    source: 'Sahih Muslim 596',
    count: 33,
    when: 'Thirty-three times after each fard salah.',
  ),
  HadithDua(
    id: 's_allahuakbar',
    title: 'Allahu Akbar',
    category: DuaCategory.afterSalah,
    arabic: 'اَللّٰهُ اَكْبَرُ',
    transliteration: 'Allahu Akbar.',
    meaning: 'Allah is the Greatest.',
    source: 'Sahih Muslim 596',
    count: 34,
    when: 'Thirty-four times after each fard salah.',
  ),
  HadithDua(
    id: 's_ainni',
    title: "Allahumma a'inni 'ala dhikrika",
    category: DuaCategory.afterSalah,
    arabic:
        'اَللّٰهُمَّ اَعِنِّيْ عَلٰى ذِكْرِكَ وَشُكْرِكَ وَحُسْنِ عِبَادَتِكَ',
    transliteration:
        "Allahumma a'inni 'ala dhikrika wa shukrika wa husni 'ibadatik.",
    meaning:
        'O Allah, help me to remember You, to thank You, and to worship You in the best way.',
    source: 'Sunan Abi Dawud 1522',
    when: 'At the end of every salah.',
  ),
  QuranicDua(
    id: 's_kursi',
    title: 'Ayat al-Kursi',
    category: DuaCategory.afterSalah,
    ranges: [AyahRange(2, 255)],
    when: 'After each fard salah.',
    source: "an-Nasa'i, as-Sunan al-Kubra",
  ),

  // ------------------------------------------------------------- Daily life
  HadithDua(
    id: 'd_wake',
    title: 'On waking up',
    category: DuaCategory.dailyLife,
    arabic:
        'اَلْحَمْدُ لِلّٰهِ الَّذِيْ اَحْيَانَا بَعْدَ مَا اَمَاتَنَا وَاِلَيْهِ النُّشُوْرُ',
    transliteration:
        "Alhamdu lillahil-ladhi ahyana ba'da ma amatana wa ilayhin-nushur.",
    meaning:
        'All praise is for Allah, who gave us life after He had caused us to die (in sleep), and to Him is the rising.',
    source: 'Sahih al-Bukhari 6312',
    when: 'On waking up.',
  ),
  HadithDua(
    id: 'd_sleep',
    title: 'Before sleeping',
    category: DuaCategory.dailyLife,
    arabic: 'بِاسْمِكَ اللّٰهُمَّ اَمُوْتُ وَاَحْيَا',
    transliteration: 'Bismika Allahumma amutu wa ahya.',
    meaning: 'In Your name, O Allah, I die and I live.',
    source: 'Sahih al-Bukhari 6312',
    when: 'On lying down to sleep.',
  ),
  HadithDua(
    id: 'd_fatima',
    title: 'Tasbeeh-e-Fatima at bedtime',
    category: DuaCategory.dailyLife,
    arabic: 'سُبْحَانَ اللّٰهِ ۔ اَلْحَمْدُ لِلّٰهِ ۔ اَللّٰهُ اَكْبَرُ',
    transliteration: 'SubhanAllah (33), Alhamdulillah (33), Allahu Akbar (34).',
    meaning:
        'Glory be to Allah; all praise is for Allah; Allah is the Greatest. Taught by the Prophet ﷺ to Sayyidah Fatimah and Sayyiduna Ali.',
    source: 'Sahih al-Bukhari 6318; Sahih Muslim 2727',
    when:
        'On going to bed: SubhanAllah 33, Alhamdulillah 33 and Allahu Akbar 34 times.',
  ),
  HadithDua(
    id: 'd_toilet_in',
    title: 'Entering the toilet',
    category: DuaCategory.dailyLife,
    arabic: 'اَللّٰهُمَّ اِنِّيْ اَعُوْذُ بِكَ مِنَ الْخُبُثِ وَالْخَبَائِثِ',
    transliteration: "Allahumma inni a'udhu bika minal-khubuthi wal-khaba'ith.",
    meaning:
        'O Allah, I seek refuge in You from the male and female devils (from all evil).',
    source: 'Sahih al-Bukhari 142; Sahih Muslim 375',
    when: 'Before entering the toilet (outside it).',
  ),
  HadithDua(
    id: 'd_toilet_out',
    title: 'Leaving the toilet',
    category: DuaCategory.dailyLife,
    arabic: 'غُفْرَانَكَ',
    transliteration: 'Ghufranak.',
    meaning: '(O Allah, I ask) Your forgiveness.',
    source: "Sunan Abi Dawud 30; Jami' at-Tirmidhi 7",
    when: 'On coming out of the toilet.',
  ),
  HadithDua(
    id: 'd_home_out',
    title: 'Leaving home',
    category: DuaCategory.dailyLife,
    arabic:
        'بِسْمِ اللّٰهِ تَوَكَّلْتُ عَلَى اللّٰهِ، لَا حَوْلَ وَلَا قُوَّةَ اِلَّا بِاللّٰهِ',
    transliteration:
        "Bismillahi tawakkaltu 'alallah, la hawla wa la quwwata illa billah.",
    meaning:
        'In the name of Allah; I put my trust in Allah; there is no power and no strength except with Allah.',
    source: "Sunan Abi Dawud 5095; Jami' at-Tirmidhi 3426",
    when: 'On going out of the house.',
  ),
  HadithDua(
    id: 'd_home_in',
    title: 'Entering home',
    category: DuaCategory.dailyLife,
    arabic:
        'اَللّٰهُمَّ اِنِّيْ اَسْاَلُكَ خَيْرَ الْمَوْلَجِ وَخَيْرَ الْمَخْرَجِ، بِسْمِ اللّٰهِ وَلَجْنَا، وَبِسْمِ اللّٰهِ خَرَجْنَا، وَعَلَى اللّٰهِ رَبِّنَا تَوَكَّلْنَا',
    transliteration:
        "Allahumma inni as'aluka khayral-mawlaji wa khayral-makhraj. Bismillahi walajna, wa bismillahi kharajna, wa 'alallahi rabbina tawakkalna.",
    meaning:
        'O Allah, I ask You for the good of entering and the good of going out. In the name of Allah we enter, in the name of Allah we go out, and upon Allah, our Lord, we rely.',
    source: 'Sunan Abi Dawud 5096',
    when: 'On entering the house; then greet the family with salam.',
  ),
  HadithDua(
    id: 'd_masjid_in',
    title: 'Entering the masjid',
    category: DuaCategory.dailyLife,
    arabic: 'اَللّٰهُمَّ افْتَحْ لِيْ اَبْوَابَ رَحْمَتِكَ',
    transliteration: 'Allahummaf-tah li abwaba rahmatik.',
    meaning: 'O Allah, open for me the doors of Your mercy.',
    source: 'Sahih Muslim 713',
    when: 'On entering the masjid (right foot first).',
  ),
  HadithDua(
    id: 'd_masjid_out',
    title: 'Leaving the masjid',
    category: DuaCategory.dailyLife,
    arabic: 'اَللّٰهُمَّ اِنِّيْ اَسْاَلُكَ مِنْ فَضْلِكَ',
    transliteration: "Allahumma inni as'aluka min fadlik.",
    meaning: 'O Allah, I ask You of Your bounty.',
    source: 'Sahih Muslim 713',
    when: 'On leaving the masjid (left foot first).',
  ),
  HadithDua(
    id: 'd_eat',
    title: 'Before eating',
    category: DuaCategory.dailyLife,
    arabic: 'بِسْمِ اللّٰهِ',
    transliteration: 'Bismillah.',
    meaning: 'In the name of Allah.',
    source: 'Sahih al-Bukhari 5376',
    when: 'Before eating or drinking; eat with the right hand.',
  ),
  HadithDua(
    id: 'd_eat_forgot',
    title: 'If you forgot Bismillah',
    category: DuaCategory.dailyLife,
    arabic: 'بِسْمِ اللّٰهِ اَوَّلَهٗ وَاٰخِرَهٗ',
    transliteration: 'Bismillahi awwalahu wa akhirah.',
    meaning: 'In the name of Allah, at its beginning and at its end.',
    source: "Sunan Abi Dawud 3767; Jami' at-Tirmidhi 1858",
    when: 'When you remember during the meal that you forgot Bismillah.',
  ),
  HadithDua(
    id: 'd_eat_after',
    title: 'After eating',
    category: DuaCategory.dailyLife,
    arabic:
        'اَلْحَمْدُ لِلّٰهِ الَّذِيْ اَطْعَمَنِيْ هٰذَا وَرَزَقَنِيْهِ مِنْ غَيْرِ حَوْلٍ مِّنِّيْ وَلَا قُوَّةٍ',
    transliteration:
        "Alhamdu lillahil-ladhi at'amani hadha wa razaqanihi min ghayri hawlin minni wa la quwwah.",
    meaning:
        'All praise is for Allah, who fed me this and provided it for me without any power or strength from me.',
    source: "Sunan Abi Dawud 4023; Jami' at-Tirmidhi 3458",
    when: 'After finishing a meal.',
  ),
  HadithDua(
    id: 'd_clothes',
    title: 'Wearing new clothes',
    category: DuaCategory.dailyLife,
    arabic:
        'اَلْحَمْدُ لِلّٰهِ الَّذِيْ كَسَانِيْ هٰذَا الثَّوْبَ وَرَزَقَنِيْهِ مِنْ غَيْرِ حَوْلٍ مِّنِّيْ وَلَا قُوَّةٍ',
    transliteration:
        'Alhamdu lillahil-ladhi kasani hadhath-thawba wa razaqanihi min ghayri hawlin minni wa la quwwah.',
    meaning:
        'All praise is for Allah, who clothed me with this garment and provided it for me without any power or strength from me.',
    source: 'Sunan Abi Dawud 4023',
    when: 'On putting on a garment.',
  ),
  QuranicDua(
    id: 'd_ride',
    title: 'Riding / starting a journey',
    category: DuaCategory.dailyLife,
    ranges: [AyahRange(43, 13, 14)],
    note:
        "The dua is the words from 'Subhanalladhi sakhkhara lana hadha' (in 43:13) to the end of 43:14.",
    when: 'On mounting a ride or vehicle, after Bismillah.',
    source: 'Sahih Muslim 1342',
  ),
  HadithDua(
    id: 'd_rain',
    title: 'When it rains',
    category: DuaCategory.dailyLife,
    arabic: 'اَللّٰهُمَّ صَيِّبًا نَّافِعًا',
    transliteration: "Allahumma sayyiban nafi'a.",
    meaning: 'O Allah, (make it) a beneficial rain.',
    source: 'Sahih al-Bukhari 1032',
    when: 'On seeing rain.',
  ),
  HadithDua(
    id: 'd_wudu',
    title: 'After wudu',
    category: DuaCategory.dailyLife,
    arabic:
        'اَشْهَدُ اَنْ لَّا اِلٰهَ اِلَّا اللّٰهُ وَحْدَهٗ لَا شَرِيْكَ لَهٗ، وَاَشْهَدُ اَنَّ مُحَمَّدًا عَبْدُهٗ وَرَسُوْلُهٗ، اَللّٰهُمَّ اجْعَلْنِيْ مِنَ التَّوَّابِيْنَ وَاجْعَلْنِيْ مِنَ الْمُتَطَهِّرِيْنَ',
    transliteration:
        "Ash-hadu an la ilaha illallahu wahdahu la sharika lah, wa ash-hadu anna Muhammadan 'abduhu wa rasuluh. Allahummaj-'alni minat-tawwabina waj-'alni minal-mutatahhirin.",
    meaning:
        'I bear witness that there is no god but Allah, alone, without any partner, and I bear witness that Muhammad is His servant and His Messenger. O Allah, make me of those who repent often and make me of those who purify themselves.',
    source: "Sahih Muslim 234; Jami' at-Tirmidhi 55",
    when: 'On finishing wudu.',
  ),
  HadithDua(
    id: 'd_market',
    title: 'Entering the market',
    category: DuaCategory.dailyLife,
    arabic:
        'لَا اِلٰهَ اِلَّا اللّٰهُ وَحْدَهٗ لَا شَرِيْكَ لَهٗ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ، يُحْيِيْ وَيُمِيْتُ، وَهُوَ حَيٌّ لَّا يَمُوْتُ، بِيَدِهِ الْخَيْرُ، وَهُوَ عَلٰى كُلِّ شَيْءٍ قَدِيْرٌ',
    transliteration:
        "La ilaha illallahu wahdahu la sharika lah, lahul-mulku wa lahul-hamd, yuhyi wa yumit, wa huwa hayyun la yamut, bi-yadihil-khayr, wa huwa 'ala kulli shay'in qadir.",
    meaning:
        'There is no god but Allah, alone, without any partner. His is the kingdom and His is the praise. He gives life and causes death, and He is Ever-Living and does not die. In His hand is all good, and He has power over everything.',
    source: "Jami' at-Tirmidhi 3428; Sunan Ibn Majah 2235",
    when: 'On entering a market or bazaar.',
  ),
  HadithDua(
    id: 'd_iftar',
    title: 'At iftar',
    category: DuaCategory.dailyLife,
    arabic:
        'ذَهَبَ الظَّمَأُ وَابْتَلَّتِ الْعُرُوْقُ، وَثَبَتَ الْاَجْرُ اِنْ شَاءَ اللّٰهُ',
    transliteration:
        "Dhahabaz-zama'u wabtallatil-'uruqu wa thabatal-ajru in sha' Allah.",
    meaning:
        'The thirst has gone, the veins are moistened, and the reward is confirmed, if Allah wills.',
    source: 'Sunan Abi Dawud 2357',
    when: 'On breaking the fast.',
  ),
  HadithDua(
    id: 'd_sneeze',
    title: 'Sneezing',
    category: DuaCategory.dailyLife,
    arabic:
        'اَلْحَمْدُ لِلّٰهِ ۔ يَرْحَمُكَ اللّٰهُ ۔ يَهْدِيْكُمُ اللّٰهُ وَيُصْلِحُ بَالَكُمْ',
    transliteration:
        'Alhamdulillah. — Yarhamukallah. — Yahdikumullahu wa yuslihu balakum.',
    meaning:
        'The one who sneezes says: All praise is for Allah. The listener replies: May Allah have mercy on you. The sneezer answers: May Allah guide you and set your affairs right.',
    source: 'Sahih al-Bukhari 6224',
    when: 'On sneezing, and in reply to one who sneezes.',
  ),

  // ----------------------------------------------------------- Quranic duas
  QuranicDua(
    id: 'q_2_201',
    title: 'Rabbana atina fid-dunya hasanah',
    category: DuaCategory.quranic,
    ranges: [AyahRange(2, 201)],
    note: "The dua is the words from 'Rabbana atina' to the end of the verse.",
    when: 'For the good of this world and the Hereafter; often recited in tawaf and after salah.',
  ),
  QuranicDua(
    id: 'q_2_286',
    title: "Rabbana la tu'akhidhna",
    category: DuaCategory.quranic,
    ranges: [AyahRange(2, 286)],
    note: "The dua is the words from 'Rabbana la tu'akhidhna' to the end of the verse.",
    when: 'For forgiveness and ease.',
  ),
  QuranicDua(
    id: 'q_3_8',
    title: 'Rabbana la tuzigh qulubana',
    category: DuaCategory.quranic,
    ranges: [AyahRange(3, 8)],
    when: 'For steadfastness of the heart upon guidance.',
  ),
  QuranicDua(
    id: 'q_7_23',
    title: 'Rabbana zalamna anfusana',
    category: DuaCategory.quranic,
    ranges: [AyahRange(7, 23)],
    note: 'The dua of Sayyiduna Adam and Sayyidah Hawwa, from "Rabbana zalamna".',
    when: 'For forgiveness.',
  ),
  QuranicDua(
    id: 'q_14_40',
    title: "Rabbij-'alni muqimas-salah",
    category: DuaCategory.quranic,
    ranges: [AyahRange(14, 40, 41)],
    note: 'The dua of Sayyiduna Ibrahim.',
    when: 'For keeping up salah, and forgiveness for oneself, parents and all believers.',
  ),
  QuranicDua(
    id: 'q_17_24',
    title: 'Rabbir-hamhuma',
    category: DuaCategory.quranic,
    ranges: [AyahRange(17, 24)],
    note: "The dua is the words from 'Rabbir-hamhuma' to the end of the verse.",
    when: 'For parents.',
  ),
  QuranicDua(
    id: 'q_20_25',
    title: 'Rabbish-rah li sadri',
    category: DuaCategory.quranic,
    ranges: [AyahRange(20, 25, 28)],
    note: "The dua of Sayyiduna Musa, from 'Rabbish-rah li sadri'.",
    when: 'Before studying, speaking or any difficult task.',
  ),
  QuranicDua(
    id: 'q_20_114',
    title: 'Rabbi zidni ilma',
    category: DuaCategory.quranic,
    ranges: [AyahRange(20, 114)],
    note: "The dua is the last words of the verse: 'Rabbi zidni 'ilma'.",
    when: 'For more knowledge.',
  ),
  QuranicDua(
    id: 'q_23_118',
    title: 'Rabbigh-fir warham',
    category: DuaCategory.quranic,
    ranges: [AyahRange(23, 118)],
    note: "The dua is the words from 'Rabbigh-fir' to the end of the verse.",
    when: 'For forgiveness and mercy.',
  ),
  QuranicDua(
    id: 'q_25_74',
    title: 'Rabbana hab lana min azwajina',
    category: DuaCategory.quranic,
    ranges: [AyahRange(25, 74)],
    note: "The dua is the words from 'Rabbana hab lana' to the end of the verse.",
    when: 'For one\'s spouse and children.',
  ),
  QuranicDua(
    id: 'q_59_10',
    title: 'Rabbanagh-fir lana wa li-ikhwanina',
    category: DuaCategory.quranic,
    ranges: [AyahRange(59, 10)],
    note: "The dua is the words from 'Rabbanagh-fir lana' to the end of the verse.",
    when: 'For the believers who came before us, and a heart free of malice.',
  ),

  // ----------------------------------------------------------------- Durood
  HadithDua(
    id: 'durood_ibrahimi',
    title: 'Durood-e-Ibrahimi',
    category: DuaCategory.durood,
    arabic:
        'اَللّٰهُمَّ صَلِّ عَلٰى مُحَمَّدٍ وَّعَلٰى اٰلِ مُحَمَّدٍ كَمَا صَلَّيْتَ عَلٰى اِبْرَاهِيْمَ وَعَلٰى اٰلِ اِبْرَاهِيْمَ اِنَّكَ حَمِيْدٌ مَّجِيْدٌ، اَللّٰهُمَّ بَارِكْ عَلٰى مُحَمَّدٍ وَّعَلٰى اٰلِ مُحَمَّدٍ كَمَا بَارَكْتَ عَلٰى اِبْرَاهِيْمَ وَعَلٰى اٰلِ اِبْرَاهِيْمَ اِنَّكَ حَمِيْدٌ مَّجِيْدٌ',
    transliteration:
        "Allahumma salli 'ala Muhammadin wa 'ala ali Muhammadin kama sallayta 'ala Ibrahima wa 'ala ali Ibrahima innaka Hamidun Majid. Allahumma barik 'ala Muhammadin wa 'ala ali Muhammadin kama barakta 'ala Ibrahima wa 'ala ali Ibrahima innaka Hamidun Majid.",
    meaning:
        'O Allah, send Your blessings upon Muhammad and upon the family of Muhammad, as You sent blessings upon Ibrahim and upon the family of Ibrahim; indeed, You are Praiseworthy, Glorious. O Allah, send Your grace upon Muhammad and upon the family of Muhammad, as You sent grace upon Ibrahim and upon the family of Ibrahim; indeed, You are Praiseworthy, Glorious.',
    source: 'Sahih al-Bukhari 3370',
    when: 'In the last sitting of every salah, after at-Tashahhud; and at any time.',
  ),
  HadithDua(
    id: 'durood_short',
    title: 'Short Durood',
    category: DuaCategory.durood,
    arabic: 'صَلَّى اللّٰهُ عَلَيْهِ وَاٰلِهٖ وَسَلَّم',
    transliteration: "Sallallahu 'alayhi wa alihi wa sallam.",
    meaning: 'May Allah send blessings and peace upon him and his family.',
    source:
        'Virtue: Sahih Muslim 408 (whoever sends one blessing upon him, Allah sends ten upon him)',
    when: 'Whenever the blessed name of the Prophet ﷺ is said or heard.',
  ),
  QuranicDua(
    id: 'durood_33_56',
    title: 'The command to send Durood',
    category: DuaCategory.durood,
    ranges: [AyahRange(33, 56)],
    when: 'The verse in which Allah commands the believers to send Durood and Salam.',
  ),

  // ------------------------------------------------ Forgiveness & distress
  HadithDua(
    id: 'f_sayyid',
    title: 'Sayyid-ul-Istighfar',
    category: DuaCategory.forgiveness,
    arabic:
        'اَللّٰهُمَّ اَنْتَ رَبِّيْ لَا اِلٰهَ اِلَّا اَنْتَ، خَلَقْتَنِيْ وَاَنَا عَبْدُكَ، وَاَنَا عَلٰى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، اَعُوْذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، اَبُوْءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَاَبُوْءُ لَكَ بِذَنْبِيْ، فَاغْفِرْ لِيْ، فَاِنَّهٗ لَا يَغْفِرُ الذُّنُوْبَ اِلَّا اَنْتَ',
    transliteration:
        "Allahumma anta rabbi la ilaha illa ant, khalaqtani wa ana 'abduk, wa ana 'ala 'ahdika wa wa'dika mastata't, a'udhu bika min sharri ma sana't, abu'u laka bi-ni'matika 'alayya, wa abu'u laka bi-dhanbi, faghfir li, fa-innahu la yaghfirudh-dhunuba illa ant.",
    meaning:
        'O Allah, You are my Lord; there is no god but You. You created me and I am Your servant, and I keep to Your covenant and Your promise as much as I can. I seek refuge in You from the evil of what I have done. I acknowledge Your favours upon me, and I acknowledge my sins, so forgive me, for none forgives sins except You.',
    source: 'Sahih al-Bukhari 6306',
    when:
        'Morning and evening. Whoever says it with firm faith in the day and dies before evening, or at night and dies before morning, is of the people of Paradise.',
  ),
  HadithDua(
    id: 'f_astaghfir100',
    title: 'Astaghfirullaha wa atubu ilayh',
    category: DuaCategory.forgiveness,
    arabic: 'اَسْتَغْفِرُ اللّٰهَ وَاَتُوْبُ اِلَيْهِ',
    transliteration: 'Astaghfirullaha wa atubu ilayh.',
    meaning: 'I seek the forgiveness of Allah and I turn to Him in repentance.',
    source: 'Sahih al-Bukhari 6307; Sahih Muslim 2702',
    count: 100,
    when: 'Every day; the Prophet ﷺ sought forgiveness more than seventy, and a hundred, times a day.',
  ),
  HadithDua(
    id: 'f_karb',
    title: 'In distress (dua al-karb)',
    category: DuaCategory.forgiveness,
    arabic:
        'لَا اِلٰهَ اِلَّا اللّٰهُ الْعَظِيْمُ الْحَلِيْمُ، لَا اِلٰهَ اِلَّا اللّٰهُ رَبُّ الْعَرْشِ الْعَظِيْمِ، لَا اِلٰهَ اِلَّا اللّٰهُ رَبُّ السَّمٰوٰتِ وَرَبُّ الْاَرْضِ وَرَبُّ الْعَرْشِ الْكَرِيْمِ',
    transliteration:
        "La ilaha illallahul-'Azimul-Halim, la ilaha illallahu rabbul-'arshil-'azim, la ilaha illallahu rabbus-samawati wa rabbul-ardi wa rabbul-'arshil-karim.",
    meaning:
        'There is no god but Allah, the Mighty, the Forbearing. There is no god but Allah, Lord of the Mighty Throne. There is no god but Allah, Lord of the heavens, Lord of the earth, and Lord of the Noble Throne.',
    source: 'Sahih al-Bukhari 6346; Sahih Muslim 2730',
    when: 'In times of distress and hardship.',
  ),
  HadithDua(
    id: 'f_hamm',
    title: 'For worry and grief',
    category: DuaCategory.forgiveness,
    arabic:
        'اَللّٰهُمَّ اِنِّيْ اَعُوْذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ، وَالْعَجْزِ وَالْكَسَلِ، وَالْبُخْلِ وَالْجُبْنِ، وَضَلَعِ الدَّيْنِ وَغَلَبَةِ الرِّجَالِ',
    transliteration:
        "Allahumma inni a'udhu bika minal-hammi wal-hazan, wal-'ajzi wal-kasal, wal-bukhli wal-jubn, wa dala'id-dayni wa ghalabatir-rijal.",
    meaning:
        'O Allah, I seek refuge in You from worry and grief, from helplessness and laziness, from miserliness and cowardice, and from the burden of debt and being overpowered by men.',
    source: 'Sahih al-Bukhari 6369',
    when: 'When worried, sad or in debt.',
  ),
  QuranicDua(
    id: 'f_yunus',
    title: 'Dua of Sayyiduna Yunus',
    category: DuaCategory.forgiveness,
    ranges: [AyahRange(21, 87)],
    note: "The dua is the words from 'La ilaha illa anta' to the end of the verse.",
    when: 'In any difficulty; no Muslim calls with it except that Allah answers him.',
    source: "Jami' at-Tirmidhi 3505",
  ),
  QuranicDua(
    id: 'f_hasbuna',
    title: "Hasbunallahu wa ni'mal-wakil",
    category: DuaCategory.forgiveness,
    ranges: [AyahRange(3, 173)],
    note: "The dhikr is the last words of the verse: 'Hasbunallahu wa ni'mal-wakil'.",
    when: 'When afraid or under threat.',
    source: 'Sahih al-Bukhari 4563',
  ),
  HadithDua(
    id: 'f_musibah',
    title: 'At a loss or calamity',
    category: DuaCategory.forgiveness,
    arabic: 'اَللّٰهُمَّ اْجُرْنِيْ فِيْ مُصِيْبَتِيْ وَاَخْلِفْ لِيْ خَيْرًا مِّنْهَا',
    transliteration: "Allahumma'-jurni fi musibati wa akhlif li khayran minha.",
    meaning:
        'O Allah, reward me in my affliction and give me something better than it in its place.',
    source: 'Sahih Muslim 918',
    when:
        "After saying 'Inna lillahi wa inna ilayhi raji'un' (2:156) when struck by a loss.",
  ),
  HadithDua(
    id: 'f_afw',
    title: "Allahumma innaka 'afuwwun",
    category: DuaCategory.forgiveness,
    arabic: 'اَللّٰهُمَّ اِنَّكَ عَفُوٌّ تُحِبُّ الْعَفْوَ فَاعْفُ عَنِّيْ',
    transliteration: "Allahumma innaka 'afuwwun tuhibbul-'afwa fa'fu 'anni.",
    meaning: 'O Allah, You are Most Pardoning and You love to pardon, so pardon me.',
    source: "Jami' at-Tirmidhi 3513; Sunan Ibn Majah 3850",
    when: "Especially in Laylat al-Qadr; taught to Sayyidah 'A'ishah.",
  ),
];
