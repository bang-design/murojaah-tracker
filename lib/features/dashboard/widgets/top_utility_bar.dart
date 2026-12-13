import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_theme.dart';

class TopUtilityBar extends StatelessWidget {
  final int currentPage;
  final VoidCallback onOpenStats;
  final VoidCallback onOpenAiCoach;
  final VoidCallback onOpenPageJump;

  const TopUtilityBar({
    super.key,
    required this.currentPage,
    required this.onOpenStats,
    required this.onOpenAiCoach,
    required this.onOpenPageJump,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateLabel = DateFormat('d MMM yyyy').format(DateTime.now());

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            // Tanggal & Lompat Halaman
            GestureDetector(
              onTap: onOpenPageJump,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkPaperBorder
                        : AppColors.lightPaperBorder,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Hal. $currentPage',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accentSage,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '• $dateLabel',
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
            ),
            const Spacer(),

            // Tombol Statistik Progresif
            IconButton.filledTonal(
              style: IconButton.styleFrom(
                backgroundColor:
                    isDark ? AppColors.darkSurface : AppColors.lightSurface,
              ),
              onPressed: onOpenStats,
              icon: const Icon(Icons.insights_rounded, size: 20),
              tooltip: 'Statistik Hafalan',
            ),
            const SizedBox(width: 6),

            // Tombol AI Murojaah Coach
            IconButton.filledTonal(
              style: IconButton.styleFrom(
                backgroundColor: AppColors.accentSage.withValues(alpha: 0.14),
                foregroundColor: AppColors.accentSage,
              ),
              onPressed: onOpenAiCoach,
              icon: const Icon(Icons.auto_awesome_rounded, size: 20),
              tooltip: 'AI Coach',
            ),
          ],
        ),
      ),
    );
  }
}
