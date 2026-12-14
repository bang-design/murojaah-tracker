class AppConstants {
  static const String appName = 'Murojaah Tracker';
  static const String appVersion = '2.1.0';
  static const int totalMushafPages = 604;
  static const int totalJuz = 30;
  static const int linesPerPage = 15;
  static const double defaultBlurSigma = 7.5;
  static const double minZoomScale = 1.0;
  static const double maxZoomScale = 3.0;

  static const List<int> juzStartPages = [
    1, 22, 42, 62, 82, 102, 121, 142, 162, 182,
    201, 222, 242, 262, 282, 302, 322, 342, 362, 382,
    402, 422, 442, 462, 482, 502, 522, 542, 562, 582,
  ];

  static int juzStartPage(int juz) => juzStartPages[(juz - 1).clamp(0, 29)];

  static int juzEndPage(int juz) {
    if (juz >= 30) return totalMushafPages;
    return juzStartPages[juz] - 1;
  }

  static int juzForPage(int page) {
    for (int i = juzStartPages.length - 1; i >= 0; i--) {
      if (page >= juzStartPages[i]) return i + 1;
    }
    return 1;
  }
}
