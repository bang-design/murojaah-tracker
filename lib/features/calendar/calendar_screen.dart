import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/datasources/local_database.dart';
import '../../data/models/activity_log.dart';
import '../../data/repositories/mushaf_repository.dart';

class CalendarScreen extends StatefulWidget {
  final ValueChanged<int> onOpenPage;

  const CalendarScreen({super.key, required this.onOpenPage});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime _selectedDate = DateTime.now();
  List<ActivityLog> _allLogs = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    final logs = await LocalDatabase.instance.getAllActivityLogs();
    if (!mounted) return;
    setState(() {
      _allLogs = logs;
      _loading = false;
    });
  }

  String _monthTitle(DateTime dt) {
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    return '${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;

    final firstDayOfMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingEmpty = (firstDayOfMonth.weekday - 1) % 7;

    final logsByDate = <String, List<ActivityLog>>{};
    for (final log in _allLogs) {
      logsByDate.putIfAbsent(log.dateKey, () => []).add(log);
    }

    final selectedKey = ActivityLog.formatDateKey(_selectedDate);
    final selectedLogs = logsByDate[selectedKey] ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalender Hafalan & Murojaah'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: border),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            onPressed: () {
                              HapticHelper.lightTap();
                              setState(() {
                                _focusedMonth = DateTime(_focusedMonth.year,
                                    _focusedMonth.month - 1);
                              });
                            },
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          Text(
                            _monthTitle(_focusedMonth),
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          IconButton(
                            onPressed: () {
                              HapticHelper.lightTap();
                              setState(() {
                                _focusedMonth = DateTime(_focusedMonth.year,
                                    _focusedMonth.month + 1);
                              });
                            },
                            icon: const Icon(Icons.chevron_right_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Ahd']
                            .map(
                              (d) => Expanded(
                                child: Center(
                                  child: Text(
                                    d,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: isDark
                                          ? AppColors.darkTextSecondary
                                          : AppColors.lightTextSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 8),
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 7,
                          mainAxisSpacing: 6,
                          crossAxisSpacing: 6,
                        ),
                        itemCount: leadingEmpty + daysInMonth,
                        itemBuilder: (context, idx) {
                          if (idx < leadingEmpty) {
                            return const SizedBox.shrink();
                          }
                          final day = idx - leadingEmpty + 1;
                          final cellDate = DateTime(
                              _focusedMonth.year, _focusedMonth.month, day);
                          final key = ActivityLog.formatDateKey(cellDate);
                          final cellLogs = logsByDate[key] ?? [];
                          final isSelected = key == selectedKey;
                          final hasMemorize =
                              cellLogs.any((e) => e.isMemorize);
                          final hasMurojaah =
                              cellLogs.any((e) => !e.isMemorize);

                          return GestureDetector(
                            onTap: () {
                              HapticHelper.lightTap();
                              setState(() => _selectedDate = cellDate);
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.accentSage
                                    : cellLogs.isNotEmpty
                                        ? AppColors.accentSage
                                            .withValues(alpha: 0.1)
                                        : Colors.transparent,
                                borderRadius: BorderRadius.circular(12),
                                border: isSelected
                                    ? null
                                    : Border.all(
                                        color: cellLogs.isNotEmpty
                                            ? AppColors.accentSage
                                                .withValues(alpha: 0.35)
                                            : Colors.transparent,
                                      ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$day',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: isSelected ? Colors.white : null,
                                    ),
                                  ),
                                  if (hasMemorize || hasMurojaah)
                                    Padding(
                                      padding: const EdgeInsets.only(top: 2),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          if (hasMemorize)
                                            Container(
                                              width: 5,
                                              height: 5,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 1),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: isSelected
                                                    ? Colors.white
                                                    : AppColors.statusMutqin,
                                              ),
                                            ),
                                          if (hasMurojaah)
                                            Container(
                                              width: 5,
                                              height: 5,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 1),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: isSelected
                                                    ? Colors.amberAccent
                                                    : AppColors.accentGold,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _LegendDot(
                              color: AppColors.statusMutqin,
                              label: 'Hafalan Baru'),
                          const SizedBox(width: 16),
                          _LegendDot(
                              color: AppColors.accentGold, label: 'Murojaah'),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 18),
                Text(
                  'Riwayat Tanggal $selectedKey (${selectedLogs.length} aktivitas)',
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 10),
                if (selectedLogs.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: border),
                    ),
                    child: const Text(
                      'Tidak ada catatan hafalan atau murojaah pada tanggal ini.',
                    ),
                  )
                else
                  ...selectedLogs.map((log) {
                    final page =
                        MushafRepository.instance.getPageSync(log.pageNumber);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            log.isMemorize
                                ? Icons.bookmark_added_rounded
                                : Icons.check_circle_rounded,
                            color: log.isMemorize
                                ? AppColors.statusMutqin
                                : AppColors.accentGold,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Halaman ${log.pageNumber} • ${page.surahNameLatin}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  log.isMemorize
                                      ? 'Setoran Hafalan Baru'
                                      : 'Murojaah (${log.peekCount}x intip)',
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
                            onPressed: () => widget.onOpenPage(log.pageNumber),
                            child: const Text('Buka'),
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

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 11.5)),
      ],
    );
  }
}
