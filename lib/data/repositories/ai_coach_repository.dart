import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../core/utils/prayer_time_calculator.dart';
import '../datasources/local_database.dart';
import '../models/activity_log.dart';
import '../models/chat_message.dart';
import '../models/page_memory_stat.dart';
import 'mushaf_repository.dart';
import 'settings_repository.dart';

class AiConnectionTestResult {
  final bool success;
  final String providerLabel;
  final String message;

  const AiConnectionTestResult({
    required this.success,
    required this.providerLabel,
    required this.message,
  });
}

class AiCoachRepository {
  AiCoachRepository._();
  static final AiCoachRepository instance = AiCoachRepository._();

  Future<AiConnectionTestResult> testConnection(String rawApiKey) async {
    final apiKey = rawApiKey.trim();
    if (apiKey.isEmpty) {
      return const AiConnectionTestResult(
        success: false,
        providerLabel: 'Offline Lokal',
        message: 'API key kosong. AI Coach akan berjalan dalam mode offline lokal.',
      );
    }

    if (apiKey.startsWith('sk-')) {
      final res = await _tryOpenAiOnline(
        apiKey: apiKey,
        systemPrompt: 'Balas sangat singkat dalam bahasa Indonesia.',
        prompt: 'Halo, konfirmasi koneksi aktif dalam 1 kalimat singkat.',
        history: const [],
      );
      if (res.message != null) {
        return AiConnectionTestResult(
          success: true,
          providerLabel: res.message!.sourceLabel ?? 'OpenAI Online',
          message: 'Terhubung! Balasan: ${res.message!.text}',
        );
      }
      return AiConnectionTestResult(
        success: false,
        providerLabel: 'OpenAI',
        message: res.lastError ?? 'Gagal terhubung ke OpenAI.',
      );
    }

    final res = await _tryGoogleGeminiOnline(
      apiKey: apiKey,
      systemPrompt: 'Balas sangat singkat dalam bahasa Indonesia.',
      prompt: 'Halo, konfirmasi koneksi Gemini aktif dalam 1 kalimat singkat.',
      history: const [],
    );
    if (res.message != null) {
      return AiConnectionTestResult(
        success: true,
        providerLabel: res.message!.sourceLabel ?? 'Gemini Online',
        message: 'Terhubung! (${res.message!.sourceLabel})',
      );
    }
    return AiConnectionTestResult(
      success: false,
      providerLabel: apiKey.startsWith('AQ.') ? 'Vertex AI Express' : 'Gemini API',
      message: res.lastError ?? 'Gagal terhubung ke server Gemini.',
    );
  }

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
    String? onlineError;

