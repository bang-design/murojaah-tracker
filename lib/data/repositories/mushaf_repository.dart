import 'dart:convert';
import 'package:flutter/services.dart';
import '../datasources/local_database.dart';
import '../models/mushaf_page.dart';
import '../models/page_memory_stat.dart';

class MushafRepository {
  MushafRepository._();
  static final MushafRepository instance = MushafRepository._();

  final Map<int, MushafPage> _cachedPages = {};

  Future<void> preloadSamplePages() async {
    if (_cachedPages.isNotEmpty) return;

    // Prioritas 1: Muat dataset penuh 604 halaman Mushaf Madinah 15 baris
    try {
      final fullRaw =
          await rootBundle.loadString('assets/data/mushaf_madinah_604.json');
      final fullList = jsonDecode(fullRaw) as List<dynamic>;
      for (final item in fullList) {
        final page = MushafPage.fromJson(item as Map<String, dynamic>);
        _cachedPages[page.pageNumber] = page;
      }
      if (_cachedPages.isNotEmpty) return;
    } catch (_) {
      // Fallback ke sample jika dijalankan tanpa build script
    }

    final raw =
        await rootBundle.loadString('assets/data/sample_mushaf_pages.json');
    final list = jsonDecode(raw) as List<dynamic>;
    for (final item in list) {
      final page = MushafPage.fromJson(item as Map<String, dynamic>);
      _cachedPages[page.pageNumber] = page;
    }
  }

  /// Mengambil halaman 15 baris asli Mushaf Madinah secara instan (0ms offline)
  MushafPage getPageSync(int pageNumber) {
    if (_cachedPages.containsKey(pageNumber)) {
      return _cachedPages[pageNumber]!;
    }

    final juz = ((pageNumber - 1) ~/ 20) + 1;
    final lines = List<MushafLine>.generate(15, (index) {
      final lineNum = index + 1;
      return MushafLine(
        lineNumber: lineNum,
        text: lineNum == 1 ? 'صَفْحَةُ $pageNumber' : '',
        isHeader: lineNum == 1,
      );
    });

    return MushafPage(
      pageNumber: pageNumber,
      surahName: 'مُصْحَفُ الْمَدِينَةِ',
      surahNameLatin: 'Halaman $pageNumber',
      juzNumber: juz.clamp(1, 30),
      isRightPage: pageNumber.isOdd,
      lines: lines,
      verses: const [],
    );
  }

  /// Mencatat otomatis setiap kali user menahan layar (Hold-to-Peek) di Mode Murojaah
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

  /// Mencatat sesi murojaah selesai dan memperbarui jadwal Spaced Repetition
  Future<void> completeMurojaahSession(int pageNumber,
      {required bool resetPeeks}) async {
    final current = await LocalDatabase.instance.getStatForPage(pageNumber);
    await LocalDatabase.instance.upsertStat(
      PageMemoryStat(
        pageNumber: pageNumber,
        reviewCount: current.reviewCount + 1,
        peekCount:
            resetPeeks ? 0 : (current.peekCount > 0 ? current.peekCount - 1 : 0),
        lastReviewed: DateTime.now(),
        isMemorized: true,
      ),
    );
  }
}
