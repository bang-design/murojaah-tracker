import 'package:flutter/material.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/repositories/mushaf_repository.dart';

class MushafDownloadScreen extends StatefulWidget {
  final ValueChanged<int>? onOpenPage;

  const MushafDownloadScreen({super.key, this.onOpenPage});

  @override
  State<MushafDownloadScreen> createState() => _MushafDownloadScreenState();
}

class _MushafDownloadScreenState extends State<MushafDownloadScreen> {
  bool _isDownloadingAll = false;
  int? _activeJuzDownload;
  bool _cancelRequested = false;
  int _progressDone = 0;
  int _progressTotal = 1;

  Future<void> _startDownloadJuz(int juz) async {
    if (_isDownloadingAll || _activeJuzDownload != null) return;
    HapticHelper.lightTap();
    setState(() {
      _activeJuzDownload = juz;
      _cancelRequested = false;
      _progressDone = MushafRepository.instance.downloadedCountInJuz(juz);
      _progressTotal = MushafRepository.instance.totalPagesInJuz(juz);
    });
    try {
      await MushafRepository.instance.downloadJuz(
        juz,
        isCancelled: () => _cancelRequested,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _progressDone = done;
            _progressTotal = total;
          });
        },
      );
      if (mounted && !_cancelRequested) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Juz $juz selesai diunduh dan siap dipakai offline.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal mengunduh Juz $juz: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _activeJuzDownload = null);
      }
    }
  }

  Future<void> _startDownloadAll() async {
    if (_isDownloadingAll || _activeJuzDownload != null) return;
    HapticHelper.pageFlip();
    setState(() {
      _isDownloadingAll = true;
      _cancelRequested = false;
      _progressDone = MushafRepository.instance.downloadedPages.length;
      _progressTotal = AppConstants.totalMushafPages;
    });
    try {
      await MushafRepository.instance.downloadAllJuz(
        isCancelled: () => _cancelRequested,
        onProgress: (done, total) {
          if (!mounted) return;
          setState(() {
            _progressDone = done;
            _progressTotal = total;
          });
        },
      );
      if (mounted && !_cancelRequested) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Seluruh 30 Juz (604 halaman) siap dipakai offline!'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unduhan terhenti: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isDownloadingAll = false);
      }
    }
  }

  Future<void> _confirmClearAllCache() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus Semua Cache Mushaf?'),
        content: const Text(
          'Halaman yang dihapus dari cache lokal perlu diunduh ulang saat dibuka kembali. Statistik & riwayat hafalan Anda tetap aman.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus Cache'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await MushafRepository.instance.clearAllCache();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Semua cache halaman Mushaf berhasil dibersihkan.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;
    final isBusy = _isDownloadingAll || _activeJuzDownload != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Unduh Mushaf & Juz'),
        actions: [
          ValueListenableBuilder<Set<int>>(
            valueListenable: MushafRepository.instance.downloadedPagesNotifier,
            builder: (context, downloaded, _) {
              if (downloaded.isEmpty || isBusy) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Bersihkan Semua Cache',
                onPressed: _confirmClearAllCache,
                icon: const Icon(Icons.delete_sweep_rounded),
              );
            },
          ),
        ],
      ),
      body: ValueListenableBuilder<Set<int>>(
        valueListenable: MushafRepository.instance.downloadedPagesNotifier,
        builder: (context, downloaded, _) {
          final totalDone = downloaded.length;
          final allComplete = totalDone >= AppConstants.totalMushafPages;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.download_for_offline_rounded,
                          color: AppColors.accentSage,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$totalDone / ${AppConstants.totalMushafPages} Halaman Tersimpan',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                allComplete
                                    ? 'Semua 30 Juz siap dipakai lancar secara offline maupun online.'
                                    : 'Aplikasi hanya merender halaman yang sudah diunduh agar tetap ringan. Unduh per Juz atau seluruh 30 Juz di sini.',
                                style: TextStyle(
                                  fontSize: 12,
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
                    const SizedBox(height: 12),
                    LinearProgressIndicator(
                      value: isBusy
                          ? (_progressDone / _progressTotal).clamp(0.0, 1.0)
                          : (totalDone / AppConstants.totalMushafPages),
                      minHeight: 7,
                      borderRadius: BorderRadius.circular(6),
                      color: AppColors.accentSage,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.accentSage,
                            ),
                            onPressed: (isBusy || allComplete)
                                ? null
                                : _startDownloadAll,
                            icon: const Icon(Icons.cloud_download_rounded,
                                size: 18),
                            label: Text(
                              allComplete
                                  ? 'Semua 30 Juz Terunduh'
                                  : _isDownloadingAll
                                      ? 'Mengunduh $_progressDone/$_progressTotal...'
                                      : 'Unduh Semua 30 Juz',
                            ),
                          ),
                        ),
                        if (isBusy) ...[
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () =>
                                setState(() => _cancelRequested = true),
                            child: const Text('Batal'),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Daftar Juz (1 - 30)',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              ...List.generate(AppConstants.totalJuz, (idx) {
                final juz = idx + 1;
                final startPage = AppConstants.juzStartPage(juz);
                final endPage = AppConstants.juzEndPage(juz);
                final count =
                    MushafRepository.instance.downloadedCountInJuz(juz);
                final total = MushafRepository.instance.totalPagesInJuz(juz);
                final complete = count == total;
                final downloadingThis = _activeJuzDownload == juz;

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: complete
                          ? AppColors.accentSage.withValues(alpha: 0.45)
                          : border,
                    ),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: complete
                            ? AppColors.accentSage
                            : AppColors.accentSage.withValues(alpha: 0.14),
                        child: Text(
                          '$juz',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: complete ? Colors.white : AppColors.accentSage,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Juz $juz (Hal. $startPage - $endPage)',
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              downloadingThis
                                  ? 'Mengunduh $_progressDone/$_progressTotal halaman...'
                                  : complete
                                      ? 'Siap Offline ($count/$total hal.)'
                                      : count > 0
                                          ? 'Terunduh sebagian ($count/$total hal.)'
                                          : 'Belum diunduh ($total hal.)',
                              style: TextStyle(
                                fontSize: 12,
                                color: complete
                                    ? AppColors.accentSage
                                    : (isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (complete) ...[
                        if (widget.onOpenPage != null)
                          IconButton(
                            tooltip: 'Buka Juz $juz',
                            icon: const Icon(Icons.menu_book_rounded,
                                color: AppColors.accentSage, size: 20),
                            onPressed: () {
                              Navigator.of(context).pop();
                              widget.onOpenPage!(startPage);
                            },
                          ),
                        IconButton(
                          tooltip: 'Hapus Cache Juz $juz',
                          icon: const Icon(Icons.delete_outline_rounded,
                              size: 20),
                          onPressed: isBusy
                              ? null
                              : () async {
                                  HapticHelper.lightTap();
                                  await MushafRepository.instance
                                      .deleteJuzCache(juz);
                                },
                        ),
                      ] else if (downloadingThis)
                        const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: AppColors.accentSage,
                          ),
                        )
                      else
                        FilledButton.tonal(
                          onPressed: isBusy ? null : () => _startDownloadJuz(juz),
                          child: const Text('Unduh',
                              style: TextStyle(fontSize: 12)),
                        ),
                    ],
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
