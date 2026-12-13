import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/repositories/mushaf_repository.dart';
import 'widgets/mushaf_15_line_sheet.dart';

class MemorizePage extends StatefulWidget {
  final int currentPage;
  final bool focusMode;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onToggleFocusMode;

  const MemorizePage({
    super.key,
    required this.currentPage,
    required this.focusMode,
    required this.onPageChanged,
    required this.onToggleFocusMode,
  });

  @override
  State<MemorizePage> createState() => _MemorizePageState();
}

class _MemorizePageState extends State<MemorizePage> {
  late PageController _pageController;
  int? _highlightedLine;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      initialPage: widget.currentPage - 1,
      viewportFraction: 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant MemorizePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage &&
        _pageController.hasClients &&
        _pageController.page?.round() != widget.currentPage - 1) {
      _pageController.jumpToPage(widget.currentPage - 1);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onToggleFocusMode,
      child: Stack(
        children: [
          // RTL PageView: Swipe ke kanan->kiri bergerak maju (Hal 1 -> Hal 2 -> dst)
          // allowImplicitScrolling merender halaman kiri & kanan sekaligus agar bebas gap!
          Directionality(
            textDirection: TextDirection.rtl,
            child: PageView.builder(
              controller: _pageController,
              allowImplicitScrolling: true,
              itemCount: AppConstants.totalMushafPages,
              onPageChanged: (index) {
                final nextPage = index + 1;
                // Bedakan sensasi balik lembar (genap ke ganjil) vs geser hamparan
                if (nextPage.isOdd && nextPage > 1) {
                  HapticHelper.pageFlip();
                } else {
                  HapticHelper.lightTap();
                }
                setState(() => _highlightedLine = null);
                widget.onPageChanged(nextPage);
              },
              itemBuilder: (context, index) {
                final pageData = MushafRepository.instance.getPageSync(index + 1);
                return Directionality(
                  textDirection: TextDirection.ltr,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      12,
                      widget.focusMode ? 12 : 68,
                      12,
                      widget.focusMode ? 16 : 92,
                    ),
                    child: Mushaf15LineSheet(
                      page: pageData,
                      highlightedLine: _highlightedLine,
                      onLineTap: (lineNum) {
                        HapticHelper.lightTap();
                        setState(() {
                          _highlightedLine =
                              _highlightedLine == lineNum ? null : lineNum;
                        });
                      },
                    ),
                  ),
                );
              },
            ),
          ),

          // Indikator kecil mode sorot baris saat aktif
          if (_highlightedLine != null && !widget.focusMode)
            Positioned(
              top: 76,
              left: 24,
              child: GestureDetector(
                onTap: () => setState(() => _highlightedLine = null),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.accentSage,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    'Fokus Baris $_highlightedLine • Ketuk untuk reset',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
