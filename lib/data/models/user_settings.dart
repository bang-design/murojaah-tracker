import 'package:flutter/material.dart';

class UserSettings {
  static const String defaultGeminiApiKey =
      'AQ.Ab8RN6J7OfUvOARrGvn-FH1tAGR2MM5eoEtd98KaLbKI_4gnDg';

  final String userName;
  final String currentAddress;
  final double latitude;
  final double longitude;
  final ThemeMode themeMode;
  final int dailyNewPagesTarget;
  final int dailyMurojaahPagesTarget;
  final int totalTargetPages;
  final int lastOpenedPage;
  final String aiApiKey;
  final bool showSifrMarks;
  final String cloudAccountEmail;
  final String cloudAccountName;
  final String cloudPhotoUrl;
  final String lastCloudSyncIso;

  const UserSettings({
    this.userName = 'Penghafal Al-Qur\'an',
    this.currentAddress = 'Banjarbaru, Kalimantan Selatan',
    this.latitude = -3.4422,
    this.longitude = 114.8325,
    this.themeMode = ThemeMode.system,
    this.dailyNewPagesTarget = 1,
    this.dailyMurojaahPagesTarget = 3,
    this.totalTargetPages = 604,
    this.lastOpenedPage = 1,
    this.aiApiKey = defaultGeminiApiKey,
    this.showSifrMarks = false,
    this.cloudAccountEmail = '',
    this.cloudAccountName = '',
    this.cloudPhotoUrl = '',
    this.lastCloudSyncIso = '',
  });

  bool get isCloudSignedIn => cloudAccountEmail.trim().isNotEmpty;

  UserSettings copyWith({
    String? userName,
    String? currentAddress,
    double? latitude,
    double? longitude,
    ThemeMode? themeMode,
    int? dailyNewPagesTarget,
    int? dailyMurojaahPagesTarget,
    int? totalTargetPages,
    int? lastOpenedPage,
    String? aiApiKey,
    bool? showSifrMarks,
    String? cloudAccountEmail,
    String? cloudAccountName,
    String? cloudPhotoUrl,
    String? lastCloudSyncIso,
  }) {
    return UserSettings(
      userName: userName ?? this.userName,
      currentAddress: currentAddress ?? this.currentAddress,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      themeMode: themeMode ?? this.themeMode,
      dailyNewPagesTarget: dailyNewPagesTarget ?? this.dailyNewPagesTarget,
      dailyMurojaahPagesTarget:
          dailyMurojaahPagesTarget ?? this.dailyMurojaahPagesTarget,
      totalTargetPages: totalTargetPages ?? this.totalTargetPages,
      lastOpenedPage: lastOpenedPage ?? this.lastOpenedPage,
      aiApiKey: aiApiKey ?? this.aiApiKey,
      showSifrMarks: showSifrMarks ?? this.showSifrMarks,
      cloudAccountEmail: cloudAccountEmail ?? this.cloudAccountEmail,
      cloudAccountName: cloudAccountName ?? this.cloudAccountName,
      cloudPhotoUrl: cloudPhotoUrl ?? this.cloudPhotoUrl,
      lastCloudSyncIso: lastCloudSyncIso ?? this.lastCloudSyncIso,
    );
  }
}
