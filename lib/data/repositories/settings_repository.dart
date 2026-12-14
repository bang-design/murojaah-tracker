import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_settings.dart';

class SettingsRepository {
  SettingsRepository._();
  static final SettingsRepository instance = SettingsRepository._();

  UserSettings _current = const UserSettings();

  final ValueNotifier<UserSettings> notifier =
      ValueNotifier<UserSettings>(const UserSettings());
  final ValueNotifier<ThemeMode> themeModeNotifier =
      ValueNotifier<ThemeMode>(ThemeMode.system);
  final ValueNotifier<bool> showSifrMarksNotifier = ValueNotifier<bool>(false);
  final ValueNotifier<int> lastOpenedPageNotifier = ValueNotifier<int>(1);

  UserSettings get current => _current;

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

    final loaded = UserSettings(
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
      cloudAccountEmail: _prefs?.getString('cloud_account_email') ?? '',
      cloudAccountName: _prefs?.getString('cloud_account_name') ?? '',
      cloudPhotoUrl: _prefs?.getString('cloud_photo_url') ?? '',
      lastCloudSyncIso: _prefs?.getString('last_cloud_sync_iso') ?? '',
    );

    _current = loaded;
    notifier.value = loaded;
    themeModeNotifier.value = loaded.themeMode;
    showSifrMarksNotifier.value = loaded.showSifrMarks;
    lastOpenedPageNotifier.value = loaded.lastOpenedPage;
  }

  Future<void> updateSettings(UserSettings next) async {
    _current = next;
    notifier.value = next;
    if (themeModeNotifier.value != next.themeMode) {
      themeModeNotifier.value = next.themeMode;
    }
    if (showSifrMarksNotifier.value != next.showSifrMarks) {
      showSifrMarksNotifier.value = next.showSifrMarks;
    }
    if (lastOpenedPageNotifier.value != next.lastOpenedPage) {
      lastOpenedPageNotifier.value = next.lastOpenedPage;
    }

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
    await _prefs?.setString('cloud_account_email', next.cloudAccountEmail);
    await _prefs?.setString('cloud_account_name', next.cloudAccountName);
    await _prefs?.setString('cloud_photo_url', next.cloudPhotoUrl);
    await _prefs?.setString('last_cloud_sync_iso', next.lastCloudSyncIso);
  }

  Future<void> cycleThemeMode() async {
    final nextMode = switch (_current.themeMode) {
      ThemeMode.system => ThemeMode.light,
      ThemeMode.light => ThemeMode.dark,
      ThemeMode.dark => ThemeMode.system,
    };
    await updateSettings(_current.copyWith(themeMode: nextMode));
  }

  /// Hanya memperbarui lastOpenedPageNotifier tanpa memicu rebuild global
  /// sehingga geser halaman mushaf berjalan 60-120 FPS tanpa lag.
  Future<void> setLastOpenedPage(int page) async {
    if (_current.lastOpenedPage == page) return;
    _current = _current.copyWith(lastOpenedPage: page);
    lastOpenedPageNotifier.value = page;
    await _prefs?.setInt('last_opened_page', page);
  }
}
