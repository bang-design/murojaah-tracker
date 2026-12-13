import 'dart:convert';
import 'package:flutter/services.dart';
import '../../core/constants/app_constants.dart';
import '../datasources/local_database.dart';
import '../models/activity_log.dart';
import '../models/mushaf_page.dart';
import '../models/page_memory_stat.dart';

class MushafRepository {
  MushafRepository._();
  static final MushafRepository instance = MushafRepository._();

  final Map<int, MushafPage> _cachedPages = {};

  Future<void> preloadSamplePages() async {
    if (_cachedPages.isNotEmpty) return;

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

  MushafPage getPageSync(int pageNumber) {
    if (_cachedPages.containsKey(pageNumber)) {
      return _cachedPages[pageNumber]!;
    }

    final juz = AppConstants.juzForPage(pageNumber);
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
      juzNumber: juz,
      isRightPage: pageNumber.isOdd,
      lines: lines,
      verses: const [],
    );
  }

  Future<void> markPageMemorized(int pageNumber, {required bool isMemorized}) async {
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
