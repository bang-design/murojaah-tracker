import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/repositories/mushaf_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../audio_murojaah/audio_murojaah_page.dart';
import '../home/home_hub_page.dart';
import '../memorize/memorize_page.dart';
import '../review_blur/review_blur_page.dart';
import '../stats/stats_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _selectedIndex = 0; // Default: Beranda Hub
  late int _currentPage;
  late final PageController _tabController;
  bool _fullScreen = false;

  @override
  void initState() {
    super.initState();
    _currentPage = SettingsRepository.instance.current.lastOpenedPage;
    _tabController = PageController();
  }

  @override
  void dispose() {
    _tabController.dispose();
    if (_fullScreen) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
    super.dispose();
  }

  void _setFullScreen(bool enabled) {
    if (_fullScreen == enabled) return;
    HapticHelper.lightTap();
    setState(() => _fullScreen = enabled);
    if (enabled) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    } else {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    }
  }

  void _updatePage(int newPage) {
    final clamped = newPage.clamp(1, AppConstants.totalMushafPages);
    setState(() {
      _currentPage = clamped;
    });
    SettingsRepository.instance.setLastOpenedPage(clamped);
  }

  void _selectTab(int index) {
    if (index == _selectedIndex) return;
    _setFullScreen(false);
    setState(() => _selectedIndex = index);
    _tabController.animateToPage(
      index,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeInOutCubic,
    );
  }

  void _openJumpToPageDialog() {
    final controller = TextEditingController(text: '$_currentPage');
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lompat ke Halaman'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Masukkan nomor 1 - 604',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            style:
                FilledButton.styleFrom(backgroundColor: AppColors.accentSage),
            onPressed: () {
              final parsed = int.tryParse(controller.text.trim());
              if (parsed != null &&
                  parsed >= 1 &&
                  parsed <= AppConstants.totalMushafPages) {
                HapticHelper.pageFlip();
                _updatePage(parsed);
              }
              Navigator.of(ctx).pop();
            },
            child: const Text('Buka'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final pageInfo = MushafRepository.instance.getPageSync(_currentPage);
    final supportsFullScreen = _selectedIndex == 1 || _selectedIndex == 3;
    final isFullScreenActive = _fullScreen && supportsFullScreen;

    final pages = <Widget>[
      HomeHubPage(
        isActive: _selectedIndex == 0,
        onOpenTabWithPage: (idx, page) {
          HapticHelper.lightTap();
          _updatePage(page);
          _selectTab(idx);
        },
      ),
      MemorizePage(
        currentPage: _currentPage,
        fullScreen: isFullScreenActive,
        onExitFullScreen: () => _setFullScreen(false),
        onPageChanged: _updatePage,
      ),
      AudioMurojaahPage(
        currentPage: _currentPage,
        onPageChanged: _updatePage,
      ),
      ReviewBlurPage(
        currentPage: _currentPage,
        fullScreen: isFullScreenActive,
        onExitFullScreen: () => _setFullScreen(false),
        onPageChanged: _updatePage,
      ),
    ];

    final isHomeTab = _selectedIndex == 0;
    final showTopOverlay = !isHomeTab && !isFullScreenActive;

    return Scaffold(
      bottomNavigationBar: isFullScreenActive
          ? null
          : SafeArea(
              top: false,
              child: DashboardNavigationBar(
                selectedIndex: _selectedIndex,
                onDestinationSelected: (index) {
                  HapticHelper.lightTap();
                  _selectTab(index);
                },
              ),
            ),
      body: SafeArea(
        top: !isFullScreenActive && !isHomeTab,
        bottom: false,
        child: Stack(
          children: [
            PageView(
              controller: _tabController,
              physics: const NeverScrollableScrollPhysics(),
              children: [
                for (final page in pages) _KeepAlivePage(child: page),
              ],
            ),

            // Top Floating Header hanya muncul di tab Mushaf (Hafalan, Audio, Muroja'ah) saat tidak Full Screen
            if (showTopOverlay)
              Positioned(
                top: 8,
                left: 16,
                right: 16,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    GestureDetector(
                      onTap: _openJumpToPageDialog,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: (isDark
                                  ? AppColors.darkSurface
                                  : AppColors.lightSurface)
                              .withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: isDark
                                ? AppColors.darkPaperBorder
                                : AppColors.lightPaperBorder,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.menu_book_rounded,
                              size: 16,
                              color: AppColors.accentSage,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Hal. $_currentPage • Juz ${pageInfo.juzNumber}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 4),
                            const Icon(Icons.keyboard_arrow_down_rounded,
                                size: 16),
                          ],
                        ),
                      ),
                    ),

                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Tombol Full Screen Nyata (khusus tab Hafalan & Muroja'ah)
                        if (supportsFullScreen) ...[
                          IconButton.filledTonal(
                            style: IconButton.styleFrom(
                              backgroundColor: (isDark
                                      ? AppColors.darkSurface
                                      : AppColors.lightSurface)
                                  .withValues(alpha: 0.94),
                              side: BorderSide(
                                color: isDark
                                    ? AppColors.darkPaperBorder
                                    : AppColors.lightPaperBorder,
                              ),
                            ),
                            onPressed: () => _setFullScreen(true),
                            icon: const Icon(
                              Icons.fullscreen_rounded,
                              size: 21,
                              color: AppColors.accentSage,
                            ),
                            tooltip: 'Layar Penuh',
                          ),
                          const SizedBox(width: 6),
                        ],
                        IconButton.filledTonal(
                          style: IconButton.styleFrom(
                            backgroundColor: (isDark
                                    ? AppColors.darkSurface
                                    : AppColors.lightSurface)
                                .withValues(alpha: 0.94),
                            side: BorderSide(
                              color: isDark
                                  ? AppColors.darkPaperBorder
                                  : AppColors.lightPaperBorder,
                            ),
                          ),
                          onPressed: () {
                            HapticHelper.lightTap();
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => StatsScreen(
                                  onSelectPageForReview: (pageNum) {
                                    Navigator.of(context).pop();
                                    _updatePage(pageNum);
                                    _selectTab(3);
                                  },
                                ),
                              ),
                            );
                          },
                          icon: const Icon(Icons.insights_rounded, size: 20),
                          tooltip: 'Statistik 30 Juz',
                        ),
                      ],
                    ),
                  ],
                ),
              ),

          ],
        ),
      ),
    );
  }
}

class _KeepAlivePage extends StatefulWidget {
  final Widget child;

  const _KeepAlivePage({required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin<_KeepAlivePage> {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

class DashboardNavigationBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const DashboardNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.07),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: NavigationBar(
          height: 70,
          backgroundColor: Colors.transparent,
          selectedIndex: selectedIndex,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          onDestinationSelected: onDestinationSelected,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Beranda',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_stories_outlined),
              selectedIcon: Icon(Icons.auto_stories_rounded),
              label: 'Hafalan',
            ),
            NavigationDestination(
              icon: Icon(Icons.headphones_outlined),
              selectedIcon: Icon(Icons.headphones_rounded),
              label: 'Audio',
            ),
            NavigationDestination(
              icon: Icon(Icons.blur_on_rounded),
              selectedIcon: Icon(Icons.blur_on_rounded),
              label: "Muroja'ah",
            ),
          ],
        ),
      ),
    );
  }
}
