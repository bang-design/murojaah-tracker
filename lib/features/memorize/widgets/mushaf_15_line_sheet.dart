import 'dart:collection';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/quran_text_sanitizer.dart';
import '../../../data/models/mushaf_page.dart';
import '../../../data/repositories/mushaf_repository.dart';
import '../../../data/repositories/settings_repository.dart';

enum _LineLayoutMode { scaleDown, centered, justified }

class _LineLayoutDecision {
  final _LineLayoutMode mode;
  final List<String> tokens;

  const _LineLayoutDecision({
    required this.mode,
    required this.tokens,
  });
}

class Mushaf15LineSheet extends StatelessWidget {
  static final LinkedHashMap<String, _LineLayoutDecision> _layoutCache =
      LinkedHashMap<String, _LineLayoutDecision>();
  static const int _maxLayoutCacheEntries = 600;

  final MushafPage page;
  final int? highlightedLine;
  final ValueChanged<int>? onLineTap;
  final bool fullScreen;
  final VoidCallback? onExitFullScreen;
  final bool compactMode;
  final bool connectSpine;
  final bool showRasulAyat;

  const Mushaf15LineSheet({
    super.key,
    required this.page,
    this.highlightedLine,
    this.onLineTap,
    this.fullScreen = false,
    this.onExitFullScreen,
    this.compactMode = false,
    this.connectSpine = true,
    this.showRasulAyat = true,
  });

  static bool _isStandaloneMarkToken(String token) {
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

  static List<String> _tokenizeArabicLine(String text) {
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

  static double _measureTextWidth(
      String text, TextStyle style, TextScaler scaler) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.rtl,
      maxLines: 1,
      textScaler: scaler,
    )..layout();
    return tp.width;
  }

  /// Menentukan apakah baris dirender rata tengah seperti mushaf Madani asli:
  /// - Halaman 1 (Al-Fatihah) & Halaman 2 (5 ayat awal Al-Baqarah) selalu rata tengah
  /// - Baris penutup surah / baris surah pendek yang tidak penuh tidak dipaksa justify melar
  static bool _shouldCenterLine({
    required int pageNumber,
    required bool isLastLineOfSurah,
    required bool isShortSurahSection,
    required int tokenCount,
    required double fillRatio,
  }) {
    if (pageNumber == 1 || pageNumber == 2) return true;
    if (tokenCount <= 2) return true;
    if (isLastLineOfSurah && fillRatio < 0.88) return true;
    if (isShortSurahSection && fillRatio < 0.84) return true;
    if (fillRatio < 0.72) return true;
    return false;
  }

  static _LineLayoutDecision _resolveLineLayout({
    required int pageNumber,
    required int lineNumber,
    required bool showSifr,
    required String displayLineText,
    required double usableWidth,
    required double baseFontSize,
    required TextStyle lineStyle,
    required TextScaler textScaler,
    required bool isLastLineOfSurah,
    required bool isShortSurahSection,
  }) {
    final widthBucket = usableWidth.round();
    final fontBucket = (baseFontSize * 10).round();
    final scaleBucket = (textScaler.scale(10) * 10).round();
    final cacheKey =
        '$pageNumber:$lineNumber:${showSifr ? 1 : 0}:$widthBucket:$fontBucket:$scaleBucket';

    final cached = _layoutCache[cacheKey];
    if (cached != null) {
      return cached;
    }

    final tokens = _tokenizeArabicLine(displayLineText);
    if (tokens.isEmpty) {
      return const _LineLayoutDecision(
        mode: _LineLayoutMode.centered,
        tokens: <String>[],
      );
    }

    final fullJoinedWidth =
        _measureTextWidth(displayLineText, lineStyle, textScaler);

    _LineLayoutMode mode;
    if (fullJoinedWidth >= usableWidth) {
      mode = _LineLayoutMode.scaleDown;
    } else {
      double tokensWidthSum = 0.0;
      for (final t in tokens) {
        tokensWidthSum += _measureTextWidth(t, lineStyle, textScaler);
      }
      final minGapTotal = math.max(0, tokens.length - 1) * 2.5;
      if (tokensWidthSum + minGapTotal >= usableWidth) {
        mode = _LineLayoutMode.scaleDown;
      } else {
        final fillRatio = fullJoinedWidth / usableWidth;
        mode = _shouldCenterLine(
          pageNumber: pageNumber,
          isLastLineOfSurah: isLastLineOfSurah,
          isShortSurahSection: isShortSurahSection,
          tokenCount: tokens.length,
          fillRatio: fillRatio,
        )
            ? _LineLayoutMode.centered
            : _LineLayoutMode.justified;
      }
    }

    final decision = _LineLayoutDecision(mode: mode, tokens: tokens);
    _layoutCache[cacheKey] = decision;
    while (_layoutCache.length > _maxLayoutCacheEntries) {
      _layoutCache.remove(_layoutCache.keys.first);
    }
    return decision;
  }

