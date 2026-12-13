import 'package:flutter/foundation.dart';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/page_memory_stat.dart';

class LocalDatabase {
  LocalDatabase._();
  static final LocalDatabase instance = LocalDatabase._();

  Database? _db;
  final Map<int, PageMemoryStat> _webMemoryFallback = {};

  Future<void> init() async {
    if (kIsWeb) {
      await _seedInitialProgressIfEmpty();
      return;
    }
    if (_db != null) return;

    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'murojaah_tracker_v1.db');

    _db = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute("""
          CREATE TABLE page_stats (
            page_number INTEGER PRIMARY KEY,
            review_count INTEGER NOT NULL,
            peek_count INTEGER NOT NULL,
            last_reviewed TEXT NOT NULL,
            is_memorized INTEGER NOT NULL
          )
        """);
      },
    );

    await _seedInitialProgressIfEmpty();
  }

  Future<void> _seedInitialProgressIfEmpty() async {
    final existing = await getAllStats();
    if (existing.isNotEmpty) return;

    final samples = [
      PageMemoryStat(
        pageNumber: 1,
        reviewCount: 6,
        peekCount: 0,
        lastReviewed: DateTime.now().subtract(const Duration(days: 1)),
        isMemorized: true,
      ),
      PageMemoryStat(
        pageNumber: 2,
        reviewCount: 2,
        peekCount: 2,
        lastReviewed: DateTime.now().subtract(const Duration(days: 5)),
        isMemorized: true,
      ),
      PageMemoryStat(
        pageNumber: 604,
        reviewCount: 4,
        peekCount: 3,
        lastReviewed: DateTime.now().subtract(const Duration(days: 8)),
        isMemorized: true,
      ),
    ];

    for (final stat in samples) {
      await upsertStat(stat);
    }
  }

  Future<List<PageMemoryStat>> getAllStats() async {
    if (kIsWeb) {
      return _webMemoryFallback.values.toList()
        ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    }
    final rows = await _db!.query('page_stats', orderBy: 'page_number ASC');
    return rows.map(PageMemoryStat.fromMap).toList();
  }

  Future<PageMemoryStat> getStatForPage(int pageNumber) async {
    if (kIsWeb) {
      return _webMemoryFallback[pageNumber] ??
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
      _webMemoryFallback[stat.pageNumber] = stat;
      return;
    }
    await _db!.insert(
      'page_stats',
      stat.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
