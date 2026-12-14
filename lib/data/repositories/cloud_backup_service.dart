import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import '../../core/constants/app_constants.dart';
import '../datasources/local_database.dart';
import '../models/activity_log.dart';
import '../models/page_memory_stat.dart';
import 'settings_repository.dart';

class CloudActionResult {
  final bool success;
  final String message;

  const CloudActionResult({
    required this.success,
    required this.message,
  });
}

class CloudBackupService {
  CloudBackupService._();
  static final CloudBackupService instance = CloudBackupService._();

  static const String _backupFileName = 'murojaah_tracker_backup_v2.json';
  static const List<String> _scopes = <String>[
    'email',
    'https://www.googleapis.com/auth/drive.appdata',
  ];

  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: _scopes);
  GoogleSignInAccount? _currentUser;

  GoogleSignInAccount? get currentUser => _currentUser;

  /// Cek sesi login Google secara senyap saat startup tanpa memblokir UI.
  Future<void> initSilentSignIn() async {
    try {
      final account = await _googleSignIn.signInSilently();
      if (account != null) {
        _currentUser = account;
        await _persistAccountInfo(account);
      }
    } catch (_) {
      // Aman diabaikan bila OAuth belum dikonfigurasi atau perangkat offline
    }
  }

  Future<void> _persistAccountInfo(GoogleSignInAccount account) async {
    final current = SettingsRepository.instance.current;
    final displayName = (account.displayName ?? '').trim();
    final shouldAdoptName = displayName.isNotEmpty &&
        (current.userName.trim().isEmpty ||
            current.userName == 'Penghafal Al-Qur\'an');

    await SettingsRepository.instance.updateSettings(
      current.copyWith(
        userName: shouldAdoptName ? displayName : current.userName,
        cloudAccountEmail: account.email,
        cloudAccountName: displayName,
        cloudPhotoUrl: account.photoUrl ?? '',
      ),
    );
  }

  String _formatGoogleSignInError(Object error) {
    final raw = error.toString();
    if (error is PlatformException) {
      if (raw.contains('10') || raw.contains('DEVELOPER_ERROR')) {
        return 'Login Google membutuhkan pendaftaran OAuth Android (package com.murojaah.tracker + SHA-1 APK) di Google Cloud Console dengan Google Drive API aktif. Sementara ini, Anda tetap bisa memakai Cadangan Kode Instan di bawah.';
      }
      if (raw.contains('7') || raw.contains('NETWORK_ERROR')) {
        return 'Koneksi internet bermasalah. Pastikan internet aktif lalu coba masuk lagi.';
      }
      if (raw.contains('12500') || raw.contains('sign_in_failed')) {
        return 'Login Google gagal (konfigurasi OAuth Google Cloud belum aktif untuk APK ini). Gunakan Cadangan Kode Instan di bawah agar progres tetap aman.';
      }
    }
    if (kIsWeb && raw.toLowerCase().contains('client')) {
      return 'Login Google di pratinjau Web membutuhkan Google OAuth Web Client ID. Gunakan Cadangan Kode Instan untuk ekspor/impor data.';
    }
    return 'Gagal masuk dengan Google: $raw';
  }

  Future<CloudActionResult> signInWithGoogle() async {
    try {
      final account = await _googleSignIn.signIn();
      if (account == null) {
        return const CloudActionResult(
          success: false,
          message: 'Login Google dibatalkan.',
        );
      }
      _currentUser = account;
      await _persistAccountInfo(account);
      return CloudActionResult(
        success: true,
        message: 'Masuk sebagai ${account.email}',
      );
    } catch (e) {
      return CloudActionResult(
        success: false,
        message: _formatGoogleSignInError(e),
      );
    }
  }

  Future<void> signOutGoogle() async {
    try {
      await _googleSignIn.signOut();
    } catch (_) {}
    _currentUser = null;
    final current = SettingsRepository.instance.current;
    await SettingsRepository.instance.updateSettings(
      current.copyWith(
        cloudAccountEmail: '',
        cloudAccountName: '',
        cloudPhotoUrl: '',
      ),
    );
  }

  /// Susun paket data profil + seluruh progres hafalan & kalender (tanpa menyertakan API key pribadi).
  Future<Map<String, dynamic>> buildBackupPayload() async {
    final settings = SettingsRepository.instance.current;
    final stats = await LocalDatabase.instance.getAllStats();
    final logs = await LocalDatabase.instance.getAllActivityLogs();

    final themeStr = switch (settings.themeMode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    };

    return <String, dynamic>{
      'schemaVersion': 2,
      'appVersion': '2.2.0',
      'exportedAt': DateTime.now().toIso8601String(),
      'profile': <String, dynamic>{
        'userName': settings.userName,
        'dailyNewPagesTarget': settings.dailyNewPagesTarget,
        'dailyMurojaahPagesTarget': settings.dailyMurojaahPagesTarget,
        'totalTargetPages': settings.totalTargetPages,
        'lastOpenedPage': settings.lastOpenedPage,
        'themeMode': themeStr,
        'showSifrMarks': settings.showSifrMarks,
      },
      'pageStats': stats.map((s) => s.toMap()).toList(),
      'activityLogs': logs.map((l) => l.toMap()..remove('id')).toList(),
    };
  }

  Future<CloudActionResult> applyBackupPayload(
    Map<String, dynamic> payload, {
    String? syncedAtIso,
  }) async {
    try {
      final rawStats = payload['pageStats'] as List<dynamic>? ?? const [];
      final rawLogs = payload['activityLogs'] as List<dynamic>? ?? const [];

      final stats = <PageMemoryStat>[];
      for (final item in rawStats) {
        if (item is Map<String, dynamic>) {
          stats.add(PageMemoryStat.fromMap(item));
        }
      }

      final logs = <ActivityLog>[];
      for (final item in rawLogs) {
        if (item is Map<String, dynamic>) {
          logs.add(ActivityLog.fromMap(item));
        }
      }

      await LocalDatabase.instance.replaceAllProgress(
        stats: stats,
        logs: logs,
      );

      final current = SettingsRepository.instance.current;
      final profile = payload['profile'] as Map<String, dynamic>?;
      ThemeMode restoredTheme = current.themeMode;
      if (profile != null) {
        final themeStr = profile['themeMode'] as String?;
        if (themeStr == 'light') restoredTheme = ThemeMode.light;
        if (themeStr == 'dark') restoredTheme = ThemeMode.dark;
        if (themeStr == 'system') restoredTheme = ThemeMode.system;
      }

      final restoredLastPage =
          ((profile?['lastOpenedPage'] as num?)?.toInt() ??
                  current.lastOpenedPage)
              .clamp(1, AppConstants.totalMushafPages);

      await SettingsRepository.instance.updateSettings(
        current.copyWith(
          userName: (profile?['userName'] as String?)?.trim().isNotEmpty == true
              ? (profile!['userName'] as String).trim()
              : current.userName,
          dailyNewPagesTarget:
              ((profile?['dailyNewPagesTarget'] as num?)?.toInt() ??
                      current.dailyNewPagesTarget)
                  .clamp(1, 20),
          dailyMurojaahPagesTarget:
              ((profile?['dailyMurojaahPagesTarget'] as num?)?.toInt() ??
                      current.dailyMurojaahPagesTarget)
                  .clamp(1, 40),
          totalTargetPages:
              ((profile?['totalTargetPages'] as num?)?.toInt() ??
                      current.totalTargetPages)
                  .clamp(1, AppConstants.totalMushafPages),
          lastOpenedPage: restoredLastPage,
          themeMode: restoredTheme,
          showSifrMarks:
              (profile?['showSifrMarks'] as bool?) ?? current.showSifrMarks,
          lastCloudSyncIso: syncedAtIso ?? DateTime.now().toIso8601String(),
        ),
      );

      return CloudActionResult(
        success: true,
        message:
            'Berhasil memulihkan ${stats.length} catatan halaman & ${logs.length} riwayat aktivitas!',
      );
    } catch (e) {
      return CloudActionResult(
        success: false,
        message: 'Format data cadangan tidak valid ($e)',
      );
    }
  }

  /// Ekspor kode cadangan ringkas (Base64Url) untuk disalin ke Google Keep / catatan / HP baru.
  Future<String> exportBackupCode() async {
    final payload = await buildBackupPayload();
    final encoded = base64UrlEncode(utf8.encode(jsonEncode(payload)));
    return 'MT2:$encoded';
  }

  /// Impor kode cadangan (mendukung prefix MT2: maupun JSON mentah).
  Future<CloudActionResult> importBackupCode(String rawInput) async {
    final trimmed = rawInput.trim();
    if (trimmed.isEmpty) {
      return const CloudActionResult(
        success: false,
        message: 'Kode cadangan masih kosong.',
      );
    }
    try {
      final String jsonStr;
      if (trimmed.startsWith('MT2:')) {
        final b64 = trimmed.substring(4).replaceAll(RegExp(r'\s+'), '');
        jsonStr = utf8.decode(base64Url.decode(base64Url.normalize(b64)));
      } else {
        jsonStr = trimmed;
      }
      final decoded = jsonDecode(jsonStr);
      if (decoded is! Map<String, dynamic>) {
        return const CloudActionResult(
          success: false,
          message: 'Struktur cadangan tidak dikenali.',
        );
      }
      return await applyBackupPayload(decoded);
    } catch (_) {
      return const CloudActionResult(
        success: false,
        message: 'Kode cadangan rusak atau terpotong. Pastikan seluruh teks tersalin utuh.',
      );
    }
  }

  Future<GoogleSignInAccount?> _ensureSignedInAccount() async {
    _currentUser ??= await _googleSignIn.signInSilently();
    _currentUser ??= await _googleSignIn.signIn();
    if (_currentUser != null) {
      await _persistAccountInfo(_currentUser!);
    }
    return _currentUser;
  }

  Future<String?> _findDriveBackupFileId(Map<String, String> authHeaders) async {
    final uri = Uri.https(
      'www.googleapis.com',
      '/drive/v3/files',
      <String, String>{
        'spaces': 'appDataFolder',
        'q': "name='$_backupFileName' and trashed=false",
        'fields': 'files(id,name,modifiedTime)',
        'pageSize': '1',
      },
    );
    final res = await http
        .get(uri, headers: authHeaders)
        .timeout(const Duration(seconds: 20));
    if (res.statusCode != 200) {
      throw Exception('Google Drive HTTP ${res.statusCode}: ${res.body}');
    }
    final decoded = jsonDecode(res.body) as Map<String, dynamic>;
    final files = decoded['files'] as List<dynamic>? ?? const [];
    if (files.isEmpty) return null;
    return (files.first as Map<String, dynamic>)['id'] as String?;
  }

  /// Simpan cadangan langsung ke folder aplikasi pribadi di Google Drive (appDataFolder).
  Future<CloudActionResult> backupToGoogleDrive() async {
    try {
      final account = await _ensureSignedInAccount();
      if (account == null) {
        return const CloudActionResult(
          success: false,
          message: 'Masuk dengan akun Google terlebih dahulu untuk mencadangkan ke Cloud.',
        );
      }

      final authHeaders = await account.authHeaders;
      final payload = await buildBackupPayload();
      final jsonBody = jsonEncode(payload);
      final existingFileId = await _findDriveBackupFileId(authHeaders);

      http.Response uploadRes;
      if (existingFileId != null) {
        final uri = Uri.https(
          'www.googleapis.com',
          '/upload/drive/v3/files/$existingFileId',
          <String, String>{'uploadType': 'media'},
        );
        uploadRes = await http
            .patch(
              uri,
              headers: <String, String>{
                ...authHeaders,
                'Content-Type': 'application/json; charset=UTF-8',
              },
              body: jsonBody,
            )
            .timeout(const Duration(seconds: 25));
      } else {
        const boundary = 'murojaah_tracker_drive_boundary_v2';
        final metadata = jsonEncode(<String, dynamic>{
          'name': _backupFileName,
          'parents': <String>['appDataFolder'],
          'mimeType': 'application/json',
        });
        final multipartBody = '--$boundary\r\n'
            'Content-Type: application/json; charset=UTF-8\r\n\r\n'
            '$metadata\r\n'
            '--$boundary\r\n'
            'Content-Type: application/json; charset=UTF-8\r\n\r\n'
            '$jsonBody\r\n'
            '--$boundary--';

        final uri = Uri.https(
          'www.googleapis.com',
          '/upload/drive/v3/files',
          <String, String>{'uploadType': 'multipart'},
        );
        uploadRes = await http
            .post(
              uri,
              headers: <String, String>{
                ...authHeaders,
                'Content-Type': 'multipart/related; boundary=$boundary',
              },
              body: multipartBody,
            )
            .timeout(const Duration(seconds: 25));
      }

      if (uploadRes.statusCode != 200 && uploadRes.statusCode != 201) {
        return CloudActionResult(
          success: false,
          message:
              'Gagal menyimpan ke Google Drive (HTTP ${uploadRes.statusCode}). Pastikan Google Drive API aktif di Google Cloud Console.',
        );
      }

      final nowIso = DateTime.now().toIso8601String();
      final current = SettingsRepository.instance.current;
      await SettingsRepository.instance.updateSettings(
        current.copyWith(lastCloudSyncIso: nowIso),
      );

      final statsCount = (payload['pageStats'] as List).length;
      final logsCount = (payload['activityLogs'] as List).length;
      return CloudActionResult(
        success: true,
        message:
            'Cadangan tersimpan di Google Drive (${account.email}): $statsCount hal. & $logsCount riwayat.',
      );
    } catch (e) {
      return CloudActionResult(
        success: false,
        message: _formatGoogleSignInError(e),
      );
    }
  }

  /// Pulihkan data profil, statistik hafalan & kalender dari Google Drive pribadi.
  Future<CloudActionResult> restoreFromGoogleDrive() async {
    try {
      final account = await _ensureSignedInAccount();
      if (account == null) {
        return const CloudActionResult(
          success: false,
          message: 'Masuk dengan akun Google terlebih dahulu untuk memulihkan dari Cloud.',
        );
      }

      final authHeaders = await account.authHeaders;
      final existingFileId = await _findDriveBackupFileId(authHeaders);
      if (existingFileId == null) {
        return CloudActionResult(
          success: false,
          message:
              'Belum ada file cadangan di Google Drive untuk akun ${account.email}.',
        );
      }

      final downloadUri = Uri.https(
        'www.googleapis.com',
        '/drive/v3/files/$existingFileId',
        <String, String>{'alt': 'media'},
      );
      final res = await http
          .get(downloadUri, headers: authHeaders)
          .timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) {
        return CloudActionResult(
          success: false,
          message:
              'Gagal mengunduh cadangan dari Google Drive (HTTP ${res.statusCode}).',
        );
      }

      final decoded = jsonDecode(utf8.decode(res.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        return const CloudActionResult(
          success: false,
          message: 'File cadangan di Google Drive tidak valid.',
        );
      }

      return await applyBackupPayload(
        decoded,
        syncedAtIso: DateTime.now().toIso8601String(),
      );
    } catch (e) {
      return CloudActionResult(
        success: false,
        message: _formatGoogleSignInError(e),
      );
    }
  }
}