  /// Deteksi blok surah pendek (misalnya Al-Ikhlas, Al-Falaq, An-Nas, Al-Kautsar, dll.)
  /// yaitu blok ayat di antara header/bismillah hingga header berikutnya yang hanya <= 5 baris.
  bool _isInShortSurahBlock(int lineIndex) {
    int start = lineIndex;
    while (start > 0) {
      final prev = page.lines[start - 1];
      if (prev.isHeader || prev.isBismillah || prev.text.trim().isEmpty) {
        break;
      }
      start--;
    }

    int end = lineIndex;
    while (end + 1 < page.lines.length) {
      final next = page.lines[end + 1];
      if (next.isHeader || next.isBismillah || next.text.trim().isEmpty) {
        break;
      }
      end++;
    }

    final hasSurahStartAbove = start > 0 &&
        (page.lines[start - 1].isHeader || page.lines[start - 1].isBismillah);
    final hasSurahEndBelow = end == page.lines.length - 1 ||
        page.lines[end + 1].isHeader ||
        page.lines[end + 1].text.trim().isEmpty;

    final blockLength = end - start + 1;
    return hasSurahStartAbove && hasSurahEndBelow && blockLength <= 5;
  }

  Widget _buildLineText({
    required MushafLine line,
    required bool showSifr,
    required String displayLineText,
    required double usableWidth,
    required double baseFontSize,
    required Color textColor,
    required bool isDimmed,
    required TextScaler textScaler,
    required bool isLastLineOfSurah,
    required bool isShortSurahSection,
  }) {
    if (displayLineText.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    final effectiveColor =
        isDimmed ? textColor.withValues(alpha: 0.24) : textColor;

    // Header nama surat & Bismillah selalu rata tengah sesuai standar Mushaf Madinah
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
                ? (baseFontSize * 0.86).clamp(13.5, 22.0)
                : (baseFontSize * 0.90).clamp(14.5, 23.0),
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

    final decision = _resolveLineLayout(
      pageNumber: page.pageNumber,
      lineNumber: line.lineNumber,
      showSifr: showSifr,
      displayLineText: displayLineText,
      usableWidth: usableWidth,
      baseFontSize: baseFontSize,
      lineStyle: lineStyle,
      textScaler: textScaler,
      isLastLineOfSurah: isLastLineOfSurah,
      isShortSurahSection: isShortSurahSection,
    );

    if (decision.tokens.isEmpty) return const SizedBox.shrink();

    if (decision.mode == _LineLayoutMode.scaleDown) {
      return SizedBox(
        width: usableWidth,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: Text(
            displayLineText,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            maxLines: 1,
            style: lineStyle,
          ),
        ),
      );
    }

    if (decision.mode == _LineLayoutMode.centered) {
      return Align(
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: Text(
            displayLineText,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            maxLines: 1,
            style: lineStyle,
          ),
        ),
      );
    }

