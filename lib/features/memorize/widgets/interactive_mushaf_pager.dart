import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../data/models/mushaf_page.dart';
import '../../../data/repositories/mushaf_repository.dart';
import 'mushaf_15_line_sheet.dart';

class InteractiveMushafPager extends StatefulWidget {
  final int currentPage;
  final ValueChanged<int> onPageChanged;
  final Widget Function(BuildContext context, MushafPage page) pageBuilder;
  final EdgeInsetsGeometry pagePadding;
  final bool fullScreen;
  final VoidCallback? onExitFullScreen;
  final bool connectSpine;

  const InteractiveMushafPager({
    super.key,
    required this.currentPage,
    required this.onPageChanged,
    required this.pageBuilder,
    this.pagePadding = const EdgeInsets.all(12),
    this.fullScreen = false,
    this.onExitFullScreen,
    this.connectSpine = true,
  });

  @override
  State<InteractiveMushafPager> createState() => _InteractiveMushafPagerState();
}

class _InteractiveMushafPagerState extends State<InteractiveMushafPager> {
  late PageController _pageController;
  final TransformationController _zoomController = TransformationController();
  bool _isZoomed = false;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: widget.currentPage - 1,
      viewportFraction: 1.0,
    );
    _zoomController.addListener(_onZoomChanged);
    unawaited(
      MushafRepository.instance.prewarmAround(widget.currentPage, radius: 2),
    );
  }

  void _onZoomChanged() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    final nowZoomed = scale > 1.03;
    if (nowZoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = nowZoomed);
    }
  }

  void _setZoom(double targetScale) {
    final clamped = targetScale.clamp(
      AppConstants.minZoomScale,
      AppConstants.maxZoomScale,
    );
    HapticHelper.lightTap();
    if (clamped <= 1.01) {
      _zoomController.value = Matrix4.identity();
    } else {
      _zoomController.value = Matrix4.diagonal3Values(clamped, clamped, 1.0);
    }
    final nowZoomed = clamped > 1.03;
    if (nowZoomed != _isZoomed && mounted) {
      setState(() => _isZoomed = nowZoomed);
    }
  }

  @override
  void didUpdateWidget(covariant InteractiveMushafPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage) {
      unawaited(
        MushafRepository.instance.prewarmAround(widget.currentPage, radius: 2),
      );
      if (_pageController.hasClients &&
          _pageController.page?.round() != widget.currentPage - 1) {
        if (_isZoomed) _setZoom(1.0);
        _pageController.jumpToPage(widget.currentPage - 1);
      }
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _zoomController.removeListener(_onZoomChanged);
    _zoomController.dispose();
    super.dispose();
  }

  /// Padding menyambung di sisi jilid (0px) agar pasangan halaman ganjil-genap
  /// (misal 3-4) terasa seperti 1 tatap / 1 kaca tanpa garis putus saat digeser,
  /// sementara batas lembaran baru (4 -> 5) otomatis memunculkan jeda bingkai baru.
  EdgeInsets _resolveSpreadPadding(int pageNumber) {
    final base = widget.pagePadding.resolve(TextDirection.ltr);
    if (!widget.connectSpine) return base;
    final isRightPage = pageNumber.isOdd;
    return EdgeInsets.fromLTRB(
      isRightPage ? 0.0 : base.left,
      base.top,
      isRightPage ? base.right : 0.0,
      base.bottom,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Sistem zoom murni cubit (pinch-to-zoom) & ketuk ganda, tanpa animasi 3D berat
    return GestureDetector(
      onDoubleTap: () {
        _setZoom(_isZoomed ? 1.0 : 1.75);
      },
      child: InteractiveViewer(
        transformationController: _zoomController,
        minScale: AppConstants.minZoomScale,
        maxScale: AppConstants.maxZoomScale,
        panEnabled: _isZoomed,
        scaleEnabled: true,
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: PageView.builder(
            controller: _pageController,
            physics: _isZoomed
                ? const NeverScrollableScrollPhysics()
                : const PageScrollPhysics(),
            allowImplicitScrolling: true,
            itemCount: AppConstants.totalMushafPages,
            onPageChanged: (index) {
              final nextPage = index + 1;
              final prevPage = widget.currentPage;
              final isNewSheet = (prevPage.isEven && nextPage == prevPage + 1) ||
                  (prevPage.isOdd && nextPage == prevPage - 1);
              if (isNewSheet) {
                HapticHelper.pageFlip();
              } else {
                HapticHelper.lightTap();
              }
              unawaited(
                MushafRepository.instance.prewarmAround(nextPage, radius: 2),
              );
              widget.onPageChanged(nextPage);
            },
            itemBuilder: (context, index) {
              final pageNumber = index + 1;
              return RepaintBoundary(
                key: ValueKey<int>(pageNumber),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Padding(
                    padding: _resolveSpreadPadding(pageNumber),
                    child: _CachedMushafPageSlot(
                      key: ValueKey<int>(pageNumber),
                      pageNumber: pageNumber,
                      fullScreen: widget.fullScreen,
                      connectSpine: widget.connectSpine,
                      onExitFullScreen: widget.onExitFullScreen,
                      pageBuilder: widget.pageBuilder,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CachedMushafPageSlot extends StatefulWidget {
  final int pageNumber;
  final bool fullScreen;
  final bool connectSpine;
  final VoidCallback? onExitFullScreen;
  final Widget Function(BuildContext context, MushafPage page) pageBuilder;

  const _CachedMushafPageSlot({
    super.key,
    required this.pageNumber,
    required this.fullScreen,
    required this.connectSpine,
    required this.onExitFullScreen,
    required this.pageBuilder,
  });

  @override
  State<_CachedMushafPageSlot> createState() => _CachedMushafPageSlotState();
}

class _CachedMushafPageSlotState extends State<_CachedMushafPageSlot> {
  MushafPage? _loadedPage;
  bool _loadingFromDisk = false;
  bool _downloading = false;
  String? _downloadStatus;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _syncOrLoadPage();
  }

  @override
  void didUpdateWidget(covariant _CachedMushafPageSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _downloading = false;
      _downloadStatus = null;
      _errorText = null;
      _syncOrLoadPage();
    }
  }

  void _syncOrLoadPage() {
    final ramHit = MushafRepository.instance.getCachedPageSync(widget.pageNumber);
    if (ramHit != null) {
      _loadedPage = ramHit;
      _loadingFromDisk = false;
      return;
    }
    _loadedPage = null;
    if (MushafRepository.instance.isPageDownloaded(widget.pageNumber)) {
      _loadFromDisk();
    }
  }

  Future<void> _loadFromDisk() async {
    if (_loadingFromDisk) return;
    _loadingFromDisk = true;
    final targetPage = widget.pageNumber;
    final page = await MushafRepository.instance.loadCachedPage(targetPage);
    if (!mounted || widget.pageNumber != targetPage) return;
    setState(() {
      _loadedPage = page;
      _loadingFromDisk = false;
    });
  }

  Future<void> _downloadSinglePage() async {
    if (_downloading) return;
    HapticHelper.lightTap();
    setState(() {
      _downloading = true;
      _errorText = null;
      _downloadStatus = 'Mengunduh Halaman ${widget.pageNumber}...';
    });
    try {
      final page = await MushafRepository.instance.downloadPage(widget.pageNumber);
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadStatus = null;
        _loadedPage = page;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadStatus = null;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _downloadWholeJuz() async {
    if (_downloading) return;
    final juz = AppConstants.juzForPage(widget.pageNumber);
    HapticHelper.pageFlip();
    setState(() {
      _downloading = true;
      _errorText = null;
      _downloadStatus = 'Mengunduh Juz $juz...';
    });
    try {
      await MushafRepository.instance.downloadJuz(
        juz,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _downloadStatus = 'Mengunduh Juz $juz ($done/$total hal.)...';
          });
        },
      );
      final page =
          await MushafRepository.instance.loadCachedPage(widget.pageNumber);
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadStatus = null;
        _loadedPage = page;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadStatus = null;
        _errorText = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;
    final juz = AppConstants.juzForPage(widget.pageNumber);
    final isRightPage = widget.pageNumber.isOdd;
    final placeholderRadius = Mushaf15LineSheet.spreadBorderRadius(
      isRightPage: isRightPage,
      radius: widget.fullScreen ? 12 : 20,
      connectSpine: widget.connectSpine,
    );

    return ValueListenableBuilder<Set<int>>(
      valueListenable: MushafRepository.instance.downloadedPagesNotifier,
      builder: (context, downloadedSet, _) {
        final isDownloaded = downloadedSet.contains(widget.pageNumber);
        if (!isDownloaded) {
          return Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: placeholderRadius,
              border: Border.all(color: border, width: 1.4),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'الجزء $juz',
                      textDirection: TextDirection.rtl,
                      style: AppTypography.quranStyle(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.accentSage.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '${widget.pageNumber} • ${isRightPage ? "Kanan" : "Kiri"}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accentSage,
                            ),
                          ),
                        ),
                        if (widget.fullScreen &&
                            widget.onExitFullScreen != null) ...[
                          const SizedBox(width: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: widget.onExitFullScreen,
                            child: Container(
                              padding: const EdgeInsets.all(3),
                              decoration: BoxDecoration(
                                color: AppColors.accentSage
                                    .withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.fullscreen_exit_rounded,
                                size: 16,
                                color: AppColors.accentSage,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(width: 24),
                  ],
                ),
                Divider(height: 12, color: border),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color:
                                  AppColors.accentSage.withValues(alpha: 0.12),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.cloud_download_rounded,
                              size: 32,
                              color: AppColors.accentSage,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Halaman ${widget.pageNumber} Belum Diunduh',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Unduh halaman ini sekali agar terender sempurna dan tersimpan di cache lokal untuk pemakaian offline maupun online.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary,
                            ),
                          ),
                          const SizedBox(height: 18),
                          if (_downloading) ...[
                            const CircularProgressIndicator(
                              color: AppColors.accentSage,
                            ),
                            if (_downloadStatus != null) ...[
                              const SizedBox(height: 10),
                              Text(
                                _downloadStatus!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.accentSage,
                                ),
                              ),
                            ],
                          ] else ...[
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.accentSage,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 11,
                                ),
                              ),
                              onPressed: _downloadSinglePage,
                              icon: const Icon(Icons.download_rounded, size: 18),
                              label: Text('Unduh Halaman ${widget.pageNumber}'),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: _downloadWholeJuz,
                              icon: const Icon(Icons.library_books_rounded,
                                  size: 18),
                              label: Text('Unduh Lengkap Juz $juz'),
                            ),
                          ],
                          if (_errorText != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _errorText!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.redAccent,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        }

        // Jalur cepat sinkron dari RAM: 0 frame kosong, 0 spinner, 0 kedipan!
        final page = _loadedPage ??
            MushafRepository.instance.getCachedPageSync(widget.pageNumber);
        if (page != null) {
          return widget.pageBuilder(context, page);
        }

        // Jika belum ada di RAM (baru masuk dari disk), picu load sekali tanpa spinner berkedip
        if (!_loadingFromDisk) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _loadFromDisk();
          });
        }

        return Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: placeholderRadius,
            border: Border.all(color: border, width: 1.4),
          ),
        );
      },
    );
  }
}
