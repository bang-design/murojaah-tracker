import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/datasources/local_database.dart';
import '../../data/repositories/settings_repository.dart';

class TargetsScreen extends StatefulWidget {
  const TargetsScreen({super.key});

  @override
  State<TargetsScreen> createState() => _TargetsScreenState();
}

class _TargetsScreenState extends State<TargetsScreen> {
  late int _dailyNew;
  late int _dailyMurojaah;
  late int _totalTarget;
  int _memorizedCount = 0;

  @override
  void initState() {
    super.initState();
    final current = SettingsRepository.instance.current;
    _dailyNew = current.dailyNewPagesTarget;
    _dailyMurojaah = current.dailyMurojaahPagesTarget;
    _totalTarget = current.totalTargetPages;
    _loadProgress();
  }

  Future<void> _loadProgress() async {
    final stats = await LocalDatabase.instance.getAllStats();
    if (!mounted) return;
    setState(() {
      _memorizedCount = stats.where((s) => s.isMemorized).length;
    });
  }

  String _formatDate(DateTime dt) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Future<void> _saveTargets() async {
    HapticHelper.pageFlip();
    final current = SettingsRepository.instance.current;
    await SettingsRepository.instance.updateSettings(
      current.copyWith(
        dailyNewPagesTarget: _dailyNew,
        dailyMurojaahPagesTarget: _dailyMurojaah,
        totalTargetPages: _totalTarget,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Target hafalan & murojaah berhasil disimpan'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;

    final remainingPages = (_totalTarget - _memorizedCount).clamp(0, 604);
    final daysNeeded =
        _dailyNew > 0 ? (remainingPages / _dailyNew).ceil() : remainingPages;
    final estimatedFinishDate = DateTime.now().add(Duration(days: daysNeeded));
    final progress = (_memorizedCount / _totalTarget.clamp(1, 604)).clamp(0.0, 1.0);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Target Hafalan & Khatam'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ESTIMASI SELESAI TARGET',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.0,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentSage,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  remainingPages == 0
                      ? 'Alhamdulillah, Target Tercapai!'
                      : '${_formatDate(estimatedFinishDate)} ($daysNeeded hari lagi)',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tercapai $_memorizedCount dari $_totalTarget halaman (sisa $remainingPages halaman dengan ritme $_dailyNew hal baru/hari).',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor:
                        AppColors.accentSage.withValues(alpha: 0.14),
                    color: AppColors.accentSage,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          _StepperCard(
            title: 'Target Hafalan Baru Harian',
            subtitle: 'Jumlah halaman baru yang dihafal setiap hari',
            valueLabel: '$_dailyNew halaman / hari',
            onDecrement: _dailyNew > 1
                ? () => setState(() => _dailyNew--)
                : null,
            onIncrement: _dailyNew < 20
                ? () => setState(() => _dailyNew++)
                : null,
          ),

          const SizedBox(height: 12),

          _StepperCard(
            title: 'Target Murojaah Harian',
            subtitle: 'Jumlah halaman lama yang diulang setiap hari',
            valueLabel: '$_dailyMurojaah halaman / hari',
            onDecrement: _dailyMurojaah > 1
                ? () => setState(() => _dailyMurojaah--)
                : null,
            onIncrement: _dailyMurojaah < 40
                ? () => setState(() => _dailyMurojaah++)
                : null,
          ),

          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Target Total Hafalan',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Pilih preset Juz atau sesuaikan jumlah halaman target:',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _PresetTargetChip(
                      label: '1 Juz (20 hal)',
                      selected: _totalTarget == 20,
                      onTap: () => setState(() => _totalTarget = 20),
                    ),
                    _PresetTargetChip(
                      label: '5 Juz (100 hal)',
                      selected: _totalTarget == 100,
                      onTap: () => setState(() => _totalTarget = 100),
                    ),
                    _PresetTargetChip(
                      label: '15 Juz (302 hal)',
                      selected: _totalTarget == 302,
                      onTap: () => setState(() => _totalTarget = 302),
                    ),
                    _PresetTargetChip(
                      label: '30 Juz (604 hal)',
                      selected: _totalTarget == 604,
                      onTap: () => setState(() => _totalTarget = 604),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Slider(
                  value: _totalTarget.toDouble(),
                  min: 10,
                  max: 604,
                  activeColor: AppColors.accentSage,
                  onChanged: (v) => setState(() => _totalTarget = v.round()),
                ),
                Center(
                  child: Text(
                    '$_totalTarget Halaman (~${(_totalTarget / 20.13).toStringAsFixed(1)} Juz)',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.accentSage,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.accentSage,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
            onPressed: _saveTargets,
            icon: const Icon(Icons.save_rounded),
            label: const Text(
              'Simpan Target',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String valueLabel;
  final VoidCallback? onDecrement;
  final VoidCallback? onIncrement;

  const _StepperCard({
    required this.title,
    required this.subtitle,
    required this.valueLabel,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      fontSize: 14.5, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark
                        ? AppColors.darkTextSecondary
                        : AppColors.lightTextSecondary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  valueLabel,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentSage,
                  ),
                ),
              ],
            ),
          ),
          IconButton.filledTonal(
            onPressed: onDecrement,
            icon: const Icon(Icons.remove_rounded),
          ),
          const SizedBox(width: 6),
          IconButton.filledTonal(
            onPressed: onIncrement,
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
    );
  }
}

class _PresetTargetChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PresetTargetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.accentSage.withValues(alpha: 0.2),
      onSelected: (_) => onTap(),
    );
  }
}
