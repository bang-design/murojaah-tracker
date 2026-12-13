enum MemoryStrength {
  mutqin,
  needsGuard,
  critical,
}

class PageMemoryStat {
  final int pageNumber;
  final int reviewCount;
  final int peekCount;
  final DateTime lastReviewed;
  final bool isMemorized;

  const PageMemoryStat({
    required this.pageNumber,
    required this.reviewCount,
    required this.peekCount,
    required this.lastReviewed,
    required this.isMemorized,
  });

  MemoryStrength get strength {
    final daysSinceReview = DateTime.now().difference(lastReviewed).inDays;
    if (peekCount >= 3 || daysSinceReview > 10) {
      return MemoryStrength.critical;
    }
    if (peekCount >= 1 || daysSinceReview > 4 || reviewCount < 2) {
      return MemoryStrength.needsGuard;
    }
    return MemoryStrength.mutqin;
  }

  int get memoryScore {
    final daysSinceReview = DateTime.now().difference(lastReviewed).inDays;
    int score = 70 + (reviewCount * 6).clamp(0, 30);
    score -= peekCount * 14;
    score -= (daysSinceReview * 3).clamp(0, 40);
    return score.clamp(10, 100);
  }

  Map<String, dynamic> toMap() {
    return {
      'page_number': pageNumber,
      'review_count': reviewCount,
      'peek_count': peekCount,
      'last_reviewed': lastReviewed.toIso8601String(),
      'is_memorized': isMemorized ? 1 : 0,
    };
  }

  factory PageMemoryStat.fromMap(Map<String, dynamic> map) {
    return PageMemoryStat(
      pageNumber: map['page_number'] as int,
      reviewCount: map['review_count'] as int,
      peekCount: map['peek_count'] as int,
      lastReviewed: DateTime.parse(map['last_reviewed'] as String),
      isMemorized: (map['is_memorized'] as int) == 1,
    );
  }
}
