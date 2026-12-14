import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../core/utils/quran_text_sanitizer.dart';
import '../../../data/models/mushaf_page.dart';
import '../../../data/repositories/settings_repository.dart';

class RasulAyatRail extends StatelessWidget {
  final MushafPage page;
  final bool fullScreen;

  const RasulAyatRail({
    super.key,
    required this.page,
    this.fullScreen = false,
  });

  String _formatMarkerSnippet(String raw, int countInLine) {
    final cleaned = raw.replaceAll('...', '').trim();
    if (countInLine <= 1) return raw;
    // Saat ada 2-3 ayat pada baris yang sama, tampilkan kata pertama pembuka
    // agar seluruh Ra'sul Ayat pada baris tersebut muat rapi tanpa terpotong
    final words =
        cleaned.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    return words.isEmpty ? cleaned : words.first;
  }

  void _showLineMarkersPreview(
    BuildContext context,
    int lineNumber,
    List<RasulAyatMarker> markers,
    bool showSifr,
  ) {
    HapticHelper.lightTap();
    final preview = markers
        .map((m) =>
            'Ayat ${m.ayah}: ${QuranTextSanitizer.format(m.snippet, showSifrMarks: showSifr)}')
        .join('   •   ');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Baris $lineNumber — $preview',
            textDirection: TextDirection.rtl,
          ),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;
    final screenWidth = MediaQuery.sizeOf(context).width;
    // Lebar adaptif (~36-38% layar HP) agar mampu memuat 2-3 Ra'sul Ayat sebaris
    final railWidth =
        (screenWidth * (fullScreen ? 0.38 : 0.36)).clamp(136.0, 182.0);
    final showSifr = SettingsRepository.instance.current.showSifrMarks;

    return Container(
      width: railWidth,
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(fullScreen ? 12 : 18),
        border: Border.all(color: border, width: 1.2),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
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
                final markers = line.rasulAyatList;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: markers.length > 1
                        ? () => _showLineMarkersPreview(
                              context,
                              line.lineNumber,
                              markers,
                              showSifr,
                            )
                        : null,
                    child: Container(
                      alignment: Alignment.centerRight,
                      child: markers.isEmpty
                          ? const SizedBox.shrink()
                          : FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerRight,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                textDirection: TextDirection.rtl,
                                children: markers.map((marker) {
                                  final snippetText = QuranTextSanitizer.format(
                                    _formatMarkerSnippet(
                                      marker.snippet,
                                      markers.length,
                                    ),
                                    showSifrMarks: showSifr,
                                  );
                                  return Container(
                                    margin: const EdgeInsets.only(left: 3),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.accentSage
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      textDirection: TextDirection.rtl,
                                      children: [
                                        Container(
                                          constraints: const BoxConstraints(
                                            minWidth: 14,
                                            minHeight: 14,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 2),
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: AppColors.accentSage,
                                              width: 1.0,
                                            ),
                                          ),
                                          child: Text(
                                            '${marker.ayah}',
                                            style: const TextStyle(
                                              fontSize: 8,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.accentSage,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          snippetText,
                                          textDirection: TextDirection.rtl,
                                          style: AppTypography.quranStyle(
                                            fontSize: markers.length >= 3
                                                ? 10.5
                                                : 11.5,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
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
