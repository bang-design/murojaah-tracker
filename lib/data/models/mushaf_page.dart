class RasulAyatMarker {
  final int ayah;
  final String snippet;

  const RasulAyatMarker({
    required this.ayah,
    required this.snippet,
  });

  factory RasulAyatMarker.fromJson(Map<String, dynamic> json) {
    return RasulAyatMarker(
      ayah: json['ayah'] as int,
      snippet: json['snippet'] as String,
    );
  }
}

class MushafLine {
  final int lineNumber; // 1 sampai 15
  final String text;
  final bool isHeader;
  final bool isBismillah;
  final RasulAyatMarker? rasulAyat;

  const MushafLine({
    required this.lineNumber,
    required this.text,
    this.isHeader = false,
    this.isBismillah = false,
    this.rasulAyat,
  });

  factory MushafLine.fromJson(Map<String, dynamic> json) {
    return MushafLine(
      lineNumber: json['lineNumber'] as int,
      text: json['text'] as String,
      isHeader: json['isHeader'] as bool? ?? false,
      isBismillah: json['isBismillah'] as bool? ?? false,
      rasulAyat: json['rasulAyat'] != null
          ? RasulAyatMarker.fromJson(json['rasulAyat'] as Map<String, dynamic>)
          : null,
    );
  }
}

class MushafVerseAudio {
  final int ayah;
  final int surah;
  final String arabic;
  final String audioUrl;

  const MushafVerseAudio({
    required this.ayah,
    this.surah = 1,
    required this.arabic,
    required this.audioUrl,
  });

  factory MushafVerseAudio.fromJson(Map<String, dynamic> json) {
    return MushafVerseAudio(
      ayah: json['ayah'] as int,
      surah: json['surah'] as int? ?? 1,
      arabic: json['arabic'] as String,
      audioUrl: json['audioUrl'] as String,
    );
  }
}

class MushafPage {
  final int pageNumber;
  final String surahName;
  final String surahNameLatin;
  final int juzNumber;
  final bool isRightPage;
  final List<MushafLine> lines;
  final List<MushafVerseAudio> verses;

  const MushafPage({
    required this.pageNumber,
    required this.surahName,
    required this.surahNameLatin,
    required this.juzNumber,
    required this.isRightPage,
    required this.lines,
    required this.verses,
  });

  factory MushafPage.fromJson(Map<String, dynamic> json) {
    return MushafPage(
      pageNumber: json['pageNumber'] as int,
      surahName: json['surahName'] as String,
      surahNameLatin: json['surahNameLatin'] as String,
      juzNumber: json['juzNumber'] as int,
      isRightPage: json['isRightPage'] as bool? ?? (json['pageNumber'] as int).isOdd,
      lines: (json['lines'] as List<dynamic>)
          .map((e) => MushafLine.fromJson(e as Map<String, dynamic>))
          .toList(),
      verses: (json['verses'] as List<dynamic>? ?? [])
          .map((e) => MushafVerseAudio.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
