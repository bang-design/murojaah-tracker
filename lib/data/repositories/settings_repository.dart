import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_settings.dart';

class SettingsRepository {
  SettingsRepository._();
  static final SettingsRepository instance = SettingsRepository._();

  final ValueNotifier<UserSettings> notifier =
      ValueNotifier<UserSettings>(const UserSettings());

  UserSettings get current => notifier.value;

  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final themeStr = _prefs?.getString('theme_mode') ?? 'system';
    final themeMode = switch (themeStr) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };

    final savedKey = _prefs?.getString('ai_api_key');
    const legacyKey = 'AQ.Ab8RN6Jn16Szjy5es_vb7S2fYA-x4WkWEDuBNfDbj0VmBlX0Cg';
    final resolvedApiKey =
        (savedKey == null || savedKey.isEmpty || savedKey == legacyKey)
            ? UserSettings.defaultGeminiApiKey
            : savedKey;
    if (savedKey == legacyKey) {
      await _prefs?.setString('ai_api_key', UserSettings.defaultGeminiApiKey);
    }

    notifier.value = UserSettings(
      userName: _prefs?.getString('user_name') ?? 'Penghafal Al-Qur\'an',
      currentAddress: _prefs?.getString('current_address') ??
          'Banjarbaru, Kalimantan Selatan',
      latitude: _prefs?.getDouble('latitude') ?? -3.4422,
      longitude: _prefs?.getDouble('longitude') ?? 114.8325,
      themeMode: themeMode,
      dailyNewPagesTarget: _prefs?.getInt('daily_new_target') ?? 1,
      dailyMurojaahPagesTarget: _prefs?.getInt('daily_murojaah_target') ?? 3,
      totalTargetPages: _prefs?.getInt('total_target_pages') ?? 604,
      lastOpenedPage: _prefs?.getInt('last_opened_page') ?? 1,
      aiApiKey: resolvedApiKey,
      showSifrMarks: _prefs?.getBool('show_sifr_marks') ?? false,
    );
  }

  Future<void> updateSettings(UserSettings next) async {
    notifier.value = next;
    final themeStr = switch (next.themeMode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };
    await _prefs?.setString('user_name', next.userName);
    await _prefs?.setString('current_address', next.currentAddress);
    await _prefs?.setDouble('latitude', next.latitude);
    await _prefs?.setDouble('longitude', next.longitude);
    await _prefs?.setString('theme_mode', themeStr);
    await _prefs?.setInt('daily_new_target', next.dailyNewPagesTarget);
    await _prefs?.setInt('daily_murojaah_target', next.dailyMurojaahPagesTarget);
    await _prefs?.setInt('total_target_pages', next.totalTargetPages);
    await _prefs?.setInt('last_opened_page', next.lastOpenedPage);
    await _prefs?.setString('ai_api_key', next.aiApiKey);
    await _prefs?.setBool('show_sifr_marks', next.showSifrMarks);
  }

  Future<void> cycleThemeMode() async {
    final nextMode = switch (current.themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    await updateSettings(current.copyWith(themeMode: nextMode));
  }

  Future<void> setLastOpenedPage(int page) async {
    if (current.lastOpenedPage == page) return;
    notifier.value = current.copyWith(lastOpenedPage: page);
    await _prefs?.setInt('last_opened_page', page);
  }
}
