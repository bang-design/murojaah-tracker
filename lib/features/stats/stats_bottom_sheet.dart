import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/datasources/local_database.dart';
import '../../data/models/page_memory_stat.dart';

class StatsBottomSheet extends StatelessWidget {
  final ValueChanged<int> onJumpToPage;

  const StatsBottomSheet({super.key, required this.onJumpToPage});

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.72,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      expand: false,
      builder: (context, scrollController) {
        return FutureBuilder<List<PageMemoryStat>>(
          future: LocalDatabase.instance.getAllStats(),
          builder: (context, snapshot) {
            final stats = snapshot.data ?? [];
            final mutqinCount = stats
                .where((e) => e.strength == MemoryStrength.mutqin)
                .length;
            final guardCount = stats
                .where((e) => e.strength == MemoryStrength.needsGuard)
                .length;
            final criticalCount = stats
                .where((e) => e.strength == MemoryStrength.critical)
                .length;

            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: ListView(
                controller: scrollController,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Statistik & Kekuatan Hafalan',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 16),

                  // 3 Ringkasan Kekuatan Memori
                  Row(
                    children: [
                      _StatPill(
                        label: 'Mutqin',
                        count: mutqinCount,
                        color: AppColors.statusMutqin,
                      ),
                      const SizedBox(width: 10),
                      _StatPill(
                        label: 'Perlu Dijaga',
                        count: guardCount,
                        color: AppColors.statusReview,
                      ),
                      const SizedBox(width: 10),
                      _StatPill(
                        label: 'Titik Rawan',
                        count: criticalCount,
                        color: AppColors.statusCritical,
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Riwayat Halaman & Deteksi Peek',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),

                  ...stats.map((item) {
                    final color = switch (item.strength) {
                      MemoryStrength.mutqin => AppColors.statusMutqin,
                      MemoryStrength.needsGuard => AppColors.statusReview,
                      MemoryStrength.critical => AppColors.statusCritical,
                    };
                    final label = switch (item.strength) {
                      MemoryStrength.mutqin => 'Mutqin',
                      MemoryStrength.needsGuard => 'Perlu Dijaga',
                      MemoryStrength.critical => 'Kritis',
                    };

                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                      leading: CircleAvatar(
                        backgroundColor: color.withValues(alpha: 0.15),
                        child: Text(
                          '${item.pageNumber}',
                          style: TextStyle(
                            color: color,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      title: Text('Halaman ${item.pageNumber}'),
                      subtitle: Text(
                        '${item.reviewCount}x murojaah • ${item.peekCount}x peek',
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          label,
                          style: TextStyle(
                            color: color,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      onTap: () {
                        Navigator.pop(context);
                        onJumpToPage(item.pageNumber);
                      },
                    );
                  }),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _StatPill({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
