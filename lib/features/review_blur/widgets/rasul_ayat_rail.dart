import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/quran_text_sanitizer.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/models/mushaf_page.dart';

class RasulAyatRail extends StatelessWidget {
  final MushafPage page;

  const RasulAyatRail({super.key, required this.page});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;

    return Container(
      width: 96,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border, width: 1.2),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
      child: Column(
        children: [
          Text(
            'رأس الآية',
            style: AppTypography.quranStyle(
              fontSize: 12,
              color: AppColors.accentSage,
            ),
          ),
          Divider(height: 10, thickness: 0.9, color: border),
          Expanded(
            child: Column(
              children: page.lines.map((line) {
                final marker = line.rasulAyat;
                return Expanded(
                  child: Container(
                    alignment: Alignment.centerRight,
                    child: marker == null
                        ? const SizedBox.shrink()
                        : Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color:
                                  AppColors.accentSage.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              textDirection: TextDirection.rtl,
                              children: [
                                Container(
                                  width: 15,
                                  height: 15,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppColors.accentSage,
                                      width: 1.1,
                                    ),
                                  ),
                                  child: Text(
                                    '${marker.ayah}',
                                    style: const TextStyle(
                                      fontSize: 8.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.accentSage,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    QuranTextSanitizer.format(
                                      marker.snippet,
                                      showSifrMarks: SettingsRepository
                                          .instance.current.showSifrMarks,
                                    ),
                                    textDirection: TextDirection.rtl,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTypography.quranStyle(
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
