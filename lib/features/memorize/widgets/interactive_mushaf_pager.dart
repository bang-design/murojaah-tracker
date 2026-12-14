import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/haptic_helper.dart';
import '../../../data/models/mushaf_page.dart';
import '../../../data/repositories/mushaf_repository.dart';

class InteractiveMushafPager extends StatefulWidget {
  final int currentPage;
  final ValueChanged<int> onPageChanged;
  final Widget Function(BuildContext context, MushafPage page) pageBuilder;
  final EdgeInsetsGeometry pagePadding;
  final bool fullScreen;
  final VoidCallback? onExitFullScreen;

  const InteractiveMushafPager({
    super.key,
    required this.currentPage,
    required this.onPageChanged,
    required this.pageBuilder,
    this.pagePadding = const EdgeInsets.all(12),
    this.fullScreen = false,
    this.onExitFullScreen,
  });

  @override
  State<InteractiveMushafPager> createState() => _InteractiveMushafPagerState();
}

class _InteractiveMushafPagerState extends State<InteractiveMushafPager> {
  late PageController _pageController;
  final TransformationController _zoomController = TransformationController();
  double _currentPageOffset = 0.0;
  double _zoomScale = 1.0;

  bool get _isZoomed => _zoomScale > 1.03;

  @override
  void initState() {
    super.initState();
    _currentPageOffset = (widget.currentPage - 1).toDouble();
    _pageController = PageController(
      initialPage: widget.currentPage - 1,
      viewportFraction: 1.0,
    );
    _pageController.addListener(_onScroll);
    _zoomController.addListener(_onZoomChanged);
  }

  void _onScroll() {
    if (!mounted || !_pageController.hasClients) return;
    setState(() {
      _currentPageOffset =
          _pageController.page ?? (widget.currentPage - 1).toDouble();
    });
  }

  void _onZoomChanged() {
    final scale = _zoomController.value.getMaxScaleOnAxis();
    if ((scale - _zoomScale).abs() > 0.01 && mounted) {
      setState(() => _zoomScale = scale);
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
    setState(() => _zoomScale = clamped);
  }

  @override
  void didUpdateWidget(covariant InteractiveMushafPager oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage &&
        _pageController.hasClients &&
        _pageController.page?.round() != widget.currentPage - 1) {
      _setZoom(1.0);
      _pageController.jumpToPage(widget.currentPage - 1);
      _currentPageOffset = (widget.currentPage - 1).toDouble();
    }
  }

  @override
  void dispose() {
    _pageController.removeListener(_onScroll);
    _pageController.dispose();
    _zoomController.removeListener(_onZoomChanged);
    _zoomController.dispose();
    super.dispose();
  }

  /// Pembeda Tatap Muka (ganjil <-> genap dalam satu bukaan) vs
  /// Buka Lembaran Baru (genap -> ganjil berikutnya, atau ganjil -> genap sebelumnya)
  bool _isSheetFlipTransition(int index, double delta) {
    final pageNum = index + 1;
    if (delta < 0) {
      return pageNum.isEven;
    }
    if (delta > 0) {
      return pageNum.isOdd && pageNum > 1;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // Sistem zoom murni cubit (pinch-to-zoom) & ketuk ganda tanpa tombol/angka persentase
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
                : const BouncingScrollPhysics(),
            allowImplicitScrolling: false,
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
              widget.onPageChanged(nextPage);
            },
            itemBuilder: (context, index) {
              final pageNumber = index + 1;
              final delta = index - _currentPageOffset;
              final isSheetFlip = _isSheetFlipTransition(index, delta);

              Widget content = Directionality(
                textDirection: TextDirection.ltr,
                child: Padding(
                  padding: widget.pagePadding,
                  child: _CachedMushafPageSlot(
                    pageNumber: pageNumber,
                    fullScreen: widget.fullScreen,
                    onExitFullScreen: widget.onExitFullScreen,
                    pageBuilder: widget.pageBuilder,
                  ),
                ),
              );

              if (isSheetFlip && delta.abs() > 0.001 && delta.abs() < 1.0) {
                final angle = (delta * math.pi * 0.42).clamp(-1.3, 1.3);
                final foldShadow = (delta.abs() * 0.35).clamp(0.0, 0.35);
                content = Transform(
                  alignment: delta < 0
                      ? Alignment.centerLeft
                      : Alignment.centerRight,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateY(angle),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      content,
                      IgnorePointer(
                        child: Container(
                          color: Colors.black.withValues(alpha: foldShadow),
                        ),
                      ),
                    ],
                  ),
                );
              }

              return content;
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
  final VoidCallback? onExitFullScreen;
  final Widget Function(BuildContext context, MushafPage page) pageBuilder;

  const _CachedMushafPageSlot({
    required this.pageNumber,
    required this.fullScreen,
    required this.onExitFullScreen,
    required this.pageBuilder,
  });

  @override
  State<_CachedMushafPageSlot> createState() => _CachedMushafPageSlotState();
}

class _CachedMushafPageSlotState extends State<_CachedMushafPageSlot> {
  Future<MushafPage?>? _pageFuture;
  bool _downloading = false;
  String? _downloadStatus;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _refreshCachedFuture();
  }

  @override
  void didUpdateWidget(covariant _CachedMushafPageSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pageNumber != widget.pageNumber) {
      _downloading = false;
      _downloadStatus = null;
      _errorText = null;
      _refreshCachedFuture();
    }
  }

  void _refreshCachedFuture() {
    if (MushafRepository.instance.isPageDownloaded(widget.pageNumber)) {
      _pageFuture = MushafRepository.instance.loadCachedPage(widget.pageNumber);
    } else {
      _pageFuture = null;
    }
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
      await MushafRepository.instance.downloadPage(widget.pageNumber);
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadStatus = null;
        _refreshCachedFuture();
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
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _downloadStatus = null;
        _refreshCachedFuture();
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

    return ValueListenableBuilder<Set<int>>(
      valueListenable: MushafRepository.instance.downloadedPagesNotifier,
      builder: (context, downloadedSet, _) {
        final isDownloaded = downloadedSet.contains(widget.pageNumber);
        if (!isDownloaded) {
          return Container(
            decoration: BoxDecoration(
              color: surface,
              borderRadius: BorderRadius.circular(widget.fullScreen ? 12 : 20),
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
                            '${widget.pageNumber} • ${widget.pageNumber.isOdd ? "Kanan" : "Kiri"}',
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

        _pageFuture ??=
            MushafRepository.instance.loadCachedPage(widget.pageNumber);

        return FutureBuilder<MushafPage?>(
          future: _pageFuture,
          builder: (context, snapshot) {
            final page = snapshot.data;
            if (page == null) {
              return Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius:
                      BorderRadius.circular(widget.fullScreen ? 12 : 20),
                  border: Border.all(color: border, width: 1.4),
                ),
                alignment: Alignment.center,
                child: const CircularProgressIndicator(
                  color: AppColors.accentSage,
                ),
              );
            }
            return widget.pageBuilder(context, page);
          },
        );
      },
    );
  }
}
