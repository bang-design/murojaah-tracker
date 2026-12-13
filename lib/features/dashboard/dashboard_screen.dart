import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../ai_coach/ai_coach_bottom_sheet.dart';
import '../audio_murojaah/audio_murojaah_page.dart';
import '../memorize/memorize_page.dart';
import '../review_blur/review_blur_page.dart';
import '../stats/stats_bottom_sheet.dart';
import 'widgets/floating_glass_nav.dart';
import 'widgets/top_utility_bar.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _tabIndex = 0; // 0 = Hafal, 1 = Audio, 2 = Murojaah Blur + Ra'sul Ayat
  int _currentPage = 1;
  bool _focusMode = false;

  void _openStatsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => StatsBottomSheet(
        onJumpToPage: (page) {
          setState(() {
            _currentPage = page;
            _tabIndex = 2;
          });
        },
      ),
    );
  }

  void _openAiCoachSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => AiCoachBottomSheet(
        onOpenMurojaahPage: (page) {
          setState(() {
            _currentPage = page;
            _tabIndex = 2;
          });
        },
      ),
    );
  }

  void _openQuickJumpDialog() {
    final controller = TextEditingController(text: '$_currentPage');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Buka Halaman Mushaf'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            hintText: 'Masukkan nomor 1 - 604',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.accentSage),
            onPressed: () {
              final parsed = int.tryParse(controller.text);
              if (parsed != null &&
                  parsed >= 1 &&
                  parsed <= AppConstants.totalMushafPages) {
                setState(() => _currentPage = parsed);
              }
              Navigator.pop(context);
            },
            child: const Text('Buka'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 3 Halaman Utama dalam 1 Dashboard
          IndexedStack(
            index: _tabIndex,
            children: [
              MemorizePage(
                currentPage: _currentPage,
                focusMode: _focusMode,
                onPageChanged: (p) => setState(() => _currentPage = p),
                onToggleFocusMode: () =>
                    setState(() => _focusMode = !_focusMode),
              ),
              AudioMurojaahPage(
                currentPage: _currentPage,
                onPageChanged: (p) => setState(() => _currentPage = p),
              ),
              ReviewBlurPage(
                currentPage: _currentPage,
                onPageChanged: (p) => setState(() => _currentPage = p),
              ),
            ],
          ),

          // Top Bar Minimalis (Sembunyi otomatis saat Focus Mode di Halaman 1)
          if (!(_tabIndex == 0 && _focusMode))
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: TopUtilityBar(
                currentPage: _currentPage,
                onOpenStats: _openStatsSheet,
                onOpenAiCoach: _openAiCoachSheet,
                onOpenPageJump: _openQuickJumpDialog,
              ),
            ),

          // Floating Glass Pill Navigation Bar
          if (!(_tabIndex == 0 && _focusMode))
            Positioned(
              bottom: 18,
              left: 0,
              right: 0,
              child: Center(
                child: FloatingGlassNav(
                  currentIndex: _tabIndex,
                  onTap: (idx) => setState(() {
                    _tabIndex = idx;
                    _focusMode = false;
                  }),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
