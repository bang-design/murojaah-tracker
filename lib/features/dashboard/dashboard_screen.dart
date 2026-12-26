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
  bool _fullScreen = false;

  @override
  void initState() {
    super.initState();
    _currentPage = SettingsRepository.instance.current.lastOpenedPage;
  }

  @override
  void dispose() {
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
        onOpenTab: (idx) {
          HapticHelper.lightTap();
          _setFullScreen(false);
          setState(() => _selectedIndex = idx);
        },
        onOpenTabWithPage: (idx, page) {
          HapticHelper.lightTap();
          _updatePage(page);
          _setFullScreen(false);
          setState(() => _selectedIndex = idx);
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
      body: SafeArea(
        top: !isFullScreenActive && !isHomeTab,
        bottom: !isFullScreenActive && !isHomeTab,
        child: Stack(
          children: [
            IndexedStack(
              index: _selectedIndex,
              children: pages,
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
                                    setState(() => _selectedIndex = 3);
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

            // Floating Bottom Navigation Pill (4 Tab: Beranda, Hafalan, Audio, Muroja'ah)
            if (!isFullScreenActive)
              Positioned(
                bottom:
                    isHomeTab ? MediaQuery.paddingOf(context).bottom + 14 : 14,
                left: 16,
                right: 16,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  decoration: BoxDecoration(
                    color: (isDark
                            ? AppColors.darkSurface
                            : AppColors.lightSurface)
                        .withValues(alpha: 0.96),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkPaperBorder
                          : AppColors.lightPaperBorder,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black
                            .withValues(alpha: isDark ? 0.38 : 0.08),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      DashboardNavItem(
                        icon: Icons.home_rounded,
                        label: 'Beranda',
                        selected: _selectedIndex == 0,
                        onTap: () {
                          HapticHelper.lightTap();
                          _setFullScreen(false);
                          setState(() => _selectedIndex = 0);
                        },
                      ),
                      DashboardNavItem(
                        icon: Icons.auto_stories_rounded,
                        label: 'Hafalan',
                        selected: _selectedIndex == 1,
                        onTap: () {
                          HapticHelper.lightTap();
                          setState(() => _selectedIndex = 1);
                        },
                      ),
                      DashboardNavItem(
                        icon: Icons.headphones_rounded,
                        label: 'Audio',
                        selected: _selectedIndex == 2,
                        onTap: () {
                          HapticHelper.lightTap();
                          _setFullScreen(false);
                          setState(() => _selectedIndex = 2);
                        },
                      ),
                      DashboardNavItem(
                        icon: Icons.blur_on_rounded,
                        label: "Muroja'ah",
                        selected: _selectedIndex == 3,
                        onTap: () {
                          HapticHelper.lightTap();
                          setState(() => _selectedIndex = 3);
                        },
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class DashboardNavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const DashboardNavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 88;
          final isDark = Theme.of(context).brightness == Brightness.dark;
          final foregroundColor = selected
              ? Colors.white
              : isDark
                  ? AppColors.darkTextSecondary
                  : AppColors.lightTextSecondary;
          final radius = BorderRadius.circular(24);

          return Semantics(
            button: true,
            selected: selected,
            label: label,
            onTap: onTap,
            child: ExcludeSemantics(
              child: Material(
                color: Colors.transparent,
                borderRadius: radius,
                child: InkWell(
                  borderRadius: radius,
                  onTap: onTap,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    constraints: const BoxConstraints(minHeight: 48),
                    padding: EdgeInsets.symmetric(
                      vertical: compact ? 6 : 10,
                      horizontal: 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.accentSage : Colors.transparent,
                      borderRadius: radius,
                    ),
                    child: compact
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon, size: 17, color: foregroundColor),
                              const SizedBox(height: 2),
                              Text(
                                label,
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: foregroundColor,
                                ),
                              ),
                            ],
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(icon, size: 17, color: foregroundColor),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: foregroundColor,
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
