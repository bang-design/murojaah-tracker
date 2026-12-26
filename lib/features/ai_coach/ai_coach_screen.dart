import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/models/chat_message.dart';
import '../../data/repositories/ai_coach_repository.dart';
import '../../data/repositories/settings_repository.dart';

class AiCoachScreen extends StatefulWidget {
  final ValueChanged<int> onSelectPageForReview;

  const AiCoachScreen({super.key, required this.onSelectPageForReview});

  @override
  State<AiCoachScreen> createState() => _AiCoachScreenState();
}

class _AiCoachScreenState extends State<AiCoachScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  bool _sending = false;
  String _activeBadge = 'Offline Lokal';

  @override
  void initState() {
    super.initState();
    _initGreeting();
  }

  void _initGreeting() {
    final settings = SettingsRepository.instance.current;
    final key = settings.aiApiKey.trim();
    _activeBadge = key.isEmpty
        ? 'Offline Lokal'
        : 'Belum diuji';

    _messages
      ..clear()
      ..add(
        ChatMessage(
          text:
              'Assalamu\'alaikum **${settings.userName}**! Saya **Asisten Murojaah**.\n\n'
              'Saya bisa membantu meninjau progres, memilih halaman untuk diulang, dan menyusun jadwal latihan. '
              '${key.isEmpty ? "Untuk pertanyaan umum dengan Gemini, tambahkan API key aktif di Pengaturan." : "Koneksi Gemini baru dipastikan setelah key berhasil diuji."}',
          isUser: false,
          timestamp: DateTime.now(),
          sourceLabel: _activeBadge,
          isOnline: false,
        ),
      );
  }

  Future<void> _sendPrompt(String text) async {
    if (text.trim().isEmpty || _sending) return;
    HapticHelper.lightTap();

    final historySnapshot = List<ChatMessage>.from(_messages);
    setState(() {
      _messages.add(ChatMessage(
        text: text.trim(),
        isUser: true,
        timestamp: DateTime.now(),
      ));
      _sending = true;
    });
    _controller.clear();
    _scrollToBottom();

    final reply = await AiCoachRepository.instance.askCoach(
      text,
      history: historySnapshot,
    );
    if (!mounted) return;
    setState(() {
      _messages.add(reply);
      if (reply.sourceLabel != null && reply.sourceLabel!.isNotEmpty) {
        _activeBadge = reply.isOnline ? 'Gemini Online' : 'Offline';
      }
      _sending = false;
    });
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  TextSpan _buildRichFormattedText(String raw, Color baseColor) {
    final spans = <TextSpan>[];
    final parts = raw.split('**');
    for (int i = 0; i < parts.length; i++) {
      final isBold = i.isOdd;
      final subParts = parts[i].split('_');
      for (int j = 0; j < subParts.length; j++) {
        final isItalic = j.isOdd && subParts.length > 2;
        spans.add(
          TextSpan(
            text: subParts[j],
            style: TextStyle(
              color: isItalic ? baseColor.withValues(alpha: 0.72) : baseColor,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w400,
              fontStyle: isItalic ? FontStyle.italic : FontStyle.normal,
              height: 1.48,
              fontSize: isItalic ? 12 : 13.5,
            ),
          ),
        );
      }
    }
    return TextSpan(children: spans);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;
    final secondaryText =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Coach'),
        actions: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.accentSage.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.auto_awesome_rounded,
                    size: 14, color: AppColors.accentSage),
                const SizedBox(width: 4),
                Text(
                  _activeBadge,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.accentSage,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Mulai obrolan baru',
            onPressed: () {
              HapticHelper.lightTap();
              setState(_initGreeting);
            },
            icon: const Icon(Icons.refresh_rounded, size: 20),
          ),
        ],
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                ActionChip(
                  avatar: const Icon(Icons.schedule_rounded, size: 16),
                  label: const Text('Jadwal murojaah hari ini'),
                  onPressed: () => _sendPrompt(
                      'Susun jadwal murojaah hari ini berdasarkan waktu sholat terdekat dan halaman prioritas saya'),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.menu_book_rounded, size: 16),
                  label: const Text('Tafsir & tajwid'),
                  onPressed: () => _sendPrompt(
                      'Jelaskan secara ringkas hukum bacaan mad thabi\'i dan contohnya di Al-Fatihah'),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  avatar: const Icon(Icons.lightbulb_outline_rounded, size: 16),
                  label: const Text('Tanya bebas'),
                  onPressed: () => _sendPrompt(
                      'Berikan 3 kebiasaan kecil yang membuat fokus belajar dan daya ingat meningkat drastis'),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, idx) {
                final msg = _messages[idx];
                final textColor = msg.isUser
                    ? Colors.white
                    : (isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary);

                return Align(
                  alignment:
                      msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.86,
                    ),
                    decoration: BoxDecoration(
                      color: msg.isUser ? AppColors.accentSage : surface,
                      borderRadius: BorderRadius.circular(18),
                      border: msg.isUser ? null : Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        RichText(
                          text: _buildRichFormattedText(msg.text, textColor),
                        ),
                        if (msg.recommendedPage != null) ...[
                          const SizedBox(height: 10),
                          FilledButton.tonalIcon(
                            onPressed: () => widget
                                .onSelectPageForReview(msg.recommendedPage!),
                            icon: const Icon(Icons.blur_on_rounded, size: 16),
                            label: Text(
                                'Uji Halaman ${msg.recommendedPage} Sekarang'),
                          ),
                        ],
                        if (!msg.isUser && msg.sourceLabel != null) ...[
                          const SizedBox(height: 6),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                msg.isOnline
                                    ? Icons.cloud_done_rounded
                                    : Icons.cloud_off_rounded,
                                size: 11,
                                color: msg.isOnline
                                    ? AppColors.accentSage
                                    : secondaryText,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                msg.sourceLabel!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: msg.isOnline
                                      ? AppColors.accentSage
                                      : secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          if (_sending)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Menyusun jawaban...',
                    style: TextStyle(
                      fontSize: 12,
                      color: secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      textInputAction: TextInputAction.send,
                      decoration: InputDecoration(
                        hintText: 'Tulis pertanyaan atau minta jadwal...',
                        filled: true,
                        fillColor: surface,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 12),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide(color: border),
                        ),
                      ),
                      onSubmitted: _sendPrompt,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                        backgroundColor: AppColors.accentSage),
                    onPressed: () => _sendPrompt(_controller.text),
                    icon: const Icon(Icons.send_rounded, color: Colors.white),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
