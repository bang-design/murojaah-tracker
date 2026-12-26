import 'dart:collection';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import '../datasources/local_database.dart';
import '../models/activity_log.dart';
import '../models/mushaf_page.dart';
import '../models/page_memory_stat.dart';
import 'settings_repository.dart';

class MushafRepository {
  MushafRepository._();
  static final MushafRepository instance = MushafRepository._();

  static const int _maxRamPages = 40;
  static const int _indonesianTranslationId = 33;
  final LinkedHashMap<int, MushafPage> _ramCache = LinkedHashMap();
  final Set<int> _prewarmingPages = <int>{};
  final Map<int, Map<String, String>> _chaptersCache = {};
  Map<int, Map<String, dynamic>>? _bundledFallbackMap;

  final ValueNotifier<Set<int>> downloadedPagesNotifier =
      ValueNotifier<Set<int>>(<int>{});

  Set<int> get downloadedPages => downloadedPagesNotifier.value;

  bool isPageDownloaded(int pageNumber) =>
      downloadedPagesNotifier.value.contains(pageNumber);

  int totalPagesInJuz(int juz) =>
      AppConstants.juzEndPage(juz) - AppConstants.juzStartPage(juz) + 1;

  int downloadedCountInJuz(int juz) {
    final start = AppConstants.juzStartPage(juz);
    final end = AppConstants.juzEndPage(juz);
    int count = 0;
    for (int p = start; p <= end; p++) {
      if (isPageDownloaded(p)) count++;
    }
    return count;
  }

  bool isJuzDownloaded(int juz) =>
      downloadedCountInJuz(juz) == totalPagesInJuz(juz);

  void _putRamCache(MushafPage page) {
    _ramCache.remove(page.pageNumber);
    _ramCache[page.pageNumber] = page;
    while (_ramCache.length > _maxRamPages) {
      _ramCache.remove(_ramCache.keys.first);
    }
  }

  /// Hanya membaca daftar indeks halaman yang sudah diunduh ke cache lokal
  /// sehingga startup sangat ringan dan tidak merender semua 604 halaman di RAM.
  Future<void> preloadSamplePages() async {
    final savedPages = await LocalDatabase.instance.getDownloadedPageNumbers();
    downloadedPagesNotifier.value = savedPages;

    final lastPage = SettingsRepository.instance.current.lastOpenedPage;
    await prewarmAround(lastPage, radius: 2);
  }

  /// Baca halaman secara sinkron langsung dari RAM (0 ms, anti-kedip).
  MushafPage? getCachedPageSync(int pageNumber) => _ramCache[pageNumber];

  /// Muat diam-diam halaman di sekitar [centerPage] dari SQLite ke RAM dalam 1 query batch
  /// agar geseran kiri-kanan tampil instan pada frame pertama tanpa spinner/kedipan.
  Future<void> prewarmAround(int centerPage, {int radius = 2}) async {
    final downloaded = downloadedPagesNotifier.value;
    if (downloaded.isEmpty) return;

    final toLoad = <int>[];
    for (int offset = -radius; offset <= radius; offset++) {
      final p = centerPage + offset;
      if (p < 1 || p > AppConstants.totalMushafPages) continue;
      if (downloaded.contains(p) &&
          !_ramCache.containsKey(p) &&
          !_prewarmingPages.contains(p)) {
        toLoad.add(p);
      }
    }
    if (toLoad.isEmpty) return;

    _prewarmingPages.addAll(toLoad);
    try {
      final payloads = await LocalDatabase.instance.getCachedPagePayloads(toLoad);
      for (final entry in payloads.entries) {
        if (entry.value.isEmpty) continue;
        final decoded = jsonDecode(entry.value) as Map<String, dynamic>;
        _putRamCache(MushafPage.fromJson(decoded));
      }
    } catch (_) {
      // Abaikan jika gagal pre-warm; halaman tetap dimuat on-demand saat dibuka
    } finally {
      _prewarmingPages.removeAll(toLoad);
    }
  }

  Future<MushafPage?> loadCachedPage(int pageNumber) async {
    if (_ramCache.containsKey(pageNumber)) {
      final hit = _ramCache.remove(pageNumber)!;
      _ramCache[pageNumber] = hit;
      return hit;
    }

    final payload = await LocalDatabase.instance.getCachedPagePayload(pageNumber);
    if (payload == null || payload.isEmpty) return null;

    final decoded = jsonDecode(payload) as Map<String, dynamic>;
    final page = MushafPage.fromJson(decoded);
    _putRamCache(page);
    return page;
  }

