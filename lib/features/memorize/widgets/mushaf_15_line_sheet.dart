import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/mushaf_page.dart';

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

    return Container(
      decoration: BoxDecoration(
        color: paperColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Column(
        children: [
          // Header tipis ala Mushaf Madinah
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Juz ${page.juzNumber}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
              Text(
                page.surahName,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: textColor,
                ),
              ),
              Text(
                'Hal. ${page.pageNumber}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                ),
              ),
            ],
          ),
          Divider(height: 12, thickness: 0.8, color: borderColor),
          // 15 Baris presisi yang membagi tinggi layar secara merata
          Expanded(
            child: Column(
              children: page.lines.map((line) {
                final isDimmed = highlightedLine != null &&
                    highlightedLine != line.lineNumber &&
                    !line.isHeader;
                final isFocused = highlightedLine == line.lineNumber;

                return Expanded(
                  child: GestureDetector(
                    onTap: onLineTap != null
                        ? () => onLineTap!(line.lineNumber)
                        : null,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: double.infinity,
                      alignment: Alignment.center,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        color: isFocused
                            ? AppColors.accentSage.withValues(alpha: 0.12)
                            : line.isHeader
                                ? AppColors.accentSage.withValues(alpha: 0.06)
                                : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          line.text.isEmpty ? ' ' : line.text,
                          textDirection: TextDirection.rtl,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: line.isHeader ? 18 : 22,
                            fontWeight: line.isHeader
                                ? FontWeight.w700
                                : FontWeight.w500,
                            height: 1.35,
                            color: isDimmed
                                ? textColor.withValues(alpha: 0.25)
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
        ],
      ),
    );
  }
}
