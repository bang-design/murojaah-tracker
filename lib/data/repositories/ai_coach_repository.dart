import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/utils/prayer_time_calculator.dart';
import '../datasources/local_database.dart';
import '../models/activity_log.dart';
import '../models/chat_message.dart';
import '../models/page_memory_stat.dart';
import 'mushaf_repository.dart';
import 'settings_repository.dart';

class AiCoachRepository {
  AiCoachRepository._();
  static final AiCoachRepository instance = AiCoachRepository._();

  Future<ChatMessage> askCoach(
    String prompt, {
    List<ChatMessage> history = const [],
  }) async {
    final stats = await LocalDatabase.instance.getAllStats();
    final logs = await LocalDatabase.instance.getAllActivityLogs();
    final streak = await LocalDatabase.instance.computeCurrentStreak();
    final settings = SettingsRepository.instance.current;

    final criticalPages =
        stats.where((s) => s.strength == MemoryStrength.critical).toList();
    final guardPages =
        stats.where((s) => s.strength == MemoryStrength.needsGuard).toList();
    final mutqinPages =
        stats.where((s) => s.strength == MemoryStrength.mutqin).toList();
    final memorizedCount = stats.where((s) => s.isMemorized).length;

    final now = DateTime.now();
    final schedule = PrayerTimeCalculator.calculateFromCoordinates(
      latitude: settings.latitude,
      longitude: settings.longitude,
      addressLabel: settings.currentAddress,
      date: now,
    );
    final nextPrayer = schedule.nextPrayer(now);
    final nextPrayerHm =
        '${nextPrayer.value.hour.toString().padLeft(2, '0')}:${nextPrayer.value.minute.toString().padLeft(2, '0')}';

    final apiKey = settings.aiApiKey.trim();

    if (apiKey.isNotEmpty) {
      final pageDetails = stats.take(25).map((s) {
        final info = MushafRepository.instance.getPageSync(s.pageNumber);
        return 'Hal.${s.pageNumber} (${info.surahNameLatin}, Juz ${info.juzNumber}): '
            'skor=${s.memoryScore}%, ulang=${s.reviewCount}x, intip=${s.peekCount}x';
      }).join('; ');

      final systemPrompt =
          'Kamu adalah Ustaz & AI Coach Tahfidz Al-Qur\'an pribadi berbahasa Indonesia yang hangat, '
          'cerdas, memotivasi, dan sangat praktis (standar Mushaf Madinah 15 baris).\n'
          'Gunakan data nyata hafalan pengguna berikut untuk memberikan analisis mendalam & rencana aksi:\n'
          '- Nama Penghafal: ${settings.userName}\n'
          '- Lokasi Saat Ini: ${settings.currentAddress} (Sholat berikutnya: ${nextPrayer.key} pukul $nextPrayerHm)\n'
          '- Total Hafal: $memorizedCount / ${settings.totalTargetPages} halaman | Streak Aktif: $streak hari\n'
          '- Status Kekuatan: Mutqin=${mutqinPages.length} hal, Perlu Ulang=${guardPages.length} hal, Lemah/Prioritas=${criticalPages.length} hal\n'
          '- Detail Halaman Tersimpan: ${pageDetails.isEmpty ? "Belum ada halaman tercatat" : pageDetails}\n'
          '- Target Harian: ${settings.dailyNewPagesTarget} hal hafalan baru & ${settings.dailyMurojaahPagesTarget} hal murojaah.\n\n'
          'Aturan format jawaban:\n'
          '1. Gunakan **teks tebal** untuk poin kunci dan angka penting agar enak dibaca.\n'
          '2. Kaitkan jadwal murojaah dengan waktu sholat terdekat (${nextPrayer.key} $nextPrayerHm) atau metode Mushaf Madinah 15 baris (Ra\'sul Ayat & posisi baris).\n'
          '3. Jika menyarankan 1 halaman spesifik untuk segera diuji di mode Blur, akhiri jawaban dengan tag persis: [HALAMAN:nomor_halaman] (contoh: [HALAMAN:2]).';

      // Jalur 1: Google Gemini API (untuk key AQ.Ab8... atau AIza...)
      if (!apiKey.startsWith('sk-')) {
        final geminiReply = await _tryGeminiOnline(
          apiKey: apiKey,
          systemPrompt: systemPrompt,
          prompt: prompt,
          history: history,
          fallbackRecommendedPage: criticalPages.isNotEmpty
              ? criticalPages.first.pageNumber
              : (guardPages.isNotEmpty ? guardPages.first.pageNumber : null),
        );
        if (geminiReply != null) {
          return geminiReply;
        }
      } else {
        // Jalur 2: OpenAI-compatible jika user memasukkan key sk-...
        final openAiReply = await _tryOpenAiOnline(
          apiKey: apiKey,
          systemPrompt: systemPrompt,
          prompt: prompt,
          fallbackRecommendedPage:
              criticalPages.isNotEmpty ? criticalPages.first.pageNumber : null,
        );
        if (openAiReply != null) {
          return openAiReply;
        }
      }
    }

    // Fallback Offline Cerdas berbasis SQLite lokal
    final normalized = prompt.toLowerCase();

    if (normalized.contains('hari ini') ||
        normalized.contains('jadwal') ||
        normalized.contains('lakukan') ||
        normalized.contains('sholat')) {
      final todayKey = ActivityLog.formatDateKey(now);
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
              '**Jadwal Murojaah Cerdas Hari Ini** (Progres: $todayMurojaah/${settings.dailyMurojaahPagesTarget} hal)\n\n'
              '1. **Prioritas Utama (Menjelang ${nextPrayer.key} $nextPrayerHm):** Uji **Halaman ${target.pageNumber} (${pageInfo.surahNameLatin})** — tercatat **${target.peekCount}x peek**. Gunakan Blur 50% sambil melirik *Ra\'sul Ayat* di margin luar.\n'
              '2. **Kunci Sambungan Ayat:** Putar pengulangan **3x per ayat** di tab Audio sebelum menyetor ulang.\n'
              '3. **Hafalan Baru:** Lanjutkan target **${settings.dailyNewPagesTarget} halaman baru** setelah sesi murojaah tuntas.',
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
            'MasyaAllah, hafalanmu stabil dengan **streak $streak hari**!\n\n'
            'Menjelang waktu **${nextPrayer.key} ($nextPrayerHm)** di ${settings.currentAddress}, '
            'tuntaskan target **${settings.dailyMurojaahPagesTarget} halaman murojaah** dimulai dari **Halaman $nextTarget** dengan Blur 50% tanpa mengintip.',
        isUser: false,
        timestamp: DateTime.now(),
        recommendedPage: nextTarget,
      );
    }

