class ChatMessage {
  final String text;
  final bool isUser;
  final DateTime timestamp;
  final int? recommendedPage;
  final String? sourceLabel;
  final bool isOnline;

  const ChatMessage({
    required this.text,
    required this.isUser,
    required this.timestamp,
    this.recommendedPage,
    this.sourceLabel,
    this.isOnline = false,
  });
}
