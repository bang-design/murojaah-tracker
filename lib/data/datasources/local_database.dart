import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../../core/constants/app_constants.dart';
import '../models/activity_log.dart';
import '../models/page_memory_stat.dart';

class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  Database? _db;
  final Map<int, PageMemoryStat> _webStatsFallback = {};
  final List<ActivityLog> _webLogsFallback = [];
  final Map<int, String> _webCachedPagesFallback = {};

  Future<void> init() async {
    if (kIsWeb) {
      await _seedInitialProgressIfEmpty();
      return;
    }
    if (_db != null) return;

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'murojaah_tracker_v2.db');

    _db = await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE page_stats (
            page_number INTEGER PRIMARY KEY,
            review_count INTEGER NOT NULL,
            peek_count INTEGER NOT NULL,
            last_reviewed TEXT NOT NULL,
            is_memorized INTEGER NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE activity_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            date_key TEXT NOT NULL,
            page_number INTEGER NOT NULL,
            activity_type TEXT NOT NULL,
            peek_count INTEGER NOT NULL DEFAULT 0,
            created_at TEXT NOT NULL
          )
        ''');
        await db.execute('''
          CREATE TABLE cached_mushaf_pages (
            page_number INTEGER PRIMARY KEY,
            juz_number INTEGER NOT NULL,
            payload TEXT NOT NULL,
            downloaded_at TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS activity_logs (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              date_key TEXT NOT NULL,
              page_number INTEGER NOT NULL,
              activity_type TEXT NOT NULL,
              peek_count INTEGER NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            )
          ''');
        }
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS cached_mushaf_pages (
              page_number INTEGER PRIMARY KEY,
              juz_number INTEGER NOT NULL,
              payload TEXT NOT NULL,
              downloaded_at TEXT NOT NULL
            )
          ''');
        }
      },
    );

    await _seedInitialProgressIfEmpty();
  }

  Future<void> _seedInitialProgressIfEmpty() async {
    final existing = await getAllStats();
    if (existing.isNotEmpty) return;

    final now = DateTime.now();
    final samples = [
      PageMemoryStat(
        pageNumber: 1,
        reviewCount: 6,
        peekCount: 0,
        lastReviewed: now.subtract(const Duration(days: 1)),
        isMemorized: true,
      ),
      PageMemoryStat(
        pageNumber: 2,
        reviewCount: 2,
        peekCount: 2,
        lastReviewed: now.subtract(const Duration(days: 5)),
        isMemorized: true,
      ),
      PageMemoryStat(
        pageNumber: 604,
        reviewCount: 4,
        peekCount: 3,
        lastReviewed: now.subtract(const Duration(days: 8)),
        isMemorized: true,
      ),
    ];

    for (final stat in samples) {
      await upsertStat(stat);
    }

    await insertActivityLog(ActivityLog(
      dateKey: ActivityLog.formatDateKey(now.subtract(const Duration(days: 1))),
      pageNumber: 1,
      activityType: 'murojaah',
      peekCount: 0,
      createdAt: now.subtract(const Duration(days: 1)),
    ));
    await insertActivityLog(ActivityLog(
      dateKey: ActivityLog.formatDateKey(now),
      pageNumber: 2,
      activityType: 'memorize',
      peekCount: 0,
      createdAt: now,
    ));
  }

  // ---------------- Cache Halaman Mushaf Lokal ----------------

  Future<Set<int>> getDownloadedPageNumbers() async {
    if (kIsWeb) {
      return _webCachedPagesFallback.keys.toSet();
    }
    final rows =
        await _db!.query('cached_mushaf_pages', columns: ['page_number']);
    return rows.map((r) => r['page_number'] as int).toSet();
  }

  Future<String?> getCachedPagePayload(int pageNumber) async {
    if (kIsWeb) {
      return _webCachedPagesFallback[pageNumber];
    }
    final rows = await _db!.query(
      'cached_mushaf_pages',
      columns: ['payload'],
      where: 'page_number = ?',
      whereArgs: [pageNumber],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['payload'] as String;
  }

  /// Membaca beberapa halaman sekaligus dalam 1 query SQLite untuk pre-warm RAM anti-kedip.
  Future<Map<int, String>> getCachedPagePayloads(List<int> pageNumbers) async {
    if (pageNumbers.isEmpty) return const {};
    if (kIsWeb) {
      final result = <int, String>{};
      for (final p in pageNumbers) {
        final payload = _webCachedPagesFallback[p];
        if (payload != null) result[p] = payload;
      }
      return result;
    }
    final placeholders = List.filled(pageNumbers.length, '?').join(',');
    final rows = await _db!.query(
      'cached_mushaf_pages',
      columns: ['page_number', 'payload'],
      where: 'page_number IN ($placeholders)',
      whereArgs: pageNumbers,
    );
    final result = <int, String>{};
    for (final r in rows) {
      result[r['page_number'] as int] = r['payload'] as String;
    }
    return result;
  }

  Future<void> saveCachedPagePayload(
    int pageNumber,
    int juzNumber,
    String payload,
  ) async {
    if (kIsWeb) {
      _webCachedPagesFallback[pageNumber] = payload;
      return;
    }
    await _db!.insert(
      'cached_mushaf_pages',
      {
        'page_number': pageNumber,
        'juz_number': juzNumber,
        'payload': payload,
        'downloaded_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteCachedPage(int pageNumber) async {
    if (kIsWeb) {
      _webCachedPagesFallback.remove(pageNumber);
      return;
    }
    await _db!.delete(
      'cached_mushaf_pages',
      where: 'page_number = ?',
      whereArgs: [pageNumber],
    );
  }

  Future<void> deleteCachedJuz(int juzNumber) async {
    if (kIsWeb) {
      final start = AppConstants.juzStartPage(juzNumber);
      final end = AppConstants.juzEndPage(juzNumber);
      for (int p = start; p <= end; p++) {
        _webCachedPagesFallback.remove(p);
      }
      return;
    }
    await _db!.delete(
      'cached_mushaf_pages',
      where: 'juz_number = ?',
      whereArgs: [juzNumber],
    );
  }

  Future<void> clearAllCachedPages() async {
    if (kIsWeb) {
      _webCachedPagesFallback.clear();
      return;
    }
    await _db!.delete('cached_mushaf_pages');
  }

  // ---------------- Statistik & Log Aktivitas ----------------

  Future<List<PageMemoryStat>> getAllStats() async {
    if (kIsWeb) {
      return _webStatsFallback.values.toList()
        ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    }
    final rows = await _db!.query('page_stats', orderBy: 'page_number ASC');
    return rows.map(PageMemoryStat.fromMap).toList();
  }

  Future<PageMemoryStat> getStatForPage(int pageNumber) async {
    if (kIsWeb) {
      return _webStatsFallback[pageNumber] ??
          PageMemoryStat(
            pageNumber: pageNumber,
            reviewCount: 0,
            peekCount: 0,
            lastReviewed: DateTime.now(),
            isMemorized: false,
          );
    }
    final rows = await _db!.query(
      'page_stats',
      where: 'page_number = ?',
      whereArgs: [pageNumber],
    );
    if (rows.isEmpty) {
      return PageMemoryStat(
        pageNumber: pageNumber,
        reviewCount: 0,
        peekCount: 0,
        lastReviewed: DateTime.now(),
        isMemorized: false,
      );
    }
    return PageMemoryStat.fromMap(rows.first);
  }

  Future<void> upsertStat(PageMemoryStat stat) async {
    if (kIsWeb) {
      _webStatsFallback[stat.pageNumber] = stat;
      return;
    }
    await _db!.insert(
      'page_stats',
      stat.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertActivityLog(ActivityLog log) async {
    if (kIsWeb) {
      _webLogsFallback.insert(0, log);
      return;
    }
    await _db!.insert('activity_logs', log.toMap());
  }

  Future<List<ActivityLog>> getAllActivityLogs() async {
    if (kIsWeb) {
      return List<ActivityLog>.from(_webLogsFallback);
    }
    final rows = await _db!.query('activity_logs', orderBy: 'created_at DESC');
    return rows.map(ActivityLog.fromMap).toList();
  }

  Future<List<ActivityLog>> getLogsForDateKey(String dateKey) async {
    if (kIsWeb) {
      return _webLogsFallback.where((l) => l.dateKey == dateKey).toList();
    }
    final rows = await _db!.query(
      'activity_logs',
      where: 'date_key = ?',
      whereArgs: [dateKey],
      orderBy: 'created_at DESC',
    );
    return rows.map(ActivityLog.fromMap).toList();
  }

  /// Memulihkan seluruh catatan hafalan & riwayat kalender dari cadangan Cloud/Kode
  /// dalam 1 transaksi atomik.
  Future<void> replaceAllProgress({
    required List<PageMemoryStat> stats,
    required List<ActivityLog> logs,
  }) async {
    if (kIsWeb) {
      _webStatsFallback
        ..clear()
        ..addEntries(stats.map((s) => MapEntry(s.pageNumber, s)));
      _webLogsFallback
        ..clear()
        ..addAll(logs);
      return;
    }
    await _db!.transaction((txn) async {
      await txn.delete('page_stats');
      await txn.delete('activity_logs');
      for (final s in stats) {
        await txn.insert(
          'page_stats',
          s.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
      for (final log in logs) {
        final map = log.toMap()..remove('id');
        await txn.insert('activity_logs', map);
      }
    });
  }

  Future<int> computeCurrentStreak() async {
    final logs = await getAllActivityLogs();
    if (logs.isEmpty) return 0;
    final activeDates = logs.map((e) => e.dateKey).toSet();
    int streak = 0;
    DateTime cursor = DateTime.now();
    if (!activeDates.contains(ActivityLog.formatDateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (activeDates.contains(ActivityLog.formatDateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}
