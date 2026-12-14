import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../core/utils/prayer_time_calculator.dart';
import '../../data/datasources/local_database.dart';
import '../../data/models/activity_log.dart';
import '../../data/models/user_settings.dart';
import '../../data/repositories/location_service.dart';
import '../../data/repositories/mushaf_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../ai_coach/ai_coach_screen.dart';
import '../calendar/calendar_screen.dart';
import '../downloads/mushaf_download_screen.dart';
import '../settings/settings_screen.dart';
import '../stats/stats_screen.dart';
import '../targets/targets_screen.dart';

class HomeHubPage extends StatefulWidget {
  final bool isActive;
  final ValueChanged<int> onOpenTab;
  final void Function(int tabIndex, int pageNumber) onOpenTabWithPage;

  const HomeHubPage({
    super.key,
    this.isActive = true,
    required this.onOpenTab,
    required this.onOpenTabWithPage,
  });

  @override
  State<HomeHubPage> createState() => _HomeHubPageState();
}

class _HomeHubPageState extends State<HomeHubPage> {
  Timer? _clockTimer;
  final ValueNotifier<DateTime> _clockNotifier =
      ValueNotifier<DateTime>(DateTime.now());

  int _memorizedPages = 0;
  int _streakDays = 0;
  int _todayNewCount = 0;
  int _todayMurojaahCount = 0;
  bool _updatingLocation = false;

  @override
  void initState() {
    super.initState();
    _syncClockTimer();
    _refreshStats();
  }

