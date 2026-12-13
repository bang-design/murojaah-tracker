import 'package:flutter/services.dart';

class HapticHelper {
  /// Getaran halus saat berpindah halaman dalam satu hamparan
  static Future<void> lightTap() async {
    await HapticFeedback.lightImpact();
  }

  /// Getaran tegas saat membalik lembar mushaf (halaman genap ke ganjil)
  static Future<void> pageFlip() async {
    await HapticFeedback.mediumImpact();
  }

  /// Getaran mikro saat menahan blur (Hold-to-Peek)
  static Future<void> peekPulse() async {
    await HapticFeedback.selectionClick();
  }
}
