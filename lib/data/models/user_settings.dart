import 'package:flutter/material.dart';

class UserSettings {
  final String userName;
  final String cityId;
  final ThemeMode themeMode;
  final int dailyNewPagesTarget;
  final int dailyMurojaahPagesTarget;
  final int totalTargetPages;
  final int lastOpenedPage;
  final String aiApiKey;

  const UserSettings({
    this.userName = 'Penghafal Al-Qur\'an',
    this.cityId = 'banjarbaru',
    this.themeMode = ThemeMode.system,
    this.dailyNewPagesTarget = 1,
    this.dailyMurojaahPagesTarget = 3,
    this.totalTargetPages = 604,
    this.lastOpenedPage = 1,
    this.aiApiKey = '',
  });

  UserSettings copyWith({
    String? userName,
    String? cityId,
    ThemeMode? themeMode,
    int? dailyNewPagesTarget,
    int? dailyMurojaahPagesTarget,
    int? totalTargetPages,
    int? lastOpenedPage,
    String? aiApiKey,
  }) {
    return UserSettings(
      userName: userName ?? this.userName,
      cityId: cityId ?? this.cityId,
      themeMode: themeMode ?? this.themeMode,
      dailyNewPagesTarget: dailyNewPagesTarget ?? this.dailyNewPagesTarget,
      dailyMurojaahPagesTarget:
          dailyMurojaahPagesTarget ?? this.dailyMurojaahPagesTarget,
      totalTargetPages: totalTargetPages ?? this.totalTargetPages,
      lastOpenedPage: lastOpenedPage ?? this.lastOpenedPage,
      aiApiKey: aiApiKey ?? this.aiApiKey,
    );
  }
}