    // Justify penuh kanan-ke-kiri standar Mushaf Madinah 15 baris untuk halaman penuh
    return SizedBox(
      width: usableWidth,
      child: Row(
        textDirection: TextDirection.rtl,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: decision.tokens
            .map(
              (word) => Text(
                word,
                textDirection: TextDirection.rtl,
                maxLines: 1,
                softWrap: false,
                style: lineStyle,
              ),
            )
            .toList(growable: false),
      ),
    );
  }

  /// BorderRadius menyambung di sisi jilid (satu tatap / 1 kaca) dan membulat di sisi luar.
  static BorderRadius spreadBorderRadius({
    required bool isRightPage,
    required double radius,
    required bool connectSpine,
  }) {
    final outer = Radius.circular(radius);
    if (!connectSpine) return BorderRadius.all(outer);
    return isRightPage
        ? BorderRadius.only(
            topRight: outer,
            bottomRight: outer,
            topLeft: Radius.zero,
            bottomLeft: Radius.zero,
          )
        : BorderRadius.only(
            topLeft: outer,
            bottomLeft: outer,
            topRight: Radius.zero,
            bottomRight: Radius.zero,
          );
  }

  void _showTranslations(BuildContext context) {
    final translationPage =
          MushafRepository.instance.getCachedPageSync(page.pageNumber) ?? page;
    final translatedVerses = translationPage.verses
          .where((verse) => verse.translation.trim().isNotEmpty)
          .toList(growable: false);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
          isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.94,
          expand: false,
          builder: (context, scrollController) => Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border.all(color: border),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Terjemah Kemenag RI',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${translationPage.surahNameLatin} • Halaman ${page.pageNumber}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: 'Tutup terjemah',
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: border),
                Expanded(
                  child: translatedVerses.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  translationPage.verses.isEmpty
                                      ? 'Unduh halaman ini terlebih dahulu untuk memuat terjemah.'
                                      : 'Terjemah belum tersedia di cache halaman ini. Muat ulang halaman saat tersambung ke internet.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final messenger =
                                        ScaffoldMessenger.of(context);
                                    Navigator.of(context).pop();
                                    messenger
                                      ..hideCurrentSnackBar()
                                      ..showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Memuat terjemah halaman...',
                                          ),
                                        ),
                                      );
                                    try {
                                      await MushafRepository.instance
                                          .downloadPage(
                                        page.pageNumber,
                                        requireTranslation: true,
                                      );
                                      messenger
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Terjemah siap. Buka kembali panel terjemah.',
                                            ),
                                          ),
                                        );
                                    } catch (error) {
                                      messenger
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            content: Text(
                                              'Gagal memuat terjemah: $error',
                                            ),
                                          ),
                                        );
                                    }
                                  },
                                  icon: const Icon(Icons.download_rounded),
                                  label: const Text('Muat terjemah'),
                                ),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          controller: scrollController,
                          padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
                          itemCount: translatedVerses.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 20,
                            color: border.withValues(alpha: 0.7),
                          ),
                          itemBuilder: (context, index) {
                            final verse = translatedVerses[index];
                            return Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  constraints: const BoxConstraints(
                                    minWidth: 36,
                                    minHeight: 32,
                                  ),
                                  alignment: Alignment.center,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 5),
                                  decoration: BoxDecoration(
                                    color: AppColors.accentGold
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppColors.accentGold
                                          .withValues(alpha: 0.45),
                                    ),
                                  ),
                                  child: Text(
                                    '${verse.surah}:${verse.ayah}',
                                    style: const TextStyle(
                                      color: AppColors.accentSage,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        verse.arabic,
                                        textDirection: TextDirection.rtl,
                                        textAlign: TextAlign.right,
                                        style: AppTypography.quranStyle(
                                          fontSize: 17,
                                          color: isDark
                                              ? AppColors.darkTextPrimary
                                              : AppColors.lightTextPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        verse.translation,
                                        textDirection: TextDirection.ltr,
                                        style: TextStyle(
                                          fontSize: 14,
                                          height: 1.55,
                                          color: isDark
                                              ? AppColors.darkTextPrimary
                                              : AppColors.lightTextPrimary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
      ),
    );
  }

  Widget _buildRasulMarkerRail(List<RasulAyatMarker> markers) {
    final visibleMarkers = markers.take(3);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final marker in visibleMarkers)
          Tooltip(
            message: "Ra'sul Ayat ${marker.ayah}",
            child: Container(
              width: 16,
              height: 16,
              margin: const EdgeInsets.only(right: 2),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.accentGold.withValues(alpha: 0.12),
                border: Border.all(
                  color: AppColors.accentGold.withValues(alpha: 0.64),
                  width: 0.8,
                ),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${marker.ayah}',
                  style: const TextStyle(
                    fontSize: 7,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentSage,
                  ),
                ),
              ),
            ),
          ),
        if (markers.length > 3)
          Container(
            width: 16,
            height: 16,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.accentGold.withValues(alpha: 0.12),
              border: Border.all(
                color: AppColors.accentGold.withValues(alpha: 0.64),
                width: 0.8,
              ),
            ),
            child: Text(
              '+${markers.length - 3}',
              style: const TextStyle(
                fontSize: 6,
                fontWeight: FontWeight.w700,
                color: AppColors.accentSage,
              ),
            ),
          ),
      ],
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

    // Halaman ganjil = sisi kanan mushaf (jilid/spine di kiri, menyambung ke halaman genap)
    // Halaman genap = sisi kiri mushaf (jilid/spine di kanan, menyambung ke halaman ganjil)
    final isRightPage = page.pageNumber.isOdd;
    final outerRadiusVal = fullScreen ? 12.0 : 20.0;
    final sheetRadius = spreadBorderRadius(
      isRightPage: isRightPage,
      radius: outerRadiusVal,
      connectSpine: connectSpine,
    );
    final innerClipRadius = spreadBorderRadius(
      isRightPage: isRightPage,
      radius: (outerRadiusVal - 1.2).clamp(0.0, 24.0),
      connectSpine: connectSpine,
    );

    final outerBorderSide = BorderSide(color: borderColor, width: 1.5);
    final spineSeamSide = BorderSide(
      color: borderColor.withValues(alpha: isDark ? 0.22 : 0.25),
      width: 0.5,
    );
    final sheetBorder = connectSpine
        ? Border(
            top: outerBorderSide,
            bottom: outerBorderSide,
            right: isRightPage ? outerBorderSide : spineSeamSide,
            left: isRightPage ? spineSeamSide : outerBorderSide,
          )
        : Border.all(color: borderColor, width: 1.4);

    final innerFrameColor = AppColors.accentGold.withValues(alpha: 0.42);
    final innerFrameOuter = BorderSide(color: innerFrameColor, width: 0.95);
    final innerFrameSpine = BorderSide(
      color: innerFrameColor.withValues(alpha: 0.18),
      width: 0.5,
    );

    return ValueListenableBuilder<bool>(
      valueListenable: SettingsRepository.instance.showSifrMarksNotifier,
      builder: (context, showSifr, _) {
        return Container(
          decoration: BoxDecoration(
            color: paperColor,
            borderRadius: sheetRadius,
            border: sheetBorder,
            boxShadow: fullScreen
                ? null
                : [
                    BoxShadow(
                      color:
                          Colors.black.withValues(alpha: isDark ? 0.28 : 0.045),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: innerClipRadius,
            child: Stack(
              children: [
                // Bayangan lipatan jilid (spine) halus sehingga pasangan halaman terasa 1 tatap (1 kaca)
                Positioned(
                  top: 0,
                  bottom: 0,
                  left: isRightPage ? 0 : null,
                  right: isRightPage ? null : 0,
                  width: compactMode ? 12 : 18,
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
                                .withValues(alpha: isDark ? 0.28 : 0.065),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

                Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: compactMode ? 6 : (fullScreen ? 10 : 12),
                    vertical: fullScreen ? 8 : 10,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'الجزء ${page.juzNumber}',
                              textDirection: TextDirection.rtl,
                              style: AppTypography.quranStyle(
                                fontSize: compactMode ? 11 : 12,
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                              ),
                            ),
                          ),
                          Tooltip(
                            message: 'Halaman ${page.pageNumber}',
                            child: Container(
                              width: compactMode ? 28 : 34,
                              height: compactMode ? 22 : 30,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppColors.accentGold
                                    .withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(7),
                                border: Border.all(
                                  color: AppColors.accentGold
                                      .withValues(alpha: 0.52),
                                  width: 0.8,
                                ),
                              ),
                              child: compactMode
                                  ? Text(
                                      '${page.pageNumber}',
                                      style: const TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.accentSage,
                                      ),
                                    )
                                  : Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        const Text(
                                          'HAL',
                                          style: TextStyle(
                                            fontSize: 6,
                                            height: 1,
                                            fontWeight: FontWeight.w700,
                                            letterSpacing: 0.7,
                                            color: AppColors.accentGold,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '${page.pageNumber}',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            height: 1,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.accentSage,
                                          ),
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (!compactMode)
                                  Text(
                                    page.surahNameLatin,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.accentSage,
                                    ),
                                  ),
                                Text(
                                  page.surahName,
                                  textDirection: TextDirection.rtl,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.quranStyle(
                                    fontSize: compactMode ? 10 : 12,
                                    color: textColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!compactMode) ...[
                            const SizedBox(width: 2),
                            IconButton(
                              tooltip: 'Buka terjemah halaman',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 32,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: () => _showTranslations(context),
                              icon: const Icon(
                                Icons.translate_rounded,
                                size: 18,
                                color: AppColors.accentGold,
                              ),
                            ),
                          ],
                          if (fullScreen && onExitFullScreen != null)
                            IconButton(
                              tooltip: 'Keluar layar penuh',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 30,
                                height: 30,
                              ),
                              padding: EdgeInsets.zero,
                              onPressed: onExitFullScreen,
                              icon: const Icon(
                                Icons.fullscreen_exit_rounded,
                                size: 17,
                                color: AppColors.accentSage,
                              ),
                            ),
                        ],
                      ),
                      Divider(
                        height: 10,
                        thickness: 0.9,
                        color: AppColors.accentGold.withValues(alpha: 0.65),
                      ),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            border: connectSpine
                                ? Border(
                                    top: innerFrameOuter,
                                    bottom: innerFrameOuter,
                                    right: isRightPage
                                        ? innerFrameOuter
                                        : innerFrameSpine,
                                    left: isRightPage
                                        ? innerFrameSpine
                                        : innerFrameOuter,
                                  )
                                : Border.all(
                                    color: innerFrameColor,
                                    width: 0.9,
                                  ),
                            borderRadius: spreadBorderRadius(
                              isRightPage: isRightPage,
                              radius: 10,
                              connectSpine: connectSpine,
                            ),
                          ),
                          padding: EdgeInsets.symmetric(
                            horizontal: compactMode ? 4 : 8,
                            vertical: 3,
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final usableWidth =
                                  (constraints.maxWidth - (compactMode ? 6 : 12))
                                      .clamp(60.0, 1200.0);
                              final lineSlotHeight =
                                  (constraints.maxHeight / 15.0)
                                      .clamp(16.0, 68.0);
                              final baseFontSize = math
                                  .min(
                                    lineSlotHeight * 0.62,
                                    usableWidth * 0.072,
                                  )
                                  .clamp(13.0, 26.0);

                              return Column(
                                children: List.generate(page.lines.length, (i) {
                                  final line = page.lines[i];
                                  final nextLine = (i + 1 < page.lines.length)
                                      ? page.lines[i + 1]
                                      : null;
                                  final isLastLineOfSurah = nextLine == null ||
                                      nextLine.isHeader ||
                                      nextLine.text.trim().isEmpty;
                                  final isShortSurahSection =
                                      _isInShortSurahBlock(i);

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
                                  final markers = compactMode || !showRasulAyat
                                      ? const <RasulAyatMarker>[]
                                      : line.rasulAyatList;
                                  final visibleMarkerCount =
                                      math.min(3, markers.length);
                                  final markerRailWidth = markers.isEmpty
                                      ? 0.0
                                      : ((visibleMarkerCount * 18.0) +
                                              (markers.length > 3 ? 18.0 : 0.0))
                                          .toDouble();
                                  final lineTextWidth = (usableWidth -
                                          markerRailWidth -
                                          (markers.isEmpty ? 0.0 : 4.0))
                                      .clamp(60.0, usableWidth)
                                      .toDouble();
                                  final stripeColor = isDark
                                      ? (i.isEven
                                          ? AppColors.darkMushafRow
                                          : AppColors.darkMushafRowAlternate)
                                      : (i.isEven
                                          ? AppColors.lightMushafRow
                                          : AppColors
                                              .lightMushafRowAlternate);

                                  return Expanded(
                                    child: GestureDetector(
                                      behavior: HitTestBehavior.opaque,
                                      onTap: onLineTap != null &&
                                              !line.isHeader &&
                                              !line.isBismillah
                                          ? () => onLineTap!(line.lineNumber)
                                          : null,
                                      child: Container(
                                        width: double.infinity,
                                        alignment: Alignment.center,
                                        margin: line.isHeader
                                            ? const EdgeInsets.symmetric(
                                                vertical: 1.5)
                                            : EdgeInsets.zero,
                                        padding: EdgeInsets.symmetric(
                                          horizontal: compactMode ? 3 : 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isFocused
                                              ? AppColors.accentSage
                                                  .withValues(alpha: 0.14)
                                              : line.isHeader
                                                  ? AppColors.accentSage
                                                      .withValues(alpha: 0.12)
                                                  : line.isBismillah
                                                      ? AppColors.accentGold
                                                          .withValues(
                                                              alpha: 0.08)
                                                      : stripeColor,
                                          borderRadius:
                                              BorderRadius.circular(7),
                                          border: line.isHeader
                                              ? Border.all(
                                                  color: AppColors.accentGold
                                                      .withValues(alpha: 0.64),
                                                  width: 0.9,
                                                )
                                              : null,
                                        ),
                                        child: SizedBox(
                                          width: usableWidth,
                                          child: Row(
                                            textDirection: TextDirection.ltr,
                                            children: [
                                              if (markers.isNotEmpty)
                                                SizedBox(
                                                  width: markerRailWidth,
                                                  child:
                                                      _buildRasulMarkerRail(
                                                    markers,
                                                  ),
                                                ),
                                              Expanded(
                                                child: _buildLineText(
                                                  line: line,
                                                  showSifr: showSifr,
                                                  displayLineText:
                                                      displayLineText,
                                                  usableWidth: lineTextWidth,
                                                  baseFontSize: baseFontSize,
                                                  textColor: textColor,
                                                  isDimmed: isDimmed,
                                                  textScaler: textScaler,
                                                  isLastLineOfSurah:
                                                      isLastLineOfSurah,
                                                  isShortSurahSection:
                                                      isShortSurahSection,
                                                ),
                                              ),
                                            ],
                                          ),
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
