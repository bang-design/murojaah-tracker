import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/repositories/mushaf_repository.dart';
import '../memorize/widgets/mushaf_15_line_sheet.dart';
import 'widgets/rasul_ayat_rail.dart';

class ReviewBlurPage extends StatefulWidget {
  final int currentPage;
  final ValueChanged<int> onPageChanged;

  const ReviewBlurPage({
    super.key,
    required this.currentPage,
    required this.onPageChanged,
  });

  @override
  State<ReviewBlurPage> createState() => _ReviewBlurPageState();
}

class _ReviewBlurPageState extends State<ReviewBlurPage> {
  bool _isPeeking = false;
  bool _useCurtainMode = false; // false = Blur 50%, true = Mode Tutup/Buka (Tirai)
  double _blurLevel = 0.5; // Default 50% blur sesuai konsep
  int _sessionPeeks = 0;

  @override
  Widget build(BuildContext context) {
    final pageData = MushafRepository.instance.getPageSync(widget.currentPage);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 68, 12, 92),
      child: Column(
        children: [
          // Kontrol Ringkas: Blur 50% vs Tutup/Buka + Selesai Murojaah
          Row(
            children: [
              // Toggle Blur vs Tutup/Buka
              GestureDetector(
                onTap: () {
                  HapticHelper.lightTap();
                  setState(() => _useCurtainMode = !_useCurtainMode);
                },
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
                            : 'Blur ${(_blurLevel * 100).round()}%',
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
                      thumbShape:
                          const RoundSliderThumbShape(enabledThumbRadius: 7),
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

              // Tombol Selesai Murojaah Halaman Ini
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentSage,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                ),
                onPressed: () async {
                  HapticHelper.pageFlip();
                  await MushafRepository.instance.completeMurojaahSession(
                    widget.currentPage,
                    resetPeeks: _sessionPeeks == 0,
                  );
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Murojaah Hal. ${widget.currentPage} tersimpan (${_sessionPeeks}x intip)',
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

          const SizedBox(height: 8),

          // Area Utama: Halaman Mushaf Blur/Tutup + Kolom Ra'sul Ayat Sejajar Baris
          Expanded(
            child: Row(
              children: [
                // Halaman Mushaf dengan Gestur Hold-to-Peek
                Expanded(
                  child: GestureDetector(
                    onLongPressStart: (_) {
                      HapticHelper.peekPulse();
                      setState(() {
                        _isPeeking = true;
                        _sessionPeeks++;
                      });
                      MushafRepository.instance.recordPeek(widget.currentPage);
                    },
                    onLongPressEnd: (_) {
                      setState(() => _isPeeking = false);
                    },
                    onTap: () {
                      // Tap cepat juga bisa membuka sementara jika mode Tutup/Buka
                      if (_useCurtainMode) {
                        HapticHelper.lightTap();
                        setState(() {
                          _isPeeking = !_isPeeking;
                          if (_isPeeking) {
                            _sessionPeeks++;
                            MushafRepository.instance
                                .recordPeek(widget.currentPage);
                          }
                        });
                      }
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Mushaf15LineSheet(page: pageData),

                          // Lapisan Blur 50% atau Tutup Penuh (hilang saat Hold-to-Peek)
                          if (!_isPeeking)
                            if (_useCurtainMode)
                              Container(
                                color: (isDark
                                        ? AppColors.darkSurface
                                        : AppColors.lightSurface)
                                    .withValues(alpha: 0.96),
                                alignment: Alignment.center,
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
                                      'Gunakan Ra\'sul Ayat di kanan\nTahan layar untuk mengintip',
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: isDark
                                            ? AppColors.darkTextSecondary
                                            : AppColors.lightTextSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            else
                              BackdropFilter(
                                filter: ImageFilter.blur(
                                  sigmaX: AppConstants.defaultBlurSigma *
                                      (_blurLevel * 2),
                                  sigmaY: AppConstants.defaultBlurSigma *
                                      (_blurLevel * 2),
                                ),
                                child: Container(
                                  color: (isDark ? Colors.black : Colors.white)
                                      .withValues(alpha: 0.18),
                                  alignment: Alignment.bottomCenter,
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withValues(alpha: 0.55),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Text(
                                      'Tahan layar untuk intip (Hold-to-Peek)',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 8),

                // Kolom Ra'sul Ayat sejajar presisi 15 baris di samping border halaman
                RasulAyatRail(page: pageData),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
