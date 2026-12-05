import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'quran_repo.dart';

class Bookmark {
  final int page;
  final String title;
  final int createdAt;
  const Bookmark(this.page, this.title, this.createdAt);

  Map<String, dynamic> toJson() => {'p': page, 't': title, 'c': createdAt};
  factory Bookmark.fromJson(Map<String, dynamic> j) =>
      Bookmark(j['p'] as int, j['t'] as String, (j['c'] as int?) ?? 0);
}

enum PageAnimation { curl, slide }

class Reciter {
  final String id; // everyayah.com folder
  final String name;
  const Reciter(this.id, this.name);
}

const List<Reciter> kReciters = [
  Reciter('Alafasy_128kbps', 'Mishary Rashid Alafasy'),
  Reciter('Abdul_Basit_Murattal_192kbps', 'Abdul Basit (Murattal)'),
  Reciter('Husary_128kbps', 'Mahmoud Khalil Al-Husary'),
  Reciter('Minshawy_Murattal_128kbps', 'Mohamed Siddiq Al-Minshawi'),
  Reciter('Abdurrahmaan_As-Sudais_192kbps', 'Abdurrahman As-Sudais'),
  Reciter('Saood_ash-Shuraym_128kbps', 'Saud Ash-Shuraim'),
  Reciter('MaherAlMuaiqly128kbps', 'Maher Al-Muaiqly'),
];

/// App-wide settings, reading position and bookmarks, persisted with
/// SharedPreferences.
class AppState extends ChangeNotifier {
  AppState._();
  static final AppState instance = AppState._();

  late SharedPreferences _p;

  int lastPage = 1;
  bool hasLastPage = false;
  bool nightMode = false;
  bool keepScreenOn = true;
  bool autoContinueAudio = true;
  PageAnimation animation = PageAnimation.curl;
  String reciterId = kReciters.first.id;
  List<Bookmark> bookmarks = [];

  Reciter get reciter =>
      kReciters.firstWhere((r) => r.id == reciterId, orElse: () => kReciters.first);

  Future<void> load() async {
    _p = await SharedPreferences.getInstance();
    hasLastPage = _p.containsKey('lastPage');
    lastPage = _p.getInt('lastPage') ?? 1;
    nightMode = _p.getBool('nightMode') ?? false;
    keepScreenOn = _p.getBool('keepScreenOn') ?? true;
    autoContinueAudio = _p.getBool('autoContinueAudio') ?? true;
    animation = PageAnimation.values[
        (_p.getInt('animation') ?? 0).clamp(0, PageAnimation.values.length - 1)];
    reciterId = _p.getString('reciter') ?? kReciters.first.id;
    final raw = _p.getString('bookmarks');
    if (raw != null) {
      try {
        bookmarks = [
          for (final b in jsonDecode(raw) as List)
            Bookmark.fromJson(b as Map<String, dynamic>)
        ];
      } catch (_) {
        bookmarks = [];
      }
    }
  }

  void setLastPage(int page) {
    if (page == lastPage && hasLastPage) return;
    lastPage = page;
    hasLastPage = true;
    _p.setInt('lastPage', page);
    notifyListeners();
  }

  void setNightMode(bool v) {
    nightMode = v;
    _p.setBool('nightMode', v);
    notifyListeners();
  }

  void setKeepScreenOn(bool v) {
    keepScreenOn = v;
    _p.setBool('keepScreenOn', v);
    notifyListeners();
  }

  void setAutoContinueAudio(bool v) {
    autoContinueAudio = v;
    _p.setBool('autoContinueAudio', v);
    notifyListeners();
  }

  void setAnimation(PageAnimation v) {
    animation = v;
    _p.setInt('animation', v.index);
    notifyListeners();
  }

  void setReciter(String id) {
    reciterId = id;
    _p.setString('reciter', id);
    notifyListeners();
  }

  // ---- Bookmarks -------------------------------------------------------

  static String defaultTitle(int page) {
    final repo = QuranRepo.instance;
    if (!repo.loaded || page < 1 || page > repo.pageCount) return 'Page $page';
    return 'Surah ${repo.pages[page - 1].surah.nameEn}';
  }

  bool isBookmarked(int page) => bookmarks.any((b) => b.page == page);

  void addBookmark(int page, {String? title}) {
    final t = (title == null || title.trim().isEmpty)
        ? defaultTitle(page)
        : title.trim();
    bookmarks = [
      Bookmark(page, t, DateTime.now().millisecondsSinceEpoch),
      ...bookmarks,
    ];
    _saveBookmarks();
  }

  void removeBookmark(Bookmark b) {
    bookmarks = bookmarks.where((x) => !identical(x, b)).toList();
    _saveBookmarks();
  }

  void removeBookmarksForPage(int page) {
    bookmarks = bookmarks.where((x) => x.page != page).toList();
    _saveBookmarks();
  }

  /// Puts a removed bookmark back at [index] (undo).
  void restoreBookmark(int index, Bookmark b) {
    bookmarks = [...bookmarks]..insert(index.clamp(0, bookmarks.length), b);
    _saveBookmarks();
  }

  void renameBookmark(Bookmark b, String title) {
    final t = title.trim().isEmpty ? defaultTitle(b.page) : title.trim();
    bookmarks = [
      for (final x in bookmarks)
        identical(x, b) ? Bookmark(x.page, t, x.createdAt) : x,
    ];
    _saveBookmarks();
  }

  void clearBookmarks() {
    bookmarks = [];
    _saveBookmarks();
  }

  void _saveBookmarks() {
    _p.setString(
        'bookmarks', jsonEncode([for (final b in bookmarks) b.toJson()]));
    notifyListeners();
  }
}
