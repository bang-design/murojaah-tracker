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
  final List<ChatMessage> _messages = [];
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final hasOnlineKey =
        SettingsRepository.instance.current.aiApiKey.trim().isNotEmpty;
    _messages.add(
      ChatMessage(
        text:
            'Assalamu\'alaikum! Saya AI Coach Tahfidz (${hasOnlineKey ? "Mode Online + Data Lokal" : "Mode Offline Lokal"}).\n'
            'Saya membaca data halaman yang sering di-peek dan jadwal murojaahmu di perangkat ini. Apa yang ingin kita evaluasi hari ini?',
        isUser: false,
        timestamp: DateTime.now(),
      ),
    );
  }

  Future<void> _sendPrompt(String text) async {
    if (text.trim().isEmpty || _sending) return;
    HapticHelper.lightTap();

    setState(() {
      _messages.add(ChatMessage(
        text: text.trim(),
        isUser: true,
        timestamp: DateTime.now(),
      ));
      _sending = true;
    });
    _controller.clear();

    final reply = await AiCoachRepository.instance.askCoach(text);
    if (!mounted) return;
    setState(() {
      _messages.add(reply);
      _sending = false;
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;

    return Scaffold(
      appBar: AppBar(
        title: const Text('AI Coach Tahfidz'),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Row(
              children: [
                ActionChip(
                  label: const Text('Jadwal murojaah hari ini?'),
                  onPressed: () =>
                      _sendPrompt('Apa jadwal murojaah saya hari ini?'),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: const Text('Analisis titik rawan hafalan'),
                  onPressed: () =>
                      _sendPrompt('Analisis titik rawan hafalan saya'),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: const Text('Tips ayat mutasyabihat'),
                  onPressed: () =>
                      _sendPrompt('Berikan tips ayat mutasyabihat'),
                ),
              ],
            ),
          ),

          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, idx) {
                final msg = _messages[idx];
                return Align(
                  alignment:
                      msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.82,
                    ),
                    decoration: BoxDecoration(
                      color: msg.isUser ? AppColors.accentSage : surface,
                      borderRadius: BorderRadius.circular(18),
                      border: msg.isUser ? null : Border.all(color: border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          msg.text,
                          style: TextStyle(
                            color: msg.isUser ? Colors.white : null,
                            height: 1.45,
                          ),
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
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          if (_sending)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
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
                      decoration: InputDecoration(
                        hintText: 'Tanya jadwal atau target hafalan...',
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
