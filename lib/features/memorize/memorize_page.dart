import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/datasources/local_database.dart';
import '../../data/repositories/mushaf_repository.dart';
import 'widgets/interactive_mushaf_pager.dart';
import 'widgets/mushaf_15_line_sheet.dart';

class MemorizePage extends StatefulWidget {
  final int currentPage;
  final bool fullScreen;
  final VoidCallback? onExitFullScreen;
  final ValueChanged<int> onPageChanged;

  const MemorizePage({
    super.key,
    required this.currentPage,
    required this.fullScreen,
    this.onExitFullScreen,
    required this.onPageChanged,
  });

  @override
  State<MemorizePage> createState() => _MemorizePageState();
}

class _MemorizePageState extends State<MemorizePage> {
  int? _highlightedLine;
  bool _isCurrentMemorized = false;

  @override
  void initState() {
    super.initState();
    _loadMemorizedFlag();
  }

  @override
  void didUpdateWidget(covariant MemorizePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage) {
      _highlightedLine = null;
      _loadMemorizedFlag();
    }
  }

  Future<void> _loadMemorizedFlag() async {
    final stat =
        await LocalDatabase.instance.getStatForPage(widget.currentPage);
    if (!mounted) return;
    setState(() => _isCurrentMemorized = stat.isMemorized);
  }

  Future<void> _toggleMemorized() async {
    HapticHelper.pageFlip();
    final nextVal = !_isCurrentMemorized;
    await MushafRepository.instance.markPageMemorized(
      widget.currentPage,
      isMemorized: nextVal,
    );
    if (!mounted) return;
    setState(() => _isCurrentMemorized = nextVal);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          nextVal
              ? 'Halaman ${widget.currentPage} ditandai Sudah Hafal'
              : 'Status hafalan Halaman ${widget.currentPage} dibatalkan',
        ),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        InteractiveMushafPager(
          currentPage: widget.currentPage,
          onPageChanged: widget.onPageChanged,
          fullScreen: widget.fullScreen,
          onExitFullScreen: widget.onExitFullScreen,
          pagePadding: widget.fullScreen
              ? const EdgeInsets.fromLTRB(6, 10, 6, 10)
              : const EdgeInsets.fromLTRB(12, 68, 12, 64),
          pageBuilder: (context, pageData) {
            return Mushaf15LineSheet(
              page: pageData,
              fullScreen: widget.fullScreen,
              onExitFullScreen: widget.onExitFullScreen,
              showRasulAyat: false,
              highlightedLine: _highlightedLine,
              onLineTap: (lineNum) {
                HapticHelper.lightTap();
                setState(() {
                  _highlightedLine =
                      _highlightedLine == lineNum ? null : lineNum;
                });
              },
            );
          },
        ),

        // Tombol Tandai Hafal cepat di pojok kanan bawah di atas nav (sembunyi saat Full Screen)
        if (!widget.fullScreen)
          Positioned(
            right: 18,
            bottom: 12,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: _isCurrentMemorized
                    ? AppColors.statusMutqin
                    : AppColors.accentSage,
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: _toggleMemorized,
              icon: Icon(
                _isCurrentMemorized
                    ? Icons.check_circle_rounded
                    : Icons.bookmark_add_rounded,
                size: 16,
              ),
              label: Text(
                _isCurrentMemorized ? 'Sudah Hafal' : 'Tandai Hafal',
                style: const TextStyle(fontSize: 12),
              ),
            ),
          ),

        if (_highlightedLine != null && !widget.fullScreen)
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
    );
  }
}
