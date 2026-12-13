import '../datasources/local_database.dart';
import '../models/chat_message.dart';
import '../models/page_memory_stat.dart';

class AiCoachRepository {
  AiCoachRepository._();
  static final AiCoachRepository instance = AiCoachRepository._();

  /// Bekerja 100% offline dengan membaca data SQLite nyata milik user,
  /// dan siap disambungkan ke endpoint LLM online kapan saja.
  Future<ChatMessage> askCoach(String prompt) async {
    final stats = await LocalDatabase.instance.getAllStats();
    final criticalPages =
        stats.where((s) => s.strength == MemoryStrength.critical).toList();
    final guardPages =
        stats.where((s) => s.strength == MemoryStrength.needsGuard).toList();
    final mutqinPages =
        stats.where((s) => s.strength == MemoryStrength.mutqin).toList();

    final normalized = prompt.toLowerCase();

    if (normalized.contains('hari ini') || normalized.contains('lakukan')) {
      if (criticalPages.isNotEmpty) {
        final target = criticalPages.first;
        return ChatMessage(
          text:
              'Rencana Mutqin Hari Ini:\n\n'
              '1. Prioritas Utama (10 menit): Murojaah Halaman ${target.pageNumber} '
              '(tercatat ${target.peekCount}x peek pada sesi sebelumnya). Gunakan mode Blur 50% '
              'dan perhatikan Ra\'sul Ayat di samping baris.\n'
              '2. Penguatan Audio (5 menit): Putar pengulangan 3x per ayat pada halaman tersebut.\n'
              '3. Tambahan Baru: Lanjutkan 5 baris baru setelah murojaah tuntas.',
          isUser: false,
          timestamp: DateTime.now(),
          recommendedPage: target.pageNumber,
        );
      }

      final nextTarget = guardPages.isNotEmpty ? guardPages.first.pageNumber : 1;
      return ChatMessage(
        text:
            'Hafalanmu dalam kondisi sangat terjaga! Hari ini fokuskan 15 menit pada '
            'Halaman $nextTarget dengan mode Blur 50% tanpa mengintip agar statusnya naik menjadi Mutqin.',
        isUser: false,
        timestamp: DateTime.now(),
        recommendedPage: nextTarget,
      );
    }

    // Ringkasan perkembangan otomatis
    final totalPeeks = stats.fold<int>(0, (sum, item) => sum + item.peekCount);
    final criticalList = criticalPages.isEmpty
        ? 'Tidak ada'
        : criticalPages.map((e) => 'Hal. ${e.pageNumber}').join(', ');

    return ChatMessage(
      text:
          'Ringkasan Perkembangan Hafalanmu:\n'
          '• Mutqin (Kuat): ${mutqinPages.length} halaman\n'
          '• Perlu Dijaga: ${guardPages.length} halaman\n'
          '• Titik Rawan (Kritis): $criticalList\n'
          '• Total Peek Terdeteksi: $totalPeeks kali\n\n'
          'Saran: Kurangi ketergantungan mengintip dengan mendengarkan audio per ayat 3x '
          'sebelum menguji ulang di tab Murojaah.',
      isUser: false,
      timestamp: DateTime.now(),
      recommendedPage:
          criticalPages.isNotEmpty ? criticalPages.first.pageNumber : null,
    );
  }
}
