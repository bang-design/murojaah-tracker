class ActivityLog {
  final int? id;
  final String dateKey;
  final int pageNumber;
  final String activityType;
  final int peekCount;
  final DateTime createdAt;

  const ActivityLog({
    this.id,
    required this.dateKey,
    required this.pageNumber,
    required this.activityType,
    this.peekCount = 0,
    required this.createdAt,
  });

  bool get isMemorize => activityType == 'memorize';

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'date_key': dateKey,
      'page_number': pageNumber,
      'activity_type': activityType,
      'peek_count': peekCount,
      'created_at': createdAt.toIso8601String(),
    };
  }

  factory ActivityLog.fromMap(Map<String, dynamic> map) {
    return ActivityLog(
      id: map['id'] as int?,
      dateKey: map['date_key'] as String,
      pageNumber: map['page_number'] as int,
      activityType: map['activity_type'] as String,
      peekCount: map['peek_count'] as int? ?? 0,
      createdAt: DateTime.parse(map['created_at'] as String),
    );
  }

  static String formatDateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
