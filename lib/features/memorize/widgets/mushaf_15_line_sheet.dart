import 'dart:math' as math;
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
  final bool fullScreen;

  const Mushaf15LineSheet({
    super.key,
    required this.page,
    this.highlightedLine,
    this.onLineTap,
    this.fullScreen = false,
  });

  bool _isStandaloneMarkToken(String token) {
    if (token.isEmpty) return false;
    for (final rune in token.runes) {
      // Tanda waqaf / rub el hizb / sajdah / combining marks Arab (U+06D6..U+06ED)
      final isWaqfOrMark = (rune >= 0x06D6 && rune <= 0x06ED) ||
          (rune >= 0x0610 && rune <= 0x061A) ||
          (rune >= 0x064B && rune <= 0x065F);
      if (!isWaqfOrMark) return false;
    }
    return true;
  }

  List<String> _tokenizeArabicLine(String text) {
    final raw = text
        .trim()
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    if (raw.length <= 1) return raw;

    final merged = <String>[];
    for (final token in raw) {
      if (merged.isNotEmpty && _isStandaloneMarkToken(token)) {
        merged[merged.length - 1] = '${merged.last} $token';
      } else {
        merged.add(token);
      }
    }
    return merged;
  }

  double _measureTextWidth(String text, TextStyle style, TextScaler scaler) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.rtl,
      maxLines: 1,
      textScaler: scaler,
    )..layout();
    return tp.width;
  }

  Widget _buildLineText({
    required MushafLine line,
    required String displayLineText,
    required double usableWidth,
    required double baseFontSize,
    required Color textColor,
    required bool isDimmed,
    required TextScaler textScaler,
    required bool isLastLineOfSurah,
  }) {
    if (displayLineText.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    final effectiveColor =
        isDimmed ? textColor.withValues(alpha: 0.24) : textColor;

    // Header nama surat & Bismillah tetap rata tengah sesuai standar Mushaf Madinah
    if (line.isHeader || line.isBismillah) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.center,
        child: Text(
          displayLineText,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          maxLines: 1,
          style: AppTypography.quranStyle(
            fontSize: line.isHeader
                ? (baseFontSize * 0.86).clamp(15.0, 22.0)
                : (baseFontSize * 0.90).clamp(16.0, 23.0),
            height: 1.32,
            color: effectiveColor,
          ),
        ),
      );
    }

    final lineStyle = AppTypography.quranStyle(
      fontSize: baseFontSize,
      height: 1.32,
      color: effectiveColor,
    );

    final tokens = _tokenizeArabicLine(displayLineText);
    if (tokens.isEmpty) return const SizedBox.shrink();

    // Ukur lebar alami tiap kata dengan font KFGQPC (letterSpacing tetap 0.0)
    double tokensWidthSum = 0.0;
    for (final t in tokens) {
      tokensWidthSum += _measureTextWidth(t, lineStyle, textScaler);
    }
    final minGapTotal = math.max(0, tokens.length - 1) * 2.5;
    final fullJoinedWidth =
        _measureTextWidth(displayLineText, lineStyle, textScaler);

    // Jika baris padat / sedikit melebihi lebar frame: skalakan proporsional penuh lebar halaman
    if (tokensWidthSum + minGapTotal >= usableWidth ||
        fullJoinedWidth >= usableWidth) {
      return SizedBox(
        width: usableWidth,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: Text(
            displayLineText,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            maxLines: 1,
            style: lineStyle,
          ),
        ),
      );
    }

    // Cek apakah ini baris penutup surat yang sangat pendek (1-2 kata) agar tidak renggang ekstrem
    final fillRatio = fullJoinedWidth / usableWidth;
    final isVeryShortTail = tokens.length == 1 ||
        (tokens.length == 2 && fillRatio < 0.52) ||
        (isLastLineOfSurah && tokens.length <= 3 && fillRatio < 0.45);

    if (isVeryShortTail) {
      // Sesuai urutan baca Arab (rata kanan / RTL start), bukan rata tengah
      return Align(
        alignment: Alignment.centerRight,
        child: Text(
          displayLineText,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.right,
          maxLines: 1,
          style: lineStyle,
        ),
      );
    }

    // Justify penuh kanan-ke-kiri standar Mushaf Madinah 15 baris:
    // Jarak antar-kata melebar merata tanpa mengubah letterSpacing di dalam kata Arab.
    return SizedBox(
      width: usableWidth,
      child: Row(
        textDirection: TextDirection.rtl,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: tokens
            .map(
              (word) => Text(
                word,
                textDirection: TextDirection.rtl,
                maxLines: 1,
                softWrap: false,
                style: lineStyle,
              ),
            )
            .toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final paperColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final textScaler = MediaQuery.textScalerOf(context);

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
            borderRadius: BorderRadius.circular(fullScreen ? 12 : 20),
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
            borderRadius: BorderRadius.circular(fullScreen ? 11 : 19),
            child: Stack(
              children: [
                // Bayangan lipatan jilid (spine) otomatis sesuai ganjil/genap
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: isRightPage ? 0 : null,
                  right: isRightPage ? null : 0,
                  width: 20,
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
                                .withValues(alpha: isDark ? 0.30 : 0.07),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: fullScreen ? 10 : 12,
                    vertical: fullScreen ? 8 : 10,
                  ),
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
                              horizontal: 8, vertical: 3),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final usableWidth =
                                  (constraints.maxWidth - 12).clamp(80.0, 1200.0);
                              final lineSlotHeight =
                                  (constraints.maxHeight / 15.0)
                                      .clamp(16.0, 68.0);
                              final baseFontSize = math
                                  .min(
                                    lineSlotHeight * 0.62,
                                    usableWidth * 0.072,
                                  )
                                  .clamp(15.0, 26.0);

                              return Column(
                                children: List.generate(page.lines.length, (i) {
                                  final line = page.lines[i];
                                  final nextLine = (i + 1 < page.lines.length)
                                      ? page.lines[i + 1]
                                      : null;
                                  final isLastLineOfSurah = nextLine == null ||
                                      nextLine.isHeader ||
                                      nextLine.text.trim().isEmpty;

                                  final isDimmed = highlightedLine != null &&
                                      highlightedLine != line.lineNumber &&
                                      !line.isHeader &&
                                      !line.isBismillah;
                                  final isFocused =
                                      highlightedLine == line.lineNumber;
                                  final displayLineText =
                                      QuranTextSanitizer.format(
                                    line.text,
                                    showSifrMarks: showSifr,
                                  );

                                  return Expanded(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: onLineTap != null &&
                                              !line.isHeader &&
                                              !line.isBismillah
                                          ? () => onLineTap!(line.lineNumber)
                                          : null,
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 180),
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
                                          borderRadius:
                                              BorderRadius.circular(7),
                                          border: line.isHeader
                                              ? Border.all(
                                                  color: AppColors.accentSage
                                                      .withValues(alpha: 0.38),
                                                  width: 0.9,
                                                )
                                              : null,
                                        ),
                                        child: _buildLineText(
                                          line: line,
                                          displayLineText: displayLineText,
                                          usableWidth: usableWidth,
                                          baseFontSize: baseFontSize,
                                          textColor: textColor,
                                          isDimmed: isDimmed,
                                          textScaler: textScaler,
                                          isLastLineOfSurah: isLastLineOfSurah,
                                        ),
                                      ),
                                    ),
                                  );
                                }),
                              );
                            },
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
