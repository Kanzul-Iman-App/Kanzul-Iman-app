/// Fixed virtual geometry of a Mushaf page. Every page is laid out in this
/// coordinate space and scaled to the screen, so pagination is identical on
/// every device. The pagination tool (test/tools/paginate_test.dart) uses the
/// same constants to measure words.
class MushafLayout {
  static const String fontFamily = 'DigitalKhatt';

  static const double pageW = 1000;
  static const double pageH = 1890;

  /// Header strip (juz name / page number / surah name).
  static const double headerH = 96;

  /// Right margin that carries the vertical juz label.
  static const double sideMargin = 84;

  static const double frameLeft = 16;
  static const double frameTop = headerH;
  static const double frameRight = pageW - sideMargin;
  static const double frameBottom = pageH - 14;

  /// Thickness of the ornamental border band.
  static const double border = 24;

  static const double textLeft = frameLeft + border;
  static const double textRight = frameRight - border;
  static const double textTop = frameTop + border;
  static const double textBottom = frameBottom - border;

  static const int linesPerPage = 13;
  static const double lineH = (textBottom - textTop) / linesPerPage;

  /// Horizontal padding inside a text line.
  static const double linePad = 12;
  static const double lineWidth = textRight - textLeft - 2 * linePad;

  static const double fontSize = 58;
  static const double minGap = 14;
}
