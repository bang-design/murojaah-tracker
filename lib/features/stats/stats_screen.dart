import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/datasources/local_database.dart';
import '../../data/models/activity_log.dart';
import '../../data/models/page_memory_stat.dart';
import '../../data/repositories/mushaf_repository.dart';
import 'widgets/memory_line_chart.dart';

class StatsScreen extends StatefulWidget {
  final ValueChanged<int> onSelectPageForReview;

  const StatsScreen({super.key, required this.onSelectPageForReview});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  List<PageMemoryStat> _stats = [];
  List<ActivityLog> _logs = [];
  bool _loading = true;
  int _chartMode = 0; // 0 = Tren Aktivitas 7 Hari, 1 = Kurva Skor Halaman

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    final data = await LocalDatabase.instance.getAllStats();
    final logs = await LocalDatabase.instance.getAllActivityLogs();
    if (!mounted) return;
    setState(() {
      _stats = data;
      _logs = logs;
      _loading = false;
    });
  }

  Color _colorForStrength(MemoryStrength strength) {
    return switch (strength) {
      MemoryStrength.mutqin => AppColors.statusMutqin,
      MemoryStrength.needsGuard => AppColors.statusReview,
      MemoryStrength.critical => AppColors.statusCritical,
    };
  }

  String _labelForStrength(MemoryStrength strength) {
    return switch (strength) {
      MemoryStrength.mutqin => 'Mutqin',
      MemoryStrength.needsGuard => 'Perlu Ulang',
      MemoryStrength.critical => 'Lemah',
    };
  }

  List<ChartPointItem> _build7DayActivityPoints() {
    final now = DateTime.now();
    final points = <ChartPointItem>[];

    for (int offset = 6; offset >= 0; offset--) {
      final day = now.subtract(Duration(days: offset));
      final key = ActivityLog.formatDateKey(day);
      final dayLogs = _logs.where((l) => l.dateKey == key).toList();
      final uniquePages = dayLogs.map((e) => e.pageNumber).toSet().length;
      final label = '${day.day}/${day.month}';
      points.add(
        ChartPointItem(
          label: label,
          value: uniquePages.toDouble(),
          detailText:
              'Tanggal $label: $uniquePages halaman aktif (${dayLogs.length} sesi)',
          pointColor: AppColors.accentSage,
        ),
      );
    }
    return points;
  }

  List<ChartPointItem> _buildPageScorePoints() {
    final sorted = List<PageMemoryStat>.from(_stats)
      ..sort((a, b) => a.pageNumber.compareTo(b.pageNumber));
    return sorted.map((s) {
      final pageInfo = MushafRepository.instance.getPageSync(s.pageNumber);
      return ChartPointItem(
        label: 'H.${s.pageNumber}',
        value: s.memoryScore.toDouble(),
        detailText:
            'Hal. ${s.pageNumber} (${pageInfo.surahNameLatin}) • ${s.reviewCount}x ulang',
        pointColor: _colorForStrength(s.strength),
      );
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;

    final memorizedMap = {
      for (final s in _stats.where((e) => e.isMemorized)) s.pageNumber: s
    };
    final mutqin =
        _stats.where((s) => s.strength == MemoryStrength.mutqin).length;
    final guard =
        _stats.where((s) => s.strength == MemoryStrength.needsGuard).length;
    final critical =
        _stats.where((s) => s.strength == MemoryStrength.critical).length;

    final priorityList = List<PageMemoryStat>.from(_stats)
      ..sort((a, b) => a.memoryScore.compareTo(b.memoryScore));

    final activityPoints = _build7DayActivityPoints();
    final maxActivityY = activityPoints.fold<double>(
        5.0, (prev, e) => e.value > prev ? e.value + 1 : prev);
    final scorePoints = _buildPageScorePoints();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Statistik & Peta 30 Juz'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    _SummaryChip(
                      label: 'Mutqin',
                      count: mutqin,
                      color: AppColors.statusMutqin,
                    ),
                    const SizedBox(width: 8),
                    _SummaryChip(
                      label: 'Perlu Ulang',
                      count: guard,
                      color: AppColors.statusReview,
                    ),
                    const SizedBox(width: 8),
                    _SummaryChip(
                      label: 'Lemah',
                      count: critical,
                      color: AppColors.statusCritical,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Kartu Grafik Point dengan Garis
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _chartMode == 0
                                ? 'Aktivitas harian'
                                : 'Skor hafalan per halaman',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Pilih data',
                            style: TextStyle(
                              fontSize: 11,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(
                              value: 0,
                              label: Text('Aktivitas 7 Hari'),
                            ),
                            ButtonSegment(
                              value: 1,
                              label: Text('Skor Halaman'),
                            ),
                          ],
                          selected: {_chartMode},
                          onSelectionChanged: (sel) {
                            HapticHelper.lightTap();
                            setState(() => _chartMode = sel.first);
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_chartMode == 0)
                        MemoryLineChart(
                          points: activityPoints,
                          maxY: maxActivityY,
                          valueSuffix: ' hal',
                          lineColor: AppColors.accentSage,
                          showBars: true,
                        )
                      else
                        MemoryLineChart(
                          points: scorePoints,
                          maxY: 100,
                          valueSuffix: '%',
                          lineColor: AppColors.accentGold,
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),

                // Peta 30 Juz
                const Text(
                  'Peta Kekuatan Hafalan 30 Juz',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ketuk kotak Juz untuk langsung murojaah dari awal Juz tersebut.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 5,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 8,
                    childAspectRatio: 1.0,
                  ),
                  itemCount: 30,
                  itemBuilder: (context, idx) {
                    final juz = idx + 1;
                    final start = AppConstants.juzStartPage(juz);
                    final end = AppConstants.juzEndPage(juz);
                    final totalInJuz = end - start + 1;
                    int memorizedInJuz = 0;
                    for (int p = start; p <= end; p++) {
                      if (memorizedMap.containsKey(p)) memorizedInJuz++;
                    }
                    final pct = (memorizedInJuz / totalInJuz).clamp(0.0, 1.0);
                    final hasAny = memorizedInJuz > 0;

                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => widget.onSelectPageForReview(start),
                      child: Container(
                        decoration: BoxDecoration(
                          color: hasAny
                              ? AppColors.accentSage
                                  .withValues(alpha: 0.12 + pct * 0.45)
                              : surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: hasAny ? AppColors.accentSage : border,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'Juz $juz',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: hasAny ? AppColors.accentSage : null,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '$memorizedInJuz/$totalInJuz',
                              style: TextStyle(
                                fontSize: 10,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 20),
                const Text(
                  'Daftar Halaman Prioritas Murojaah',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                if (priorityList.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: border),
                    ),
                    child: const Text(
                      'Belum ada catatan halaman. Tandai hafalan di tab Hafalan atau uji di tab Muroja\'ah.',
                    ),
                  )
                else
                  ...priorityList.map((stat) {
                    final color = _colorForStrength(stat.strength);
                    final pageInfo =
                        MushafRepository.instance.getPageSync(stat.pageNumber);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${stat.pageNumber}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: color,
                                    fontSize: 14,
                                  ),
                                ),
                                Text(
                                  '${stat.memoryScore}%',
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w600,
                                    color: color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${pageInfo.surahNameLatin} (Juz ${pageInfo.juzNumber})',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_labelForStrength(stat.strength)} • ${stat.reviewCount}x ulang • ${stat.peekCount}x peek',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () =>
                                widget.onSelectPageForReview(stat.pageNumber),
                            child: const Text("Muroja'ah"),
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
    );
  }
}

class _SummaryChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _SummaryChip({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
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
