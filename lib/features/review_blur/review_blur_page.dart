import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/repositories/mushaf_repository.dart';
import '../memorize/widgets/interactive_mushaf_pager.dart';
import '../memorize/widgets/mushaf_15_line_sheet.dart';
import 'widgets/rasul_ayat_rail.dart';

class ReviewBlurPage extends StatefulWidget {
  final int currentPage;
  final bool fullScreen;
  final VoidCallback? onExitFullScreen;
  final ValueChanged<int> onPageChanged;

  const ReviewBlurPage({
    super.key,
    required this.currentPage,
    this.fullScreen = false,
    this.onExitFullScreen,
    required this.onPageChanged,
  });

  @override
  State<ReviewBlurPage> createState() => _ReviewBlurPageState();
}

class _ReviewBlurPageState extends State<ReviewBlurPage> {
  bool _isPeeking = false;
  bool _useCurtainMode = false;
  double _blurLevel = 0.5;
  int _sessionPeeks = 0;

  @override
  void didUpdateWidget(covariant ReviewBlurPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage) {
      _isPeeking = false;
      _sessionPeeks = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: widget.fullScreen
          ? const EdgeInsets.fromLTRB(0, 10, 0, 10)
          : const EdgeInsets.fromLTRB(0, 68, 0, 92),
      child: Column(
        children: [
          if (!widget.fullScreen) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      HapticHelper.lightTap();
                      setState(() => _useCurtainMode = !_useCurtainMode);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.darkSurface
                            : AppColors.lightSurface,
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
                          Icon(
                            _useCurtainMode
                                ? Icons.visibility_off_rounded
                                : Icons.blur_on_rounded,
                            size: 16,
                            color: AppColors.accentSage,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            _useCurtainMode
                                ? 'Mode Tutup'
                                : "Muroja'ah ${(_blurLevel * 100).round()}%",
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!_useCurtainMode)
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 3,
                          thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 7),
                        ),
                        child: Slider(
                          value: _blurLevel,
                          min: 0.2,
                          max: 1.0,
                          activeColor: AppColors.accentSage,
                          onChanged: (v) => setState(() => _blurLevel = v),
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.accentSage,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                    onPressed: () async {
                      HapticHelper.pageFlip();
                      await MushafRepository.instance.completeMurojaahSession(
                        widget.currentPage,
                        resetPeeks: _sessionPeeks == 0,
                        sessionPeeks: _sessionPeeks,
                      );
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            "Muroja'ah Hal. ${widget.currentPage} tersimpan (${_sessionPeeks}x intip)",
                          ),
                          behavior: SnackBarBehavior.floating,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                      setState(() => _sessionPeeks = 0);
                      if (widget.currentPage < AppConstants.totalMushafPages) {
                        widget.onPageChanged(widget.currentPage + 1);
                      }
                    },
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text('Mutqin', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],

          Expanded(
            child: InteractiveMushafPager(
              currentPage: widget.currentPage,
              onPageChanged: widget.onPageChanged,
              fullScreen: widget.fullScreen,
              onExitFullScreen: widget.onExitFullScreen,
              pagePadding: widget.fullScreen
                  ? const EdgeInsets.symmetric(horizontal: 5)
                  : const EdgeInsets.symmetric(horizontal: 10),
              pageBuilder: (context, pageData) {
                final isRightPage = pageData.pageNumber.isOdd;
                final sheetRadius = Mushaf15LineSheet.spreadBorderRadius(
                  isRightPage: isRightPage,
                  radius: widget.fullScreen ? 12 : 20,
                  connectSpine: true,
                );
                final mushafSheet = Expanded(
                  child: GestureDetector(
                    onLongPressStart: (_) {
                      HapticHelper.peekPulse();
                      setState(() {
                        _isPeeking = true;
                        _sessionPeeks++;
                      });
                      MushafRepository.instance.recordPeek(pageData.pageNumber);
                    },
                    onLongPressEnd: (_) {
                      setState(() => _isPeeking = false);
                    },
                    onTap: () {
                      if (_useCurtainMode) {
                        HapticHelper.lightTap();
                        setState(() {
                          _isPeeking = !_isPeeking;
                          if (_isPeeking) {
                            _sessionPeeks++;
                            MushafRepository.instance
                                .recordPeek(pageData.pageNumber);
                          }
                        });
                      }
                    },
                    child: ClipRRect(
                      borderRadius: sheetRadius,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Mushaf15LineSheet(
                            page: pageData,
                            fullScreen: widget.fullScreen,
                            onExitFullScreen: widget.onExitFullScreen,
                            compactMode: true,
                            connectSpine: true,
                          ),
                          if (!_isPeeking)
                            if (_useCurtainMode)
                              // Sisakan header atas agar tombol keluar fullscreen tetap bisa ditekan
                              Positioned.fill(
                                top: widget.fullScreen ? 36 : 0,
                                child: Container(
                                  color: (isDark
                                          ? AppColors.darkSurface
                                          : AppColors.lightSurface)
                                      .withValues(alpha: 0.96),
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.all(10),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(
                                        Icons.touch_app_rounded,
                                        size: 28,
                                        color: AppColors.accentSage,
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        "Lihat Ra'sul Ayat di samping\nTahan layar untuk mengintip",
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: isDark
                                              ? AppColors.darkTextSecondary
                                              : AppColors.lightTextSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            else
                              Positioned.fill(
                                top: widget.fullScreen ? 36 : 0,
                                child: ClipRect(
                                  child: BackdropFilter(
                                    filter: ImageFilter.blur(
                                      sigmaX: AppConstants.defaultBlurSigma *
                                          (_blurLevel * 2),
                                      sigmaY: AppConstants.defaultBlurSigma *
                                          (_blurLevel * 2),
                                    ),
                                    child: Container(
                                      color: (isDark
                                              ? Colors.black
                                              : Colors.white)
                                          .withValues(alpha: 0.18),
                                      alignment: Alignment.bottomCenter,
                                      padding:
                                          const EdgeInsets.only(bottom: 12),
                                      child: widget.fullScreen
                                          ? const SizedBox.shrink()
                                          : Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5),
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withValues(alpha: 0.55),
                                                borderRadius:
                                                    BorderRadius.circular(20),
                                              ),
                                              child: const Text(
                                                'Tahan layar untuk intip',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                );

                // Margin luar otomatis: Kanan untuk halaman ganjil, Kiri untuk halaman genap
                return Row(
                  children: isRightPage
                      ? [
                          mushafSheet,
                          const SizedBox(width: 6),
                          RasulAyatRail(
                            page: pageData,
                            fullScreen: widget.fullScreen,
                          ),
                        ]
                      : [
                          RasulAyatRail(
                            page: pageData,
                            fullScreen: widget.fullScreen,
                          ),
                          const SizedBox(width: 6),
                          mushafSheet,
                        ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
