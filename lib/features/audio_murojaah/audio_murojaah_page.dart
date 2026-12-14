import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../core/utils/quran_text_sanitizer.dart';
import '../../data/models/mushaf_page.dart';
import '../../data/repositories/mushaf_repository.dart';
import '../../data/repositories/settings_repository.dart';

class AudioMurojaahPage extends StatefulWidget {
  final int currentPage;
  final ValueChanged<int> onPageChanged;

  const AudioMurojaahPage({
    super.key,
    required this.currentPage,
    required this.onPageChanged,
  });

  @override
  State<AudioMurojaahPage> createState() => _AudioMurojaahPageState();
}

class _AudioMurojaahPageState extends State<AudioMurojaahPage> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  bool _loopWholePage = true;
  int _repeatTarget = 3;
  int _currentRepeatCount = 0;
  int _selectedVerseIndex = 0;
  String? _statusNote;
  MushafPage? _loadedPage;
  bool _downloadingPage = false;

  MushafPage get _page =>
      _loadedPage ?? MushafRepository.instance.getPageSync(widget.currentPage);

  @override
  void initState() {
    super.initState();
    _loadCurrentPageFromCache();
    _player.playerStateStream.listen((state) {
      if (!mounted) return;
      if (state.processingState == ProcessingState.completed) {
        _handleTrackCompleted();
      }
      setState(() {
        _isPlaying = state.playing;
      });
    });
  }

  Future<void> _loadCurrentPageFromCache() async {
    final cached =
        await MushafRepository.instance.loadCachedPage(widget.currentPage);
    if (!mounted) return;
    setState(() {
      _loadedPage = cached;
    });
  }

  Future<void> _downloadPageForAudio() async {
    if (_downloadingPage) return;
    HapticHelper.lightTap();
    setState(() {
      _downloadingPage = true;
      _statusNote = null;
    });
    try {
      final page =
          await MushafRepository.instance.downloadPage(widget.currentPage);
      if (!mounted) return;
      setState(() {
        _loadedPage = page;
        _downloadingPage = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloadingPage = false;
        _statusNote = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  void didUpdateWidget(covariant AudioMurojaahPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentPage != widget.currentPage) {
      _selectedVerseIndex = 0;
      _currentRepeatCount = 0;
      _loadedPage = null;
      _loadCurrentPageFromCache();
    }
  }

  Future<void> _handleTrackCompleted() async {
    _currentRepeatCount++;
    final shouldRepeat =
        _repeatTarget == -1 || _currentRepeatCount < _repeatTarget;

    if (shouldRepeat) {
      await _player.seek(Duration.zero);
      await _player.play();
    } else if (_loopWholePage &&
        _selectedVerseIndex + 1 < _page.verses.length) {
      setState(() {
        _selectedVerseIndex++;
        _currentRepeatCount = 0;
      });
      await _playCurrentVerse();
    } else {
      setState(() {
        _isPlaying = false;
        _currentRepeatCount = 0;
      });
    }
  }

  Future<void> _playCurrentVerse() async {
    if (_page.verses.isEmpty) {
      setState(() {
        _statusNote =
            'Unduh halaman ini terlebih dahulu agar daftar ayat & audio tersedia.';
      });
      return;
    }
    final verse = _page.verses[_selectedVerseIndex];
    try {
      setState(() => _statusNote = null);
      await _player.setUrl(verse.audioUrl);
      await _player.play();
    } catch (_) {
      setState(() {
        _isPlaying = false;
        _statusNote =
            'Audio membutuhkan koneksi internet untuk streaming ayat pertama kali.';
      });
    }
  }

  Future<void> _togglePlayPause() async {
    HapticHelper.lightTap();
    if (_isPlaying) {
      await _player.pause();
      setState(() => _isPlaying = false);
    } else {
      await _playCurrentVerse();
    }
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;

    return ValueListenableBuilder<Set<int>>(
      valueListenable: MushafRepository.instance.downloadedPagesNotifier,
      builder: (context, downloaded, _) {
        final isDownloaded = downloaded.contains(widget.currentPage);
        if (isDownloaded && _loadedPage?.pageNumber != widget.currentPage) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _loadCurrentPageFromCache();
          });
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 72, 16, 96),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: border),
                ),
                child: Column(
                  children: [
                    Text(
                      'MUROJAAH AUDIO • HALAMAN ${_page.pageNumber}',
                      style: const TextStyle(
                        fontSize: 11,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accentSage,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _page.surahName,
                      style: AppTypography.quranStyle(fontSize: 22),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Qari Mishary Rashid Alafasy • Juz ${_page.juzNumber}',
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('Per Halaman')),
                        ButtonSegment(value: false, label: Text('Per Ayat')),
                      ],
                      selected: {_loopWholePage},
                      onSelectionChanged: (val) {
                        HapticHelper.lightTap();
                        setState(() => _loopWholePage = val.first);
                      },
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [1, 3, 5, 10, -1].map((count) {
                        final selected = _repeatTarget == count;
                        return ChoiceChip(
                          label: Text(count == -1 ? '∞ Loop' : '${count}x'),
                          selected: selected,
                          selectedColor:
                              AppColors.accentSage.withValues(alpha: 0.2),
                          onSelected: (_) {
                            HapticHelper.lightTap();
                            setState(() {
                              _repeatTarget = count;
                              _currentRepeatCount = 0;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 18),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.filledTonal(
                            onPressed: widget.currentPage > 1
                                ? () {
                                    HapticHelper.lightTap();
                                    widget.onPageChanged(widget.currentPage - 1);
                                  }
                                : null,
                            icon: const Icon(Icons.skip_previous_rounded),
                            tooltip: 'Halaman Sebelumnya',
                          ),
                          const SizedBox(width: 20),
                          GestureDetector(
                            onTap: _togglePlayPause,
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: const BoxDecoration(
                                color: AppColors.accentSage,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _isPlaying
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                                color: Colors.white,
                                size: 34,
                              ),
                            ),
                          ),
                          const SizedBox(width: 20),
                          IconButton.filledTonal(
                            onPressed: widget.currentPage < 604
                                ? () {
                                    HapticHelper.lightTap();
                                    widget.onPageChanged(widget.currentPage + 1);
                                  }
                                : null,
                            icon: const Icon(Icons.skip_next_rounded),
                            tooltip: 'Halaman Berikutnya',
                          ),
                        ],
                      ),
                    ),
                    if (_statusNote != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _statusNote!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.statusReview,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Expanded(
                child: !isDownloaded
                    ? Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.cloud_download_rounded,
                              size: 36,
                              color: AppColors.accentSage,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'Halaman ${widget.currentPage} belum diunduh ke cache lokal.',
                              textAlign: TextAlign.center,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            const SizedBox(height: 12),
                            if (_downloadingPage)
                              const CircularProgressIndicator(
                                color: AppColors.accentSage,
                              )
                            else
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.accentSage,
                                ),
                                onPressed: _downloadPageForAudio,
                                icon:
                                    const Icon(Icons.download_rounded, size: 18),
                                label: Text(
                                    'Unduh Halaman ${widget.currentPage}'),
                              ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: _page.verses.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, idx) {
                          final verse = _page.verses[idx];
                          final active = idx == _selectedVerseIndex;
                          return InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () {
                              HapticHelper.lightTap();
                              setState(() {
                                _selectedVerseIndex = idx;
                                _currentRepeatCount = 0;
                              });
                              _playCurrentVerse();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: active
                                    ? AppColors.accentSage
                                        .withValues(alpha: 0.12)
                                    : surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: active ? AppColors.accentSage : border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 14,
                                    backgroundColor: active
                                        ? AppColors.accentSage
                                        : AppColors.accentSage
                                            .withValues(alpha: 0.15),
                                    child: Text(
                                      '${verse.ayah}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: active
                                            ? Colors.white
                                            : AppColors.accentSage,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      QuranTextSanitizer.format(
                                        verse.arabic,
                                        showSifrMarks: SettingsRepository
                                            .instance.current.showSifrMarks,
                                      ),
                                      textDirection: TextDirection.rtl,
                                      style: AppTypography.quranStyle(
                                          fontSize: 19),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
