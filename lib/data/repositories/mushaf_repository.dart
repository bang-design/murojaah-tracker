import 'dart:convert';
import 'package:flutter/services.dart';
import '../datasources/local_database.dart';
import '../models/mushaf_page.dart';
import '../models/page_memory_stat.dart';

class MushafRepository {
  MushafRepository._();
  static final MushafRepository instance = MushafRepository._();

  final Map<int, MushafPage> _cachedPages = {};

  Future<void> preloadSamplePages() async {
    if (_cachedPages.isNotEmpty) return;
    final raw = await rootBundle.loadString('assets/data/sample_mushaf_pages.json');
    final list = jsonDecode(raw) as List<dynamic>;
    for (final item in list) {
      final page = MushafPage.fromJson(item as Map<String, dynamic>);
      _cachedPages[page.pageNumber] = page;
    }
  }

  /// Mengambil halaman 15 baris secara instan (dari cache offline atau generator terstruktur)
  MushafPage getPageSync(int pageNumber) {
    if (_cachedPages.containsKey(pageNumber)) {
      return _cachedPages[pageNumber]!;
    }

    // Struktur 15 baris siap pakai untuk halaman lain saat paket mushaf penuh belum diunduh
    final juz = ((pageNumber - 1) ~/ 20) + 1;
    final lines = List<MushafLine>.generate(15, (index) {
      final lineNum = index + 1;
      if (lineNum == 1) {
        return MushafLine(
          lineNumber: lineNum,
          text: 'الْجُزْءُ $juz • صَفْحَةُ $pageNumber',
          isHeader: true,
        );
      }
      final hasMarker = lineNum == 2 || lineNum == 6 || lineNum == 11;
      final verseNum = (pageNumber * 3) + (lineNum ~/ 3);
      return MushafLine(
        lineNumber: lineNum,
        text: 'وَلَقَدْ يَسَّرْنَا الْقُرْآنَ لِلذِّكْرِ فَهَلْ مِن مُّدَّكِرٍ ﴿$verseNum﴾',
        rasulAyat: hasMarker
            ? RasulAyatMarker(ayah: verseNum, snippet: 'وَلَقَدْ يَسَّرْنَا...')
            : null,
      );
    });

    final generated = MushafPage(
      pageNumber: pageNumber,
      surahName: 'مُصْحَفُ الْمَدِينَةِ',
      surahNameLatin: 'Halaman $pageNumber',
      juzNumber: juz.clamp(1, 30),
      isRightPage: pageNumber.isOdd,
      lines: lines,
      verses: [
        MushafVerseAudio(
          ayah: 1,
          arabic: 'وَلَقَدْ يَسَّرْنَا الْقُرْآنَ لِلذِّكْرِ فَهَلْ مِن مُّدَّكِرٍ',
          audioUrl: 'https://everyayah.com/data/Alafasy_128kbps/054017.mp3',
        ),
      ],
    );
    _cachedPages[pageNumber] = generated;
    return generated;
  }

  /// Mencatat otomatis setiap kali user menahan layar (Hold-to-Peek) di Mode Murojaah
  Future<void> recordPeek(int pageNumber) async {
    final current = await LocalDatabase.instance.getStatForPage(pageNumber);
    await LocalDatabase.instance.upsertStat(
      PageMemoryStat(
        pageNumber: pageNumber,
        reviewCount: current.reviewCount,
        peekCount: current.peekCount + 1,
        lastReviewed: current.lastReviewed,
        isMemorized: true,
      ),
    );
  }

  /// Mencatat sesi murojaah selesai dan memperbarui jadwal Spaced Repetition
  Future<void> completeMurojaahSession(int pageNumber, {required bool resetPeeks}) async {
    final current = await LocalDatabase.instance.getStatForPage(pageNumber);
    await LocalDatabase.instance.upsertStat(
      PageMemoryStat(
        pageNumber: pageNumber,
        reviewCount: current.reviewCount + 1,
        peekCount: resetPeeks ? 0 : (current.peekCount > 0 ? current.peekCount - 1 : 0),
        lastReviewed: DateTime.now(),
        isMemorized: true,
      ),
    );
  }
}