  @override
  void didUpdateWidget(covariant HomeHubPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) {
      _syncClockTimer();
      if (widget.isActive) {
        _clockNotifier.value = DateTime.now();
        _refreshStats();
      }
    }
  }

  void _syncClockTimer() {
    if (widget.isActive) {
      _clockTimer ??= Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          _clockNotifier.value = DateTime.now();
        }
      });
    } else {
      _clockTimer?.cancel();
      _clockTimer = null;
    }
  }

  Future<void> _refreshStats() async {
    final stats = await LocalDatabase.instance.getAllStats();
    final streak = await LocalDatabase.instance.computeCurrentStreak();
    final todayKey = ActivityLog.formatDateKey(DateTime.now());
    final todayLogs = await LocalDatabase.instance.getLogsForDateKey(todayKey);

    if (!mounted) return;
    setState(() {
      _memorizedPages = stats.where((s) => s.isMemorized).length;
      _streakDays = streak;
      _todayNewCount = todayLogs
          .where((l) => l.isMemorize)
          .map((e) => e.pageNumber)
          .toSet()
          .length;
      _todayMurojaahCount = todayLogs
          .where((l) => !l.isMemorize)
          .map((e) => e.pageNumber)
          .toSet()
          .length;
    });
  }

  Future<void> _onTapUpdateLocation() async {
    if (_updatingLocation) return;
    HapticHelper.lightTap();
    setState(() => _updatingLocation = true);

    final result = await LocationService.instance.updateCurrentLocationOnline();
    if (!mounted) return;
    setState(() => _updatingLocation = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _openProfileSettings() async {
    HapticHelper.lightTap();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const SettingsScreen(),
      ),
    );
    _refreshStats();
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    _clockNotifier.dispose();
    super.dispose();
  }

  /// Jam sekarang ringkas tanpa detik (HH:mm)
  String _formatClock(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String _formatHm(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  /// Hitung mundur menuju waktu sholat berikutnya tetap lengkap (-HH:mm:ss)
  String _formatCountdown(Duration d) {
    if (d.isNegative) return '00:00:00';
    final h = d.inHours.toString().padLeft(2, '0');
    final m = (d.inMinutes % 60).toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '-$h:$m:$s';
  }

  String _formatGregorianDate(DateTime dt) {
    const days = [
      'Senin',
      'Selasa',
      'Rabu',
      'Kamis',
      'Jumat',
      'Sabtu',
      'Ahad',
    ];
    const months = [
      'Januari',
      'Februari',
      'Maret',
      'April',
      'Mei',
      'Juni',
      'Juli',
      'Agustus',
      'September',
      'Oktober',
      'November',
      'Desember',
    ];
    final dayName = days[(dt.weekday - 1).clamp(0, 6)];
    final monthName = months[(dt.month - 1).clamp(0, 11)];
    return '$dayName, ${dt.day} $monthName ${dt.year}';
  }

  IconData _themeIcon(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => Icons.light_mode_rounded,
      ThemeMode.dark => Icons.dark_mode_rounded,
      ThemeMode.system => Icons.brightness_auto_rounded,
    };
  }

  String _themeLabel(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => 'Terang',
      ThemeMode.dark => 'Gelap',
      ThemeMode.system => 'Ikuti HP',
    };
  }

  Widget _buildProfileAvatar(UserSettings settings) {
    if (settings.cloudPhotoUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Image.network(
          settings.cloudPhotoUrl,
          width: 48,
          height: 48,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _buildFallbackLogoAvatar(),
        ),
      );
    }
    return _buildFallbackLogoAvatar();
  }

  Widget _buildFallbackLogoAvatar() {
    return ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: Image.asset(
        'assets/images/app_logo.png',
        width: 48,
        height: 48,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: AppColors.accentSage.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(13),
          ),
          child: const Icon(
            Icons.auto_stories_rounded,
            color: AppColors.accentSage,
            size: 24,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = (isDark ? AppColors.darkSurface : AppColors.lightSurface)
        .withValues(alpha: isDark ? 0.84 : 0.88);
    final border = isDark
        ? AppColors.darkPaperBorder.withValues(alpha: 0.85)
        : const Color(0xFFD5C49E).withValues(alpha: 0.72);
    final secondaryText =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return ValueListenableBuilder<UserSettings>(
      valueListenable: SettingsRepository.instance.notifier,
      builder: (context, settings, _) {
        final totalTarget = settings.totalTargetPages.clamp(1, 604);
        final overallProgress = (_memorizedPages / totalTarget).clamp(0.0, 1.0);
        final murojaahTarget = settings.dailyMurojaahPagesTarget.clamp(1, 100);
        final todayMurojaahProgress =
            (_todayMurojaahCount / murojaahTarget).clamp(0.0, 1.0);

        return Stack(
          fit: StackFit.expand,
          children: [
            // Latar Belakang Mihrab Hijau Emas Elegan (Full Edge-to-Edge)
            Positioned.fill(
              child: RepaintBoundary(
                child: Image.asset(
                  'assets/images/home_bg_mihrab.png',
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  errorBuilder: (context, error, stackTrace) => DecoratedBox(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.darkBackground
                          : AppColors.lightBackground,
                    ),
                  ),
                ),
              ),
            ),

            // Lapisan adaptif halus agar teks & kartu selalu nyaman dibaca
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: isDark
                        ? [
                            const Color(0xFF0E1714).withValues(alpha: 0.72),
                            const Color(0xFF0E1714).withValues(alpha: 0.84),
                          ]
                        : [
                            const Color(0xFFFBF8F1).withValues(alpha: 0.14),
                            const Color(0xFFFBF8F1).withValues(alpha: 0.28),
                          ],
                  ),
                ),
              ),
            ),

            RefreshIndicator(
              onRefresh: _refreshStats,
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  topInset + 16,
                  16,
                  bottomInset + 108,
                ),
                children: [
                  // 1. Kartu Profil Penghafal + Status Cloud + Streak + Tombol Cepat Ganti Tema
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: _openProfileSettings,
                                child: Row(
                                  children: [
                                    _buildProfileAvatar(settings),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Assalamu\'alaikum,',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: secondaryText,
                                            ),
                                          ),
                                          Text(
                                            settings.userName,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 17,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Icon(
                                                settings.isCloudSignedIn
                                                    ? Icons.cloud_done_rounded
                                                    : Icons
                                                        .cloud_outlined,
                                                size: 13,
                                                color: settings.isCloudSignedIn
                                                    ? AppColors.statusMutqin
                                                    : secondaryText,
                                              ),
                                              const SizedBox(width: 4),
                                              Flexible(
                                                child: Text(
                                                  settings.isCloudSignedIn
                                                      ? settings
                                                          .cloudAccountEmail
                                                      : 'Ketuk untuk Cloud Backup',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        settings.isCloudSignedIn
                                                            ? AppColors
                                                                .statusMutqin
                                                            : secondaryText,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () async {
                                HapticHelper.lightTap();
                                await SettingsRepository.instance
                                    .cycleThemeMode();
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: AppColors.accentSage
                                      .withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _themeIcon(settings.themeMode),
                                      size: 15,
                                      color: AppColors.accentSage,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      _themeLabel(settings.themeMode),
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.accentSage,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: _MiniPillStat(
                                icon: Icons.bookmark_added_rounded,
                                label: 'Hafal',
                                value: '$_memorizedPages / $totalTarget hal',
                                color: AppColors.accentSage,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _MiniPillStat(
                                icon: Icons.local_fire_department_rounded,
                                label: 'Streak Aktif',
                                value: '$_streakDays hari',
                                color: AppColors.accentGold,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),

                  // 2. Kartu Jam (HH:mm tanpa detik) + Hitung Mundur Sholat (-HH:mm:ss) terisolasi
                  ValueListenableBuilder<DateTime>(
                    valueListenable: _clockNotifier,
                    builder: (context, now, _) {
                      final schedule =
                          PrayerTimeCalculator.calculateFromCoordinates(
                        latitude: settings.latitude,
                        longitude: settings.longitude,
                        addressLabel: settings.currentAddress,
                        date: now,
                      );
                      final nextPrayer = schedule.nextPrayer(now);
                      final countdown = nextPrayer.value.difference(now);
                      final hijri = PrayerTimeCalculator.toHijri(now);

                      return Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isDark
                                ? const [
                                    Color(0xFF1A2C27),
                                    Color(0xFF141B19),
                                  ]
                                : const [
                                    Color(0xFF2E6F5E),
                                    Color(0xFF225447),
                                  ],
                          ),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _formatClock(now),
                                      style: const TextStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.white,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${_formatGregorianDate(now)} • ${hijri.formatted}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: Colors.white
                                            .withValues(alpha: 0.85),
                                      ),
                                    ),
                                  ],
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        'Menuju ${nextPrayer.key}',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          color: Colors.white
                                              .withValues(alpha: 0.85),
                                        ),
                                      ),
                                      Text(
                                        _formatCountdown(countdown),
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // Tombol Interaktif Lokasi GPS
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: _onTapUpdateLocation,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 7),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.25),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    if (_updatingLocation)
                                      const SizedBox(
                                        width: 15,
                                        height: 15,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    else
                                      const Icon(
                                        Icons.my_location_rounded,
                                        size: 15,
                                        color: Colors.white,
                                      ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        '${settings.currentAddress} (${schedule.city.tzLabel})',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.18),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        _updatingLocation
                                            ? 'Mencari...'
                                            : 'Perbarui',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),

                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: schedule.fivePrayers.map((p) {
                                final isNext = p.key == nextPrayer.key;
                                return Expanded(
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(
                                        horizontal: 2.5),
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 8),
                                    decoration: BoxDecoration(
                                      color: isNext
                                          ? Colors.white.withValues(alpha: 0.24)
                                          : Colors.white
                                              .withValues(alpha: 0.09),
                                      borderRadius: BorderRadius.circular(12),
                                      border: isNext
                                          ? Border.all(
                                              color: Colors.white
                                                  .withValues(alpha: 0.55),
                                            )
                                          : null,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          p.key,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: isNext
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: Colors.white
                                                .withValues(alpha: 0.9),
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          _formatHm(p.value),
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 14),

                  // 3. Kartu Lanjutkan Terakhir Dibaca + Progres Target Hari Ini
                  ValueListenableBuilder<int>(
                    valueListenable:
                        SettingsRepository.instance.lastOpenedPageNotifier,
                    builder: (context, lastOpenedPage, _) {
                      final lastPageData = MushafRepository.instance
                          .getPageSync(lastOpenedPage);
                      return Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'TERAKHIR DIBACA / DIHAFAL',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          letterSpacing: 0.9,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.accentSage,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Halaman ${lastPageData.pageNumber} • ${lastPageData.surahNameLatin}',
                                        style: const TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Juz ${lastPageData.juzNumber} • ${lastPageData.isRightPage ? "Halaman Kanan" : "Halaman Kiri"}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: secondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.accentSage,
                                  ),
                                  onPressed: () {
                                    HapticHelper.lightTap();
                                    widget.onOpenTabWithPage(1, lastOpenedPage);
                                  },
                                  icon: const Icon(Icons.play_arrow_rounded,
                                      size: 18),
                                  label: const Text('Lanjut'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Divider(height: 1, color: border),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Murojaah Hari Ini: $_todayMurojaahCount / $murojaahTarget hal',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  'Baru: $_todayNewCount / ${settings.dailyNewPagesTarget} hal',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: secondaryText,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: LinearProgressIndicator(
                                value: todayMurojaahProgress,
                                minHeight: 7,
                                backgroundColor:
                                    AppColors.accentSage.withValues(alpha: 0.14),
                                color: AppColors.accentSage,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Progres Total Target: ${(overallProgress * 100).toStringAsFixed(1)}% ($_memorizedPages/$totalTarget halaman)',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: secondaryText,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),

                  const SizedBox(height: 18),

                  // 4. Pintu Masuk 3 Fitur Utama
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: border),
                      ),
                      child: const Text(
                        'Mode Utama Mushaf',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _PrimaryFeatureCard(
                          icon: Icons.menu_book_rounded,
                          title: 'Hafalan',
                          subtitle: '15 Baris + Zoom',
                          color: AppColors.accentSage,
                          onTap: () => widget.onOpenTab(1),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PrimaryFeatureCard(
                          icon: Icons.headphones_rounded,
                          title: 'Audio',
                          subtitle: 'Repeat & Loop',
                          color: const Color(0xFF3A6EA5),
                          onTap: () => widget.onOpenTab(2),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _PrimaryFeatureCard(
                          icon: Icons.blur_on_rounded,
                          title: "Muroja'ah",
                          subtitle: 'Ra\'sul Ayat',
                          color: AppColors.accentGold,
                          onTap: () => widget.onOpenTab(3),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 18),

                  // 5. Grid Menu Pendukung Lengkap
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: border),
                      ),
                      child: const Text(
                        'Pendukung & Analisis',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 2.15,
                    children: [
                      _SupportMenuTile(
                        icon: Icons.insights_rounded,
                        title: 'Statistik 30 Juz',
                        subtitle: 'Grafik & peta ingatan',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => StatsScreen(
                                onSelectPageForReview: (p) {
                                  Navigator.of(context).pop();
                                  widget.onOpenTabWithPage(3, p);
                                },
                              ),
                            ),
                          );
                          _refreshStats();
                        },
                      ),
                      _SupportMenuTile(
                        icon: Icons.calendar_month_rounded,
                        title: 'Kalender',
                        subtitle: 'Riwayat harian',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => CalendarScreen(
                                onOpenPage: (p) {
                                  Navigator.of(context).pop();
                                  widget.onOpenTabWithPage(1, p);
                                },
                              ),
                            ),
                          );
                          _refreshStats();
                        },
                      ),
                      _SupportMenuTile(
                        icon: Icons.flag_rounded,
                        title: 'Target Hafalan',
                        subtitle: 'Estimasi khatam',
                        onTap: () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const TargetsScreen(),
                            ),
                          );
                          _refreshStats();
                        },
                      ),
                      _SupportMenuTile(
                        icon: Icons.auto_awesome_rounded,
                        title: 'AI Coach',
                        subtitle: 'Gemini Online & lokal',
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => AiCoachScreen(
                                onSelectPageForReview: (p) {
                                  Navigator.of(context).pop();
                                  widget.onOpenTabWithPage(3, p);
                                },
                              ),
                            ),
                          );
                        },
                      ),
                      ValueListenableBuilder<Set<int>>(
                        valueListenable:
                            MushafRepository.instance.downloadedPagesNotifier,
                        builder: (context, downloaded, _) {
                          return _SupportMenuTile(
                            icon: Icons.download_for_offline_rounded,
                            title: 'Unduh Mushaf',
                            subtitle: '${downloaded.length}/604 hal. offline',
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => MushafDownloadScreen(
                                    onOpenPage: (p) =>
                                        widget.onOpenTabWithPage(1, p),
                                  ),
                                ),
                              );
                            },
                          );
                        },
                      ),
                      _SupportMenuTile(
                        icon: Icons.tune_rounded,
                        title: 'Profil & Cloud',
                        subtitle: 'Google Drive, tema, GPS',
                        onTap: _openProfileSettings,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MiniPillStat extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _MiniPillStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontSize: 11),
                ),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PrimaryFeatureCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _PrimaryFeatureCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        HapticHelper.lightTap();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: (isDark ? AppColors.darkSurface : AppColors.lightSurface)
              .withValues(alpha: isDark ? 0.84 : 0.88),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark
                ? AppColors.darkPaperBorder.withValues(alpha: 0.85)
                : const Color(0xFFD5C49E).withValues(alpha: 0.72),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 20, color: color),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportMenuTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _SupportMenuTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () {
        HapticHelper.lightTap();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: (isDark ? AppColors.darkSurface : AppColors.lightSurface)
              .withValues(alpha: isDark ? 0.84 : 0.88),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: isDark
                ? AppColors.darkPaperBorder.withValues(alpha: 0.85)
                : const Color(0xFFD5C49E).withValues(alpha: 0.72),
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.accentSage.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, size: 19, color: AppColors.accentSage),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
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