    if (normalized.contains('mutasyabihat') || normalized.contains('mirip')) {
      return ChatMessage(
        text:
            '**Strategi Menaklukkan Ayat Mutasyabihat (Mushaf Madinah 15 Baris):**\n\n'
            '1. **Ikat Posisi Baris & Sisi Halaman:** Ingat apakah ayat berada di **halaman ganjil (kanan)** atau **genap (kiri)** serta urutan baris ke-1 s/d ke-15.\n'
            '2. **Latihan Ra\'sul Ayat:** Aktifkan tab **Blur**, tutup teks utama, dan latih otak menyambung hanya dari 2 kata pembuka di margin luar.\n'
            '3. **Bandingkan Akhiran Ayat:** Tandai perbedaan *wawu/fa* dan *Asmaul Husna* penutup ayat dengan mengetuk baris fokus di tab Hafalan.',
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
          '**Evaluasi Hafalan ${settings.userName}** (Mode Offline Lokal):\n\n'
          '• **Total Hafal:** $memorizedCount / ${settings.totalTargetPages} halaman (Streak: $streak hari)\n'
          '• **Mutqin (Kuat):** ${mutqinPages.length} halaman\n'
          '• **Perlu Ulang:** ${guardPages.length} halaman\n'
          '• **Titik Rawan Prioritas:** $criticalList\n'
          '• **Total Hold-to-Peek:** $totalPeeks kali\n\n'
          'Rekomendasi: Gunakan pengulangan audio **3x per ayat** pada halaman prioritas sebelum mengujinya kembali di tab Blur.',
      isUser: false,
      timestamp: DateTime.now(),
      recommendedPage:
          criticalPages.isNotEmpty ? criticalPages.first.pageNumber : null,
    );
  }

