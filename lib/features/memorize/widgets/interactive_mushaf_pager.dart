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
  final bool showZoomControls;

  const InteractiveMushafPager({
    super.key,
    required this.currentPage,
    required this.onPageChanged,
    required this.pageBuilder,
    this.pagePadding = const EdgeInsets.all(12),
    this.showZoomControls = true,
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
    // Maju ke halaman berikutnya (delta < 0 di PageView RTL/LTR)
    if (delta < 0) {
      // Dari halaman genap (kiri) ke ganjil berikutnya (kanan) = balik lembar baru!
      return pageNum.isEven;
    }
    // Mundur ke halaman sebelumnya (delta > 0)
    if (delta > 0) {
      // Dari halaman ganjil (kanan) ke genap sebelumnya (kiri) = balik lembar sebelumnya!
      return pageNum.isOdd && pageNum > 1;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: [
        GestureDetector(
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
                // Kunci geser halaman saat sedang di-zoom agar jari bebas menggeser area baca
                physics: _isZoomed
                    ? const NeverScrollableScrollPhysics()
                    : const BouncingScrollPhysics(),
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
                  widget.onPageChanged(nextPage);
                },
                itemBuilder: (context, index) {
                  final pageData =
                      MushafRepository.instance.getPageSync(index + 1);
                  final delta = index - _currentPageOffset;
                  final isSheetFlip = _isSheetFlipTransition(index, delta);

                  Widget content = Directionality(
                    textDirection: TextDirection.ltr,
                    child: Padding(
                      padding: widget.pagePadding,
                      child: widget.pageBuilder(context, pageData),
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
        ),

        // Kontrol Zoom Mengambang (-, 100%, +) ramah penglihatan
        if (widget.showZoomControls)
          Positioned(
            left: 18,
            bottom: 96,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: (isDark ? AppColors.darkSurface : AppColors.lightSurface)
                    .withValues(alpha: 0.92),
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
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _zoomScale > 1.01
                        ? () => _setZoom(_zoomScale - 0.35)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Icon(
                        Icons.remove_rounded,
                        size: 16,
                        color: _zoomScale > 1.01
                            ? AppColors.accentSage
                            : Colors.grey,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => _setZoom(1.0),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Text(
                        '${(_zoomScale * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.accentSage,
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _zoomScale < AppConstants.maxZoomScale - 0.05
                        ? () => _setZoom(_zoomScale + 0.35)
                        : null,
                    child: Padding(
                      padding: const EdgeInsets.all(5),
                      child: Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: _zoomScale < AppConstants.maxZoomScale - 0.05
                            ? AppColors.accentSage
                            : Colors.grey,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
