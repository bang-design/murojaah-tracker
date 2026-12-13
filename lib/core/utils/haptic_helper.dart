import 'package:flutter/services.dart';

class HapticHelper {
  static Future<void> lightTap() async {
    await HapticFeedback.lightImpact();
  }

  static Future<void> pageFlip() async {
    await HapticFeedback.mediumImpact();
  }

  static Future<void> peekPulse() async {
    await HapticFeedback.selectionClick();
  }
}
