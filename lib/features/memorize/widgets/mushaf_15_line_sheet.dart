import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/quran_text_sanitizer.dart';
import '../../../data/models/mushaf_page.dart';
import '../../../data/models/user_settings.dart';
import '../../../data/repositories/settings_repository.dart';

class Mushaf15LineSheet extends StatelessWidget {
  final MushafPage page;
  final int? highlightedLine;
  final ValueChanged<int>? onLineTap;

  const Mushaf15LineSheet({
    super.key,
    required this.page,
    this.highlightedLine,
    this.onLineTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final paperColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    // Halaman ganjil = sisi kanan mushaf (jilid/spine di kiri)
    // Halaman genap = sisi kiri mushaf (jilid/spine di kanan)
    final isRightPage = page.pageNumber.isOdd;

    return ValueListenableBuilder<UserSettings>(
      valueListenable: SettingsRepository.instance.notifier,
      builder: (context, settings, _) {
        final showSifr = settings.showSifrMarks;

        return Container(
          decoration: BoxDecoration(
            color: paperColor,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: 1.4),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(19),
            child: Stack(
              children: [
                // Bayangan lipatan jilid (spine) otomatis sesuai ganjil/genap
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: isRightPage ? 0 : null,
                  right: isRightPage ? null : 0,
                  width: 22,
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: isRightPage
                              ? Alignment.centerLeft
                              : Alignment.centerRight,
                          end: isRightPage
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          colors: [
                            Colors.black
                                .withValues(alpha: isDark ? 0.32 : 0.08),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'الجزء ${page.juzNumber}',
                            textDirection: TextDirection.rtl,
                            style: AppTypography.quranStyle(
                              fontSize: 13,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color:
                                  AppColors.accentSage.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${page.pageNumber} • ${isRightPage ? "Kanan" : "Kiri"}',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.accentSage,
                              ),
                            ),
                          ),
                          Flexible(
                            child: Text(
                              page.surahName,
                              textDirection: TextDirection.rtl,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.quranStyle(
                                fontSize: 14,
                                color: textColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Divider(height: 10, thickness: 0.9, color: borderColor),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border.all(
                              color:
                                  AppColors.accentSage.withValues(alpha: 0.28),
                              width: 0.9,
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          child: Column(
                            children: page.lines.map((line) {
                              final isDimmed = highlightedLine != null &&
                                  highlightedLine != line.lineNumber &&
                                  !line.isHeader &&
                                  !line.isBismillah;
                              final isFocused =
                                  highlightedLine == line.lineNumber;
                              final displayLineText = QuranTextSanitizer.format(
                                line.text,
                                showSifrMarks: showSifr,
                              );

                              return Expanded(
                                child: GestureDetector(
                                  onTap: onLineTap != null &&
                                          !line.isHeader &&
                                          !line.isBismillah
                                      ? () => onLineTap!(line.lineNumber)
                                      : null,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    width: double.infinity,
                                    alignment: Alignment.center,
                                    margin: line.isHeader
                                        ? const EdgeInsets.symmetric(
                                            vertical: 1.5)
                                        : EdgeInsets.zero,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6),
                                    decoration: BoxDecoration(
                                      color: isFocused
                                          ? AppColors.accentSage
                                              .withValues(alpha: 0.14)
                                          : line.isHeader
                                              ? AppColors.accentSage
                                                  .withValues(alpha: 0.09)
                                              : Colors.transparent,
                                      borderRadius: BorderRadius.circular(7),
                                      border: line.isHeader
                                          ? Border.all(
                                              color: AppColors.accentSage
                                                  .withValues(alpha: 0.38),
                                              width: 0.9,
                                            )
                                          : null,
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        displayLineText.isEmpty
                                            ? ' '
                                            : displayLineText,
                                        textDirection: TextDirection.rtl,
                                        textAlign: TextAlign.center,
                                        style: AppTypography.quranStyle(
                                          fontSize: line.isHeader
                                              ? 18
                                              : line.isBismillah
                                                  ? 19
                                                  : 23,
                                          height: 1.38,
                                          color: isDimmed
                                              ? textColor.withValues(
                                                  alpha: 0.24)
                                              : textColor,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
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
    );
  }
}
