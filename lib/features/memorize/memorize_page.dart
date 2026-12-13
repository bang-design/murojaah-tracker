import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/datasources/local_database.dart';
import '../../data/repositories/mushaf_repository.dart';
import 'widgets/interactive_mushaf_pager.dart';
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
    return GestureDetector(
      onTap: widget.onToggleFocusMode,
      child: Stack(
        children: [
          InteractiveMushafPager(
            currentPage: widget.currentPage,
            onPageChanged: widget.onPageChanged,
            showZoomControls: !widget.focusMode,
            pagePadding: EdgeInsets.fromLTRB(
              12,
              widget.focusMode ? 12 : 68,
              12,
              widget.focusMode ? 16 : 92,
            ),
            pageBuilder: (context, pageData) {
              return Mushaf15LineSheet(
                page: pageData,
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

          // Tombol Tandai Hafal cepat di pojok kanan bawah di atas nav
          if (!widget.focusMode)
            Positioned(
              right: 18,
              bottom: 96,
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