  Future<ChatMessage?> _tryGeminiOnline({
    required String apiKey,
    required String systemPrompt,
    required String prompt,
    required List<ChatMessage> history,
    int? fallbackRecommendedPage,
  }) async {
    const models = ['gemini-2.5-flash', 'gemini-2.0-flash'];
    final recentHistory = history.length > 6
        ? history.sublist(history.length - 6)
        : history;

    final contents = <Map<String, dynamic>>[];
    for (final msg in recentHistory) {
      contents.add({
        'role': msg.isUser ? 'user' : 'model',
        'parts': [
          {'text': msg.text}
        ],
      });
    }
    contents.add({
      'role': 'user',
      'parts': [
        {'text': prompt}
      ],
    });

    for (final model in models) {
      try {
        final uri = Uri.parse(
          'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
        );
        final res = await http
            .post(
              uri,
              headers: {'Content-Type': 'application/json'},
              body: jsonEncode({
                'systemInstruction': {
                  'parts': [
                    {'text': systemPrompt}
                  ]
                },
                'contents': contents,
                'generationConfig': {
                  'temperature': 0.7,
                  'maxOutputTokens': 700,
                },
              }),
            )
            .timeout(const Duration(seconds: 15));

        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body) as Map<String, dynamic>;
          final candidates = decoded['candidates'] as List<dynamic>?;
          if (candidates != null && candidates.isNotEmpty) {
            final content =
                candidates.first['content'] as Map<String, dynamic>?;
            final parts = content?['parts'] as List<dynamic>?;
            if (parts != null && parts.isNotEmpty) {
              var rawText = (parts.first['text'] as String? ?? '').trim();
              if (rawText.isNotEmpty) {
                int? recPage = fallbackRecommendedPage;
                final tagMatch =
                    RegExp(r'\[HALAMAN\s*:\s*(\d+)\]', caseSensitive: false)
                        .firstMatch(rawText);
                if (tagMatch != null) {
                  recPage = int.tryParse(tagMatch.group(1) ?? '') ?? recPage;
                  rawText = rawText.replaceAll(tagMatch.group(0)!, '').trim();
                }
                return ChatMessage(
                  text: rawText,
                  isUser: false,
                  timestamp: DateTime.now(),
                  recommendedPage: recPage,
                );
              }
            }
          }
        }
      } catch (_) {
        // Coba model berikutnya atau fallback offline
      }
    }
    return null;
  }

  Future<ChatMessage?> _tryOpenAiOnline({
    required String apiKey,
    required String systemPrompt,
    required String prompt,
    int? fallbackRecommendedPage,
  }) async {
    try {
      final res = await http
          .post(
            Uri.parse('https://api.openai.com/v1/chat/completions'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode({
              'model': 'gpt-4o-mini',
              'messages': [
                {'role': 'system', 'content': systemPrompt},
                {'role': 'user', 'content': prompt},
              ],
              'max_tokens': 600,
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final choices = decoded['choices'] as List<dynamic>;
        if (choices.isNotEmpty) {
          var replyText =
              (choices.first['message']['content'] as String? ?? '').trim();
          int? recPage = fallbackRecommendedPage;
          final tagMatch =
              RegExp(r'\[HALAMAN\s*:\s*(\d+)\]', caseSensitive: false)
                  .firstMatch(replyText);
          if (tagMatch != null) {
            recPage = int.tryParse(tagMatch.group(1) ?? '') ?? recPage;
            replyText = replyText.replaceAll(tagMatch.group(0)!, '').trim();
          }
          if (replyText.isNotEmpty) {
            return ChatMessage(
              text: replyText,
              isUser: false,
              timestamp: DateTime.now(),
              recommendedPage: recPage,
            );
          }
        }
      }
    } catch (_) {}
    return null;
  }
}
