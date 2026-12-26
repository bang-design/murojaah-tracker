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

  Map<String, dynamic> toJson() => {
        'ayah': ayah,
        'snippet': snippet,
      };
}

class MushafLine {
  final int lineNumber;
  final String text;
  final bool isHeader;
  final bool isBismillah;
  final List<RasulAyatMarker> rasulAyatList;

  const MushafLine({
    required this.lineNumber,
    required this.text,
    this.isHeader = false,
    this.isBismillah = false,
    this.rasulAyatList = const [],
  });

  RasulAyatMarker? get rasulAyat =>
      rasulAyatList.isNotEmpty ? rasulAyatList.first : null;

  factory MushafLine.fromJson(Map<String, dynamic> json) {
    final markers = <RasulAyatMarker>[];
    if (json['rasulAyatList'] is List) {
      for (final item in json['rasulAyatList'] as List<dynamic>) {
        if (item is Map<String, dynamic>) {
          markers.add(RasulAyatMarker.fromJson(item));
        }
      }
    } else if (json['rasulAyat'] != null) {
      markers.add(
        RasulAyatMarker.fromJson(json['rasulAyat'] as Map<String, dynamic>),
      );
    }

    return MushafLine(
      lineNumber: json['lineNumber'] as int,
      text: json['text'] as String,
      isHeader: json['isHeader'] as bool? ?? false,
      isBismillah: json['isBismillah'] as bool? ?? false,
      rasulAyatList: markers,
    );
  }

  Map<String, dynamic> toJson() => {
        'lineNumber': lineNumber,
        'text': text,
        'isHeader': isHeader,
        'isBismillah': isBismillah,
        'rasulAyat': rasulAyat?.toJson(),
        'rasulAyatList': rasulAyatList.map((e) => e.toJson()).toList(),
      };
}

class MushafVerseAudio {
  final int ayah;
  final int surah;
  final String arabic;
  final String translation;
  final String audioUrl;

  const MushafVerseAudio({
    required this.ayah,
    this.surah = 1,
    required this.arabic,
    this.translation = '',
    required this.audioUrl,
  });

  factory MushafVerseAudio.fromJson(Map<String, dynamic> json) {
    return MushafVerseAudio(
      ayah: json['ayah'] as int,
      surah: json['surah'] as int? ?? 1,
      arabic: json['arabic'] as String,
      translation: json['translation'] as String? ?? '',
      audioUrl: json['audioUrl'] as String,
    );
  }

  Map<String, dynamic> toJson() => {
        'ayah': ayah,
        'surah': surah,
        'arabic': arabic,
        'translation': translation,
        'audioUrl': audioUrl,
      };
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
      isRightPage:
          json['isRightPage'] as bool? ?? (json['pageNumber'] as int).isOdd,
      lines: (json['lines'] as List<dynamic>)
          .map((e) => MushafLine.fromJson(e as Map<String, dynamic>))
          .toList(),
      verses: (json['verses'] as List<dynamic>? ?? [])
          .map((e) => MushafVerseAudio.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'pageNumber': pageNumber,
        'surahName': surahName,
        'surahNameLatin': surahNameLatin,
        'juzNumber': juzNumber,
        'isRightPage': isRightPage,
        'lines': lines.map((e) => e.toJson()).toList(),
        'verses': verses.map((e) => e.toJson()).toList(),
      };
}
