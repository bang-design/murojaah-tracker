import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/activity_log.dart';
import '../models/page_memory_stat.dart';

class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  Database? _db;
  final Map<int, PageMemoryStat> _webStatsFallback = {};
  final List<ActivityLog> _webLogsFallback = [];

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
      version: 2,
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
