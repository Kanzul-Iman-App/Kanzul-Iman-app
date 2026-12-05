class JuzInfo {
  final int number;
  final String nameEn;
  final String nameAr;
  final int surah; // first ayah of the juz
  final int ayah;
  const JuzInfo(this.number, this.nameEn, this.nameAr, this.surah, this.ayah);
}

const List<JuzInfo> kJuz = [
  JuzInfo(1, 'Alif Lam Meem', 'الٓمّٓ', 1, 1),
  JuzInfo(2, 'Sayaqool', 'سَيَقُوْلُ', 2, 142),
  JuzInfo(3, 'Tilkal Rusull', 'تِلْكَ الرُّسُلُ', 2, 253),
  JuzInfo(4, 'Lan Tana Loo', 'لَنْ تَنَالُوْا', 3, 93),
  JuzInfo(5, 'Wal Mohsanat', 'وَالْمُحْصَنٰتُ', 4, 24),
  JuzInfo(6, 'La Yuhibbullah', 'لَا يُحِبُّ اللّٰهُ', 4, 148),
  JuzInfo(7, 'Wa Iza Samiu', 'وَاِذَا سَمِعُوْا', 5, 83),
  JuzInfo(8, 'Wa Lau Annana', 'وَلَوْ اَنَّنَا', 6, 111),
  JuzInfo(9, 'Qalal Malao', 'قَالَ الْمَلَاُ', 7, 88),
  JuzInfo(10, "Wa A'lamu", 'وَاعْلَمُوْا', 8, 41),
  JuzInfo(11, 'Yatazeroon', 'يَعْتَذِرُوْنَ', 9, 93),
  JuzInfo(12, 'Wa Mamin Da\'abat', 'وَمَا مِنْ دَآبَّةٍ', 11, 6),
  JuzInfo(13, 'Wa Ma Ubrioo', 'وَمَا اُبَرِّئُ', 12, 53),
  JuzInfo(14, 'Rubama', 'رُبَمَا', 15, 1),
  JuzInfo(15, 'Subhanallazi', 'سُبْحٰنَ الَّذِيْ', 17, 1),
  JuzInfo(16, 'Qal Alam', 'قَالَ اَلَمْ', 18, 75),
  JuzInfo(17, 'Aqtaraba', 'اِقْتَرَبَ', 21, 1),
  JuzInfo(18, 'Qadd Aflaha', 'قَدْ اَفْلَحَ', 23, 1),
  JuzInfo(19, 'Wa Qalallazina', 'وَقَالَ الَّذِيْنَ', 25, 21),
  JuzInfo(20, 'Amman Khalaq', 'اَمَّنْ خَلَقَ', 27, 56),
  JuzInfo(21, 'Utlu Ma Oohi', 'اُتْلُ مَآ اُوْحِيَ', 29, 46),
  JuzInfo(22, 'Wa Manyaqnut', 'وَمَنْ يَّقْنُتْ', 33, 31),
  JuzInfo(23, 'Wa Mali', 'وَمَا لِيَ', 36, 28),
  JuzInfo(24, 'Faman Azlam', 'فَمَنْ اَظْلَمُ', 39, 32),
  JuzInfo(25, 'Elahe Yuruddo', 'اِلَيْهِ يُرَدُّ', 41, 47),
  JuzInfo(26, "Ha'a Meem", 'حٰمٓ', 46, 1),
  JuzInfo(27, 'Qala Fama Khatbukum', 'قَالَ فَمَا خَطْبُكُمْ', 51, 31),
  JuzInfo(28, 'Qadd Sami Allah', 'قَدْ سَمِعَ اللّٰهُ', 58, 1),
  JuzInfo(29, 'Tabarakallazi', 'تَبٰرَكَ الَّذِيْ', 67, 1),
  JuzInfo(30, "Amma Yatasa'aloon", 'عَمَّ يَتَسَآءَلُوْنَ', 78, 1),
];

/// Juz number (1..30) that contains the given ayah.
int juzOf(int surah, int ayah) {
  var j = 1;
  for (final z in kJuz) {
    if (surah > z.surah || (surah == z.surah && ayah >= z.ayah)) {
      j = z.number;
    } else {
      break;
    }
  }
  return j;
}

const List<String> kJuzOrdinalAr = [
  'الأول', 'الثاني', 'الثالث', 'الرابع', 'الخامس', 'السادس', 'السابع', //
  'الثامن', 'التاسع', 'العاشر', 'الحادي عشر', 'الثاني عشر', 'الثالث عشر',
  'الرابع عشر', 'الخامس عشر', 'السادس عشر', 'السابع عشر', 'الثامن عشر',
  'التاسع عشر', 'العشرون', 'الحادي والعشرون', 'الثاني والعشرون',
  'الثالث والعشرون', 'الرابع والعشرون', 'الخامس والعشرون',
  'السادس والعشرون', 'السابع والعشرون', 'الثامن والعشرون',
  'التاسع والعشرون', 'الثلاثون',
];

const _arDigits =['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];

String arabicNum(int n) =>
    n.toString().split('').map((c) => _arDigits[int.parse(c)]).join();
