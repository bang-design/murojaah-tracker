class QuranTextSanitizer {
  /// Menghapus tanda Sifr Mustadir (U+06DF) dan Sifr Mustatil (U+06E0) yang pada
  /// beberapa renderer Android/Impeller + KFGQPC TTF muncul sebagai simbol bulat putih
  /// di belakang Alif pada lafadz seperti قَالُوا۟ dan ءَامَنُوا۟.
  /// Jika [showSifrMarks] bernilai true, teks KFGQPC ditampilkan 100% apa adanya.
  static String format(String text, {bool showSifrMarks = false}) {
    if (showSifrMarks || text.isEmpty) return text;
    return text.replaceAll('\u06DF', '').replaceAll('\u06E0', '');
  }
}