    if (apiKey.isNotEmpty) {
      final pageDetails = stats.take(25).map((s) {
        final info = MushafRepository.instance.getPageSync(s.pageNumber);
        return 'Hal.${s.pageNumber} (${info.surahNameLatin}, Juz ${info.juzNumber}): '
            'skor=${s.memoryScore}%, ulang=${s.reviewCount}x, intip=${s.peekCount}x';
      }).join('; ');

      final systemPrompt =
          'Kamu adalah asisten AI cerdas berbasis Gemini di aplikasi Murojaah Tracker. '
          'Kamu BISA menjawab pertanyaan APA SAJA secara bebas, alami, ramah, dan mendalam '
          'seperti chatbot AI umum (pengetahuan umum, sains, sejarah, pemrograman, tips hidup, '
          'curhat, fikih, tafsir, tajwid, bahasa Arab, dll.).\n\n'
          'Khusus JIKA pengguna bertanya tentang hafalan Al-Qur\'an, murojaah, progres, atau waktu sholatnya, '
          'manfaatkan data nyata pengguna di bawah ini (jangan memaksakan data ini jika pengguna bertanya topik lain/random):\n'
          '- Nama: ${settings.userName}\n'
          '- Lokasi: ${settings.currentAddress} (Sholat berikutnya: ${nextPrayer.key} pukul $nextPrayerHm)\n'
          '- Total Hafal: $memorizedCount / ${settings.totalTargetPages} halaman | Streak: $streak hari\n'
          '- Status Kekuatan: Mutqin=${mutqinPages.length}, Perlu Ulang=${guardPages.length}, Lemah=${criticalPages.length}\n'
          '- Detail Halaman: ${pageDetails.isEmpty ? "Belum ada catatan" : pageDetails}\n'
          '- Target Harian: ${settings.dailyNewPagesTarget} hal baru & ${settings.dailyMurojaahPagesTarget} hal murojaah.\n\n'
          'Aturan format:\n'
          '1. Jawab dalam bahasa yang digunakan pengguna (default: Bahasa Indonesia yang luwes).\n'
          '2. Gunakan **teks tebal** seperlunya untuk poin kunci agar mudah dibaca.\n'
          '3. HANYA jika kamu menyarankan pengguna menguji 1 halaman mushaf tertentu, tambahkan tag di akhir: [HALAMAN:nomor_halaman].';

      if (apiKey.startsWith('sk-')) {
        final openAiRes = await _tryOpenAiOnline(
          apiKey: apiKey,
          systemPrompt: systemPrompt,
          prompt: prompt,
          history: history,
        );
        if (openAiRes.message != null) {
          return openAiRes.message!;
        }
        onlineError = openAiRes.lastError;
      } else {
        final geminiRes = await _tryGoogleGeminiOnline(
          apiKey: apiKey,
          systemPrompt: systemPrompt,
          prompt: prompt,
          history: history,
        );
        if (geminiRes.message != null) {
          return geminiRes.message!;
        }
        onlineError = geminiRes.lastError;
      }
    }

