import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/chat_message.dart';
import '../../data/repositories/ai_coach_repository.dart';

class AiCoachBottomSheet extends StatefulWidget {
  final ValueChanged<int> onOpenMurojaahPage;

  const AiCoachBottomSheet({super.key, required this.onOpenMurojaahPage});

  @override
  State<AiCoachBottomSheet> createState() => _AiCoachBottomSheetState();
}

class _AiCoachBottomSheetState extends State<AiCoachBottomSheet> {
  final TextEditingController _controller = TextEditingController();
  final List<ChatMessage> _messages = [
    ChatMessage(
      text:
          'Assalamu\'alaikum! Saya AI Murojaah Coach. Saya menganalisis catatan peek '
          'dan jadwal murojaahmu secara lokal. Tanyakan rencana hari ini atau minta ringkasan progres.',
      isUser: false,
      timestamp: DateTime.now(),
    ),
  ];

  Future<void> _send(String text) async {
    if (text.trim().isEmpty) return;
    setState(() {
      _messages.add(ChatMessage(
        text: text.trim(),
        isUser: true,
        timestamp: DateTime.now(),
      ));
      _controller.clear();
    });

    final reply = await AiCoachRepository.instance.askCoach(text);
    if (!mounted) return;
    setState(() => _messages.add(reply));
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.72,
        child: Column(
          children: [
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 12),
            const Row(
              children: [
                Icon(Icons.auto_awesome_rounded,
                    color: AppColors.accentSage, size: 20),
                SizedBox(width: 8),
                Text(
                  'AI Murojaah Coach',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Quick Prompt Chips
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ActionChip(
                    label: const Text('Apa yang harus saya lakukan hari ini?'),
                    onPressed: () =>
                        _send('Apa yang harus saya lakukan hari ini?'),
                  ),
                  const SizedBox(width: 8),
                  ActionChip(
                    label: const Text('Ringkas perkembangan hafalan saya'),
                    onPressed: () =>
                        _send('Ringkas perkembangan hafalan saya'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            Expanded(
              child: ListView.builder(
                itemCount: _messages.length,
                itemBuilder: (context, idx) {
                  final msg = _messages[idx];
                  return Align(
                    alignment: msg.isUser
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 5),
                      padding: const EdgeInsets.all(13),
                      constraints: const BoxConstraints(maxWidth: 310),
                      decoration: BoxDecoration(
                        color: msg.isUser
                            ? AppColors.accentSage
                            : AppColors.accentSage.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            msg.text,
                            style: TextStyle(
                              fontSize: 13.5,
                              height: 1.4,
                              color: msg.isUser ? Colors.white : null,
                            ),
                          ),
                          if (msg.recommendedPage != null) ...[
                            const SizedBox(height: 8),
                            FilledButton.tonal(
                              onPressed: () {
                                Navigator.pop(context);
                                widget.onOpenMurojaahPage(msg.recommendedPage!);
                              },
                              child: Text(
                                'Buka Murojaah Hal. ${msg.recommendedPage}',
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: 'Tanya saran murojaah...',
                      isDense: true,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                    onSubmitted: _send,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.accentSage,
                  ),
                  onPressed: () => _send(_controller.text),
                  icon: const Icon(Icons.arrow_upward_rounded),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