  MushafPage getPageSync(int pageNumber) {
    if (_ramCache.containsKey(pageNumber)) {
      return _ramCache[pageNumber]!;
    }

    final juz = AppConstants.juzForPage(pageNumber);
    final lines = List<MushafLine>.generate(15, (index) {
      return MushafLine(lineNumber: index + 1, text: '');
    });

    return MushafPage(
      pageNumber: pageNumber,
      surahName: 'مُصْحَفُ الْمَدِينَةِ',
      surahNameLatin: 'Halaman $pageNumber',
      juzNumber: juz,
      isRightPage: pageNumber.isOdd,
      lines: lines,
      verses: const [],
    );
  }

  Future<void> _ensureChaptersLoaded() async {
    if (_chaptersCache.isNotEmpty) return;
    try {
      final res = await http
          .get(Uri.parse('https://api.quran.com/api/v4/chapters?language=id'))
          .timeout(const Duration(seconds: 15));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final list = decoded['chapters'] as List<dynamic>? ?? const [];
        for (final item in list) {
          final map = item as Map<String, dynamic>;
          _chaptersCache[map['id'] as int] = {
            'name_arabic': (map['name_arabic'] as String? ?? '').trim(),
            'name_simple': (map['name_simple'] as String? ?? '').trim(),
          };
        }
      }
    } catch (_) {
      // Tetap lanjutkan jika metadata surah gagal sementara
    }
  }

  String _toArabicIndicDigits(String raw, int fallbackNum) {
    const ascii = '0123456789';
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    final buf = StringBuffer();
    for (final ch in raw.split('')) {
      final idx = ascii.indexOf(ch);
      if (idx != -1) {
        buf.write(arabic[idx]);
      } else if (arabic.contains(ch)) {
        buf.write(ch);
      }
    }
    if (buf.isEmpty) {
      return fallbackNum
          .toString()
          .split('')
          .map((c) => arabic[ascii.indexOf(c)])
          .join();
    }
    return buf.toString();
  }

  String _translationForVerse(Map<String, dynamic> verse) {
    final translations = verse['translations'] as List<dynamic>? ?? const [];
    for (final item in translations) {
      if (item is! Map<String, dynamic> ||
          item['resource_id'] != _indonesianTranslationId) {
        continue;
      }
      return ((item['text'] as String?) ?? '')
          .replaceAll(
            RegExp(r'<sup\b[^>]*>.*?</sup>', caseSensitive: false),
            '',
          )
          .replaceAll(RegExp(r'<[^>]*>'), '')
          .replaceAll('&nbsp;', ' ')
          .replaceAll('&amp;', '&')
          .replaceAll('&quot;', '"')
          .replaceAll('&#39;', "'")
          .trim();
    }
    return '';
  }

  Future<MushafPage?> _tryLoadFromBundledAsset(int pageNumber) async {
    try {
      if (_bundledFallbackMap == null) {
        String raw;
        try {
          raw = await rootBundle
              .loadString('assets/data/mushaf_madinah_604.json');
        } catch (_) {
          raw = await rootBundle
              .loadString('assets/data/sample_mushaf_pages.json');
        }
        final decoded = jsonDecode(raw) as List<dynamic>;
        _bundledFallbackMap = {
          for (final item in decoded)
            (item as Map<String, dynamic>)['pageNumber'] as int: item,
        };
      }
      final rawPage = _bundledFallbackMap?[pageNumber];
      if (rawPage == null) return null;
      return MushafPage.fromJson(rawPage);
    } catch (_) {
      return null;
    }
  }

  /// Mengunduh 1 halaman dari server Quran.com lalu menyimpannya permanen ke cache SQLite lokal.
  /// Jika sedang tidak ada internet namun aset bundel tersedia di APK, otomatis mengambil dari bundel.
  Future<MushafPage> downloadPage(
    int pageNumber, {
    bool requireTranslation = false,
  }) async {
    MushafPage? downloaded;

    try {
      await _ensureChaptersLoaded();
      final uri = Uri.parse(
        'https://api.quran.com/api/v4/verses/by_page/$pageNumber'
        '?words=true&word_fields=text_qpc_hafs,text_uthmani,line_number'
        '&translations=$_indonesianTranslationId&per_page=50',
      );
      final res = await http.get(uri).timeout(const Duration(seconds: 20));
      if (res.statusCode == 200) {
        downloaded = _parseQuranApiPage(
          pageNumber,
          jsonDecode(res.body) as Map<String, dynamic>,
        );
      }
    } catch (_) {
      downloaded = null;
    }

    if (downloaded == null && !requireTranslation) {
      downloaded = await _tryLoadFromBundledAsset(pageNumber);
    }
    if (downloaded == null) {
      throw Exception(
        'Gagal mengunduh Halaman $pageNumber. Pastikan koneksi internet aktif.',
      );
    }
    if (requireTranslation &&
        !downloaded.verses.any(
          (verse) => verse.translation.trim().isNotEmpty,
        )) {
      throw StateError('Terjemah tidak tersedia dari server.');
    }

    await LocalDatabase.instance.saveCachedPagePayload(
      pageNumber,
      downloaded.juzNumber,
      jsonEncode(downloaded.toJson()),
    );
    _putRamCache(downloaded);

    final nextSet = Set<int>.from(downloadedPagesNotifier.value)
      ..add(pageNumber);
    downloadedPagesNotifier.value = nextSet;
    return downloaded;
  }

  MushafPage _parseQuranApiPage(int pageNum, Map<String, dynamic> data) {
    final versesRaw = data['verses'] as List<dynamic>? ?? const [];
    final lineWords = {for (int i = 1; i <= 15; i++) i: <String>[]};
    final headersByLine = <int, String>{};
    final bismillahLines = <int>{};
    final rasulByLine = <int, List<RasulAyatMarker>>{};
    final versesAudio = <MushafVerseAudio>[];
    final surahsOnPage = <int>[];
    int juzNum = AppConstants.juzForPage(pageNum);

    for (final raw in versesRaw) {
      final v = raw as Map<String, dynamic>;
      juzNum = (v['juz_number'] as int?) ?? juzNum;
      final verseKey = (v['verse_key'] as String? ?? '1:1').split(':');
      final surahNum = int.tryParse(verseKey[0]) ?? 1;
      final ayahNum =
          int.tryParse(verseKey.length > 1 ? verseKey[1] : '1') ?? 1;

      if (!surahsOnPage.contains(surahNum)) surahsOnPage.add(surahNum);

      final words = v['words'] as List<dynamic>? ?? const [];
      final ayahParts = <String>[];
      int? firstWordLine;
      final firstTwoWords = <String>[];

      for (final rw in words) {
        final w = rw as Map<String, dynamic>;
        final lnum = w['line_number'] as int?;
        final txt = ((w['text_qpc_hafs'] as String?) ??
                (w['text_uthmani'] as String?) ??
                '')
            .trim();
        final charType = w['char_type_name'] as String? ?? 'word';
        final pos = w['position'] as int? ?? 0;

        if (txt.isEmpty) continue;
        final String token;
        if (charType == 'end') {
          token = _toArabicIndicDigits(txt, ayahNum);
        } else {
          token = txt;
          ayahParts.add(txt);
          if (firstTwoWords.length < 2) firstTwoWords.add(txt);
        }

        if (lnum != null && lnum >= 1 && lnum <= 15) {
          lineWords[lnum]!.add(token);
          if (pos == 1) firstWordLine = lnum;
        }
      }

      if (ayahNum == 1 && firstWordLine != null) {
        final ch = _chaptersCache[surahNum];
        final title = 'سُورَةُ ${ch?['name_arabic'] ?? ''}'.trim();
        if (surahNum == 1 || surahNum == 9) {
          final hdr = firstWordLine - 1;
          if (hdr >= 1 && hdr <= 15) headersByLine[hdr] = title;
        } else {
          final hdr = firstWordLine - 2;
          final bis = firstWordLine - 1;
          if (hdr >= 1 && hdr <= 15) headersByLine[hdr] = title;
          if (bis >= 1 && bis <= 15) bismillahLines.add(bis);
        }
      }

      // Simpan SEMUA Ra'sul Ayat di baris yang sama (termasuk 2-3 ayat sebaris)
      if (firstWordLine != null && firstTwoWords.isNotEmpty) {
        final snippet = '${firstTwoWords.join(' ')}...';
        rasulByLine.putIfAbsent(firstWordLine, () => <RasulAyatMarker>[]).add(
              RasulAyatMarker(ayah: ayahNum, snippet: snippet),
            );
      }

      final sPad = surahNum.toString().padLeft(3, '0');
      final aPad = ayahNum.toString().padLeft(3, '0');
      versesAudio.add(
        MushafVerseAudio(
          ayah: ayahNum,
          surah: surahNum,
          arabic: ayahParts.join(' '),
          translation: _translationForVerse(v),
          audioUrl: 'https://everyayah.com/data/Alafasy_128kbps/$sPad$aPad.mp3',
        ),
      );
    }

    final linesOut = List<MushafLine>.generate(15, (idx) {
      final lnum = idx + 1;
      if (headersByLine.containsKey(lnum)) {
        return MushafLine(
          lineNumber: lnum,
          text: headersByLine[lnum]!,
          isHeader: true,
        );
      }
      if (bismillahLines.contains(lnum)) {
        return MushafLine(
          lineNumber: lnum,
          text: 'بِسْمِ ٱللَّهِ ٱلرَّحْمَٰنِ ٱلرَّحِيمِ',
          isBismillah: true,
        );
      }
      return MushafLine(
        lineNumber: lnum,
        text: lineWords[lnum]!.join(' '),
        rasulAyatList: rasulByLine[lnum] ?? const [],
      );
    });

    final arabicNames = <String>[];
    final latinNames = <String>[];
    for (final sid in surahsOnPage) {
      final ch = _chaptersCache[sid];
      if ((ch?['name_arabic'] ?? '').isNotEmpty) {
        arabicNames.add('سُورَةُ ${ch!['name_arabic']}');
      }
      if ((ch?['name_simple'] ?? '').isNotEmpty) {
        latinNames.add(ch!['name_simple']!);
      }
    }

    return MushafPage(
      pageNumber: pageNum,
      surahName:
          arabicNames.isEmpty ? 'القرآن الكريم' : arabicNames.join(' • '),
      surahNameLatin:
          latinNames.isEmpty ? 'Halaman $pageNum' : latinNames.join(', '),
      juzNumber: juzNum,
      isRightPage: pageNum.isOdd,
      lines: linesOut,
      verses: versesAudio,
    );
  }

  Future<void> downloadJuz(
    int juz, {
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final start = AppConstants.juzStartPage(juz);
    final end = AppConstants.juzEndPage(juz);
    final total = end - start + 1;
    int done = 0;

    for (int p = start; p <= end; p++) {
      if (isCancelled?.call() == true) break;
      if (!isPageDownloaded(p)) {
        await downloadPage(p);
      }
      done++;
      onProgress?.call(done, total);
    }
  }

  Future<void> downloadAllJuz({
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    const total = AppConstants.totalMushafPages;
    int done = 0;
    for (int p = 1; p <= total; p++) {
      if (isCancelled?.call() == true) break;
      if (!isPageDownloaded(p)) {
        await downloadPage(p);
      }
      done++;
      onProgress?.call(done, total);
    }
  }

  Future<void> deleteJuzCache(int juz) async {
    await LocalDatabase.instance.deleteCachedJuz(juz);
    final start = AppConstants.juzStartPage(juz);
    final end = AppConstants.juzEndPage(juz);
    final nextSet = Set<int>.from(downloadedPagesNotifier.value);
    for (int p = start; p <= end; p++) {
      _ramCache.remove(p);
      nextSet.remove(p);
    }
    downloadedPagesNotifier.value = nextSet;
  }

  Future<void> clearAllCache() async {
    await LocalDatabase.instance.clearAllCachedPages();
    _ramCache.clear();
    downloadedPagesNotifier.value = <int>{};
  }

  Future<void> markPageMemorized(
    int pageNumber, {
    required bool isMemorized,
  }) async {
    final current = await LocalDatabase.instance.getStatForPage(pageNumber);
    final now = DateTime.now();
    await LocalDatabase.instance.upsertStat(
      PageMemoryStat(
        pageNumber: pageNumber,
        reviewCount: isMemorized
            ? (current.reviewCount == 0 ? 1 : current.reviewCount)
            : current.reviewCount,
        peekCount: current.peekCount,
        lastReviewed: now,
        isMemorized: isMemorized,
      ),
    );
    if (isMemorized) {
      await LocalDatabase.instance.insertActivityLog(
        ActivityLog(
          dateKey: ActivityLog.formatDateKey(now),
          pageNumber: pageNumber,
          activityType: 'memorize',
          peekCount: 0,
          createdAt: now,
        ),
      );
    }
  }

  Future<void> recordPeek(int pageNumber) async {
    final current = await LocalDatabase.instance.getStatForPage(pageNumber);
    await LocalDatabase.instance.upsertStat(
      PageMemoryStat(
        pageNumber: pageNumber,
        reviewCount: current.reviewCount,
        peekCount: current.peekCount + 1,
        lastReviewed: current.lastReviewed,
        isMemorized: true,
      ),
    );
  }

  Future<void> completeMurojaahSession(
    int pageNumber, {
    required bool resetPeeks,
    int sessionPeeks = 0,
  }) async {
    final current = await LocalDatabase.instance.getStatForPage(pageNumber);
    final now = DateTime.now();
    await LocalDatabase.instance.upsertStat(
      PageMemoryStat(
        pageNumber: pageNumber,
        reviewCount: current.reviewCount + 1,
        peekCount:
            resetPeeks ? 0 : (current.peekCount > 0 ? current.peekCount - 1 : 0),
        lastReviewed: now,
        isMemorized: true,
      ),
    );
    await LocalDatabase.instance.insertActivityLog(
      ActivityLog(
        dateKey: ActivityLog.formatDateKey(now),
        pageNumber: pageNumber,
        activityType: 'murojaah',
        peekCount: sessionPeeks,
        createdAt: now,
      ),
    );
  }
}