    // Fallback offline cerdas jika tidak ada internet atau API gagal
    return _buildOfflineFallback(
      prompt: prompt,
      stats: stats,
      logs: logs,
      streak: streak,
      memorizedCount: memorizedCount,
      mutqinPages: mutqinPages,
      guardPages: guardPages,
      criticalPages: criticalPages,
      nextPrayer: nextPrayer,
      nextPrayerHm: nextPrayerHm,
      onlineError: onlineError,
    );
  }

  /// Menormalisasi riwayat percakapan agar SELALU dimulai dengan giliran 'user'
  /// dan bergantian rapi 'user' -> 'model' -> 'user' (wajib untuk Gemini & Vertex AI).
  List<Map<String, dynamic>> _buildNormalizedGeminiContents(
    List<ChatMessage> history,
    String currentPrompt,
  ) {
    final recent = history.length > 10
        ? history.sublist(history.length - 10)
        : history;

    final contents = <Map<String, dynamic>>[];

    for (final msg in recent) {
      final text = msg.text.trim();
      if (text.isEmpty) continue;
      final role = msg.isUser ? 'user' : 'model';

      // Lewati pesan 'model' di paling awal (misalnya pesan sambutan otomatis)
      if (contents.isEmpty && role == 'model') {
        continue;
      }

      if (contents.isNotEmpty && contents.last['role'] == role) {
        // Gabungkan jika ada 2 pesan berurutan dengan role sama
        final parts = contents.last['parts'] as List<dynamic>;
        final prevText = (parts.first as Map<String, dynamic>)['text'] as String;
        (parts.first as Map<String, dynamic>)['text'] = '$prevText\n$text';
      } else {
        contents.add({
          'role': role,
          'parts': [
            {'text': text}
          ],
        });
      }
    }

    final cleanPrompt = currentPrompt.trim();
    if (contents.isNotEmpty && contents.last['role'] == 'user') {
      final parts = contents.last['parts'] as List<dynamic>;
      final prevText = (parts.first as Map<String, dynamic>)['text'] as String;
      if (prevText != cleanPrompt) {
        (parts.first as Map<String, dynamic>)['text'] = '$prevText\n$cleanPrompt';
      }
    } else {
      contents.add({
        'role': 'user',
        'parts': [
          {'text': cleanPrompt}
        ],
      });
    }

    return contents;
  }

  Future<_OnlineAttemptResult> _tryGoogleGeminiOnline({
    required String apiKey,
    required String systemPrompt,
    required String prompt,
    required List<ChatMessage> history,
  }) async {
    final contents = _buildNormalizedGeminiContents(history, prompt);
    final isVertexExpressKey = apiKey.startsWith('AQ.');

    // Urutan endpoint & model disesuaikan dengan tipe API key:
    // - AQ.* -> Vertex AI Express Mode (aiplatform.googleapis.com) terlebih dahulu
    // - AIza* -> Google AI Studio (generativelanguage.googleapis.com) terlebih dahulu
    final endpoints = isVertexExpressKey
        ? const [
            ('Vertex AI • Gemini 2.5 Flash',
                'https://aiplatform.googleapis.com/v1/publishers/google/models/gemini-2.5-flash:generateContent'),
            ('Vertex AI • Gemini 2.5 Flash Lite',
                'https://aiplatform.googleapis.com/v1/publishers/google/models/gemini-2.5-flash-lite:generateContent'),
            ('Vertex AI • Gemini 2.0 Flash',
                'https://aiplatform.googleapis.com/v1/publishers/google/models/gemini-2.0-flash-001:generateContent'),
            ('Vertex AI Beta • Gemini 2.5 Flash',
                'https://aiplatform.googleapis.com/v1beta1/publishers/google/models/gemini-2.5-flash:generateContent'),
            ('Gemini AI Studio • 2.5 Flash',
                'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent'),
          ]
        : const [
            ('Gemini 2.5 Flash',
                'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent'),
            ('Gemini 2.5 Flash Lite',
                'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash-lite:generateContent'),
            ('Gemini 2.0 Flash',
                'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent'),
            ('Vertex AI • Gemini 2.5 Flash',
                'https://aiplatform.googleapis.com/v1/publishers/google/models/gemini-2.5-flash:generateContent'),
          ];

    String? lastError;

    for (final (label, baseUrl) in endpoints) {
      try {
        final encodedKey = Uri.encodeQueryComponent(apiKey);
        final uri = Uri.parse('$baseUrl?key=$encodedKey');
        final res = await http
            .post(
              uri,
              headers: const {
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
              body: jsonEncode({
                'systemInstruction': {
                  'role': 'system',
                  'parts': [
                    {'text': systemPrompt}
                  ]
                },
                'contents': contents,
                'generationConfig': {
                  'temperature': 0.75,
                  'maxOutputTokens': 1024,
                },
              }),
            )
            .timeout(const Duration(seconds: 22));

        if (res.statusCode == 200) {
          final decoded = jsonDecode(res.body) as Map<String, dynamic>;
          final candidates = decoded['candidates'] as List<dynamic>?;
          if (candidates != null && candidates.isNotEmpty) {
            final content =
                candidates.first['content'] as Map<String, dynamic>?;
            final parts = content?['parts'] as List<dynamic>?;
            if (parts != null && parts.isNotEmpty) {
              final buffer = StringBuffer();
              for (final p in parts) {
                final piece = (p as Map<String, dynamic>)['text'] as String?;
                if (piece != null) buffer.write(piece);
              }
              var rawText = buffer.toString().trim();
              if (rawText.isNotEmpty) {
                int? recPage;
                final tagMatch =
                    RegExp(r'\[HALAMAN\s*:\s*(\d+)\]', caseSensitive: false)
                        .firstMatch(rawText);
                if (tagMatch != null) {
                  final parsed = int.tryParse(tagMatch.group(1) ?? '');
                  if (parsed != null && parsed >= 1 && parsed <= 604) {
                    recPage = parsed;
                  }
                  rawText = rawText.replaceAll(tagMatch.group(0)!, '').trim();
                }
                return _OnlineAttemptResult(
                  message: ChatMessage(
                    text: rawText,
                    isUser: false,
                    timestamp: DateTime.now(),
                    recommendedPage: recPage,
                    sourceLabel: label,
                    isOnline: true,
                  ),
                );
              }
            }
          }
          lastError = 'Respons kosong dari $label.';
        } else {
          String detail = 'HTTP ${res.statusCode}';
          try {
            final errJson = jsonDecode(res.body) as Map<String, dynamic>;
            final errObj = errJson['error'];
            if (errObj is Map<String, dynamic> && errObj['message'] != null) {
              detail = 'HTTP ${res.statusCode}: ${errObj['message']}';
            }
          } catch (_) {}
          lastError = '$label -> $detail';
        }
      } catch (e) {
        lastError = 'Koneksi internet bermasalah / timeout ($e)';
      }
    }

    return _OnlineAttemptResult(lastError: lastError);
  }

  Future<_OnlineAttemptResult> _tryOpenAiOnline({
    required String apiKey,
    required String systemPrompt,
    required String prompt,
    required List<ChatMessage> history,
  }) async {
    try {
      final messages = <Map<String, String>>[
        {'role': 'system', 'content': systemPrompt},
      ];
      final recent = history.length > 8
          ? history.sublist(history.length - 8)
          : history;
      for (final msg in recent) {
        if (messages.length == 1 && !msg.isUser) continue;
        messages.add({
          'role': msg.isUser ? 'user' : 'assistant',
          'content': msg.text,
        });
      }
      messages.add({'role': 'user', 'content': prompt});

      final res = await http
          .post(
            Uri.parse('https://api.openai.com/v1/chat/completions'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $apiKey',
            },
            body: jsonEncode({
              'model': 'gpt-4o-mini',
              'messages': messages,
              'max_tokens': 800,
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        final choices = decoded['choices'] as List<dynamic>;
        if (choices.isNotEmpty) {
          var replyText =
              (choices.first['message']['content'] as String? ?? '').trim();
          int? recPage;
          final tagMatch =
              RegExp(r'\[HALAMAN\s*:\s*(\d+)\]', caseSensitive: false)
                  .firstMatch(replyText);
          if (tagMatch != null) {
            final parsed = int.tryParse(tagMatch.group(1) ?? '');
            if (parsed != null && parsed >= 1 && parsed <= 604) {
              recPage = parsed;
            }
            replyText = replyText.replaceAll(tagMatch.group(0)!, '').trim();
          }
          if (replyText.isNotEmpty) {
            return _OnlineAttemptResult(
              message: ChatMessage(
                text: replyText,
                isUser: false,
                timestamp: DateTime.now(),
                recommendedPage: recPage,
                sourceLabel: 'OpenAI • GPT-4o Mini',
                isOnline: true,
              ),
            );
          }
        }
      }
      return _OnlineAttemptResult(
        lastError: 'OpenAI HTTP ${res.statusCode}',
      );
    } catch (e) {
      return _OnlineAttemptResult(lastError: 'Gagal koneksi OpenAI ($e)');
    }
  }

  ChatMessage _buildOfflineFallback({
    required String prompt,
    required List<PageMemoryStat> stats,
    required List<ActivityLog> logs,
    required int streak,
    required int memorizedCount,
    required List<PageMemoryStat> mutqinPages,
    required List<PageMemoryStat> guardPages,
    required List<PageMemoryStat> criticalPages,
    required MapEntry<String, DateTime> nextPrayer,
    required String nextPrayerHm,
    String? onlineError,
  }) {
    final settings = SettingsRepository.instance.current;
    final normalized = prompt.toLowerCase();
    final isTahfidzQuery = normalized.contains('murojaah') ||
        normalized.contains('hafal') ||
        normalized.contains('jadwal') ||
        normalized.contains('mutasyabihat') ||
        normalized.contains('evaluasi') ||
        normalized.contains('sholat') ||
        normalized.contains('halaman') ||
        normalized.contains('juz');

    final errorNote = onlineError != null
        ? '\n\n_Catatan koneksi Gemini Online: ${onlineError.length > 140 ? "${onlineError.substring(0, 140)}..." : onlineError}_'
        : '';

    if (!isTahfidzQuery) {
      return ChatMessage(
        text:
            'Saat ini koneksi ke **Gemini AI Online** belum terhubung, sehingga pertanyaan umum belum bisa dijawab secara bebas.\n\n'
            'Pastikan internet aktif lalu cek tombol **Tes Koneksi AI** di menu **Pengaturan**.'
            '$errorNote',
        isUser: false,
        timestamp: DateTime.now(),
        sourceLabel: 'Offline / Gagal Koneksi AI',
        isOnline: false,
      );
    }

    if (normalized.contains('hari ini') ||
        normalized.contains('jadwal') ||
        normalized.contains('lakukan') ||
        normalized.contains('sholat')) {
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
              '**Jadwal Murojaah Hari Ini** (Progres: $todayMurojaah/${settings.dailyMurojaahPagesTarget} hal)\n\n'
              '1. **Prioritas Utama (Menjelang ${nextPrayer.key} $nextPrayerHm):** Uji **Halaman ${target.pageNumber} (${pageInfo.surahNameLatin})** — tercatat **${target.peekCount}x peek**.\n'
              '2. **Kunci Sambungan Ayat:** Putar pengulangan **3x per ayat** di tab Audio.\n'
              '3. **Hafalan Baru:** Lanjutkan target **${settings.dailyNewPagesTarget} halaman baru**.'
              '$errorNote',
          isUser: false,
          timestamp: DateTime.now(),
          recommendedPage: target.pageNumber,
          sourceLabel: 'Mode Offline Lokal',
          isOnline: false,
        );
      }

      final nextTarget = guardPages.isNotEmpty
          ? guardPages.first.pageNumber
          : settings.lastOpenedPage;
      return ChatMessage(
        text:
            'Hafalanmu stabil dengan **streak $streak hari**!\n\n'
            'Menjelang **${nextPrayer.key} ($nextPrayerHm)**, tuntaskan **${settings.dailyMurojaahPagesTarget} halaman murojaah** mulai dari **Halaman $nextTarget**.'
            '$errorNote',
        isUser: false,
        timestamp: DateTime.now(),
        recommendedPage: nextTarget,
        sourceLabel: 'Mode Offline Lokal',
        isOnline: false,
      );
    }

    if (normalized.contains('mutasyabihat') || normalized.contains('mirip')) {
      return ChatMessage(
        text:
            '**Strategi Ayat Mutasyabihat (Mushaf Madinah 15 Baris):**\n\n'
            '1. **Ikat Posisi Baris:** Ingat posisi halaman ganjil (kanan) / genap (kiri) serta nomor baris 1-15.\n'
            '2. **Latihan Ra\'sul Ayat:** Tutup halaman di tab **Blur** dan sambung hanya dari 2 kata pembuka di margin luar.'
            '$errorNote',
        isUser: false,
        timestamp: DateTime.now(),
        recommendedPage:
            criticalPages.isNotEmpty ? criticalPages.first.pageNumber : 2,
        sourceLabel: 'Mode Offline Lokal',
        isOnline: false,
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
          '• **Mutqin:** ${mutqinPages.length} hal | **Perlu Ulang:** ${guardPages.length} hal\n'
          '• **Prioritas:** $criticalList | **Total Peek:** $totalPeeks kali'
          '$errorNote',
      isUser: false,
      timestamp: DateTime.now(),
      recommendedPage:
          criticalPages.isNotEmpty ? criticalPages.first.pageNumber : null,
      sourceLabel: 'Mode Offline Lokal',
      isOnline: false,
    );
  }
}

class _OnlineAttemptResult {
  final ChatMessage? message;
  final String? lastError;

  const _OnlineAttemptResult({this.message, this.lastError});
}
