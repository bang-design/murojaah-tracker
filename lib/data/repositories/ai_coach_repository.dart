import 'dart:convert';
import 'package:http/http.dart' as http;
import '../datasources/local_database.dart';
import '../models/activity_log.dart';
import '../models/chat_message.dart';
import '../models/page_memory_stat.dart';
import 'mushaf_repository.dart';
import 'settings_repository.dart';

class AiCoachRepository {
  AiCoachRepository._();
  static final AiCoachRepository instance = AiCoachRepository._();

  Future<ChatMessage> askCoach(String prompt) async {
    final stats = await LocalDatabase.instance.getAllStats();
    final logs = await LocalDatabase.instance.getAllActivityLogs();
    final settings = SettingsRepository.instance.current;

    final criticalPages =
        stats.where((s) => s.strength == MemoryStrength.critical).toList();
    final guardPages =
        stats.where((s) => s.strength == MemoryStrength.needsGuard).toList();
    final mutqinPages =
        stats.where((s) => s.strength == MemoryStrength.mutqin).toList();
    final memorizedCount = stats.where((s) => s.isMemorized).length;

    if (settings.aiApiKey.trim().isNotEmpty) {
      try {
        final contextSummary =
            'Data hafalan lokal user: total hafal=$memorizedCount/${settings.totalTargetPages} halaman, '
            'Mutqin=${mutqinPages.length}, Perlu Ulang=${guardPages.length}, '
            'Lemah/Kritis=${criticalPages.map((e) => "Hal.${e.pageNumber}(${e.peekCount}x peek)").join(", ")}. '
            'Target harian: ${settings.dailyNewPagesTarget} hal baru & ${settings.dailyMurojaahPagesTarget} hal murojaah.';

        final res = await http
            .post(
              Uri.parse('https://api.openai.com/v1/chat/completions'),
              headers: {
                'Content-Type': 'application/json',
                'Authorization': 'Bearer ${settings.aiApiKey.trim()}',
              },
              body: jsonEncode({
                'model': 'gpt-4o-mini',
                'messages': [
                  {
                    'role': 'system',
                    'content':
                        'Kamu adalah AI Coach Tahfidz Al-Qur\'an berbahasa Indonesia yang ramah, ringkas, dan praktis. '
                        'Gunakan data lokal user berikut untuk memberi saran spesifik: $contextSummary',
                  },
                  {'role': 'user', 'content': prompt},
                ],
                'max_tokens': 400,
              }),
            )
            .timeout(const Duration(seconds: 12));

        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body) as Map<String, dynamic>;
          final choices = decoded['choices'] as List<dynamic>;
          if (choices.isNotEmpty) {
            final replyText =
                choices.first['message']['content'] as String? ?? '';
            if (replyText.trim().isNotEmpty) {
              return ChatMessage(
                text: replyText.trim(),
                isUser: false,
                timestamp: DateTime.now(),
                recommendedPage: criticalPages.isNotEmpty
                    ? criticalPages.first.pageNumber
                    : null,
              );
            }
          }
        }
      } catch (_) {
        // Fallback otomatis ke analisis offline lokal
      }
    }

    final normalized = prompt.toLowerCase();

    if (normalized.contains('hari ini') ||
        normalized.contains('jadwal') ||
        normalized.contains('lakukan')) {
      final todayKey = ActivityLog.formatDateKey(DateTime.now());
      final todayLogs = logs.where((l) => l.dateKey == todayKey).toList();
      final todayMurojaah = todayLogs
          .where((l) => !l.isMemorize)
          .map((e) => e.pageNumber)
          .toSet()
          .length;

      if (criticalPages.isNotEmpty) {
        final target = criticalPages.first;
        final pageInfo = MushafRepository.instance.getPageSync(target.pageNumber);
        return ChatMessage(
          text:
              'Jadwal Murojaah Hari Ini (Progres: $todayMurojaah/${settings.dailyMurojaahPagesTarget} hal):\n\n'
              '1. Prioritas Utama: Halaman ${target.pageNumber} (${pageInfo.surahNameLatin}) — '
              'tercatat ${target.peekCount}x peek. Uji ulang di tab Murojaah Blur 50% sambil melihat Ra\'sul Ayat di margin luar.\n'
              '2. Penguatan Audio: Putar pengulangan 3x per ayat di tab Audio untuk mengunci sambungan akhir ayat.\n'
              '3. Setoran Baru: Lanjutkan target ${settings.dailyNewPagesTarget} halaman baru setelah murojaah tuntas.',
          isUser: false,
          timestamp: DateTime.now(),
          recommendedPage: target.pageNumber,
        );
      }

      final nextTarget = guardPages.isNotEmpty
          ? guardPages.first.pageNumber
          : settings.lastOpenedPage;
      return ChatMessage(
        text:
            'Kondisi hafalanmu sangat stabil! Hari ini tuntaskan target '
            '${settings.dailyMurojaahPagesTarget} halaman murojaah dimulai dari Halaman $nextTarget '
            'dengan Blur 50% tanpa mengintip agar statusnya naik menjadi Mutqin.',
        isUser: false,
        timestamp: DateTime.now(),
        recommendedPage: nextTarget,
      );
    }

    if (normalized.contains('mutasyabihat') || normalized.contains('mirip')) {
      return ChatMessage(
        text:
            'Tips Mengatasi Ayat Mutasyabihat (Serupa):\n\n'
            '1. Ikat dengan Posisi Visual Baris: Hafalkan letak awal ayat pada baris ke-1 sampai ke-15 di Mushaf Madinah (kanan = ganjil, kiri = genap).\n'
            '2. Gunakan Ra\'sul Ayat: Saat mode Blur aktif, latih otak menyambung hanya dari 2 kata pembuka di margin luar.\n'
            '3. Tandai Perbedaan Lafaz: Fokuskan pada perbedaan huruf wawu/fa, akhir ayat (Al-\'Alim Al-Hakim vs Al-Aziz Al-Hakim), dan konteks kisah surat.',
        isUser: false,
        timestamp: DateTime.now(),
        recommendedPage:
            criticalPages.isNotEmpty ? criticalPages.first.pageNumber : 2,
      );
    }

    final totalPeeks = stats.fold<int>(0, (sum, item) => sum + item.peekCount);
    final criticalList = criticalPages.isEmpty
        ? 'Tidak ada (Alhamdulillah)'
        : criticalPages
            .map((e) => 'Hal. ${e.pageNumber} (${e.peekCount}x intip)')
            .join(', ');

    return ChatMessage(
      text:
          'Analisis Hafalan Lokal (${settings.userName}):\n'
          '• Total Halaman Hafal: $memorizedCount / ${settings.totalTargetPages} halaman\n'
          '• Mutqin (Kuat): ${mutqinPages.length} halaman\n'
          '• Perlu Ulang: ${guardPages.length} halaman\n'
          '• Titik Rawan (Prioritas): $criticalList\n'
          '• Total Hold-to-Peek: $totalPeeks kali\n\n'
          'Rekomendasi: Kurangi ketergantungan mengintip dengan mengulang audio per ayat 3x sebelum sesi Murojaah Blur.',
      isUser: false,
      timestamp: DateTime.now(),
      recommendedPage:
          criticalPages.isNotEmpty ? criticalPages.first.pageNumber : null,
    );
  }
}
