import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/haptic_helper.dart';
import '../../data/models/user_settings.dart';
import '../../data/repositories/ai_coach_repository.dart';
import '../../data/repositories/cloud_backup_service.dart';
import '../../data/repositories/location_service.dart';
import '../../data/repositories/settings_repository.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late TextEditingController _nameController;
  late TextEditingController _apiKeyController;
  late ThemeMode _selectedTheme;
  late bool _showSifrMarks;
  bool _obscureApiKey = true;
  bool _updatingLocation = false;
  bool _testingAi = false;
  String? _aiTestStatus;
  bool? _aiTestOk;

  bool _cloudBusy = false;
  String? _cloudStatus;
  bool? _cloudOk;

  @override
  void initState() {
    super.initState();
    final s = SettingsRepository.instance.current;
    _nameController = TextEditingController(text: s.userName);
    _apiKeyController = TextEditingController(text: s.aiApiKey);
    _selectedTheme = s.themeMode;
    _showSifrMarks = s.showSifrMarks;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  String _formatSyncTime(String iso) {
    if (iso.isEmpty) return 'Belum pernah disinkronkan';
    final dt = DateTime.tryParse(iso)?.toLocal();
    if (dt == null) return 'Tersinkron';
    final d = dt.day.toString().padLeft(2, '0');
    final mo = dt.month.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final mi = dt.minute.toString().padLeft(2, '0');
    return 'Sinkron terakhir: $d/$mo/${dt.year} $h:$mi';
  }

  Future<void> _signInGoogle() async {
    if (_cloudBusy) return;
    HapticHelper.lightTap();
    setState(() {
      _cloudBusy = true;
      _cloudStatus = null;
    });
    final res = await CloudBackupService.instance.signInWithGoogle();
    if (!mounted) return;
    final latest = SettingsRepository.instance.current;
    _nameController.text = latest.userName;
    setState(() {
      _cloudBusy = false;
      _cloudOk = res.success;
      _cloudStatus = res.message;
    });
  }

  Future<void> _signOutGoogle() async {
    if (_cloudBusy) return;
    HapticHelper.lightTap();
    setState(() {
      _cloudBusy = true;
      _cloudStatus = null;
    });
    await CloudBackupService.instance.signOutGoogle();
    if (!mounted) return;
    setState(() {
      _cloudBusy = false;
      _cloudOk = true;
      _cloudStatus = 'Berhasil keluar dari akun Google.';
    });
  }

  Future<void> _backupToDrive() async {
    if (_cloudBusy) return;
    HapticHelper.pageFlip();
    setState(() {
      _cloudBusy = true;
      _cloudStatus = 'Menyimpan progres hafalan ke Google Drive...';
      _cloudOk = null;
    });
    final res = await CloudBackupService.instance.backupToGoogleDrive();
    if (!mounted) return;
    setState(() {
      _cloudBusy = false;
      _cloudOk = res.success;
      _cloudStatus = res.message;
    });
  }

  Future<void> _restoreFromDrive() async {
    if (_cloudBusy) return;
    HapticHelper.lightTap();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pulihkan dari Google Drive?'),
        content: const Text(
          'Catatan hafalan, riwayat kalender, dan target harian di perangkat ini akan diganti dengan cadangan terbaru dari Google Drive Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style:
                FilledButton.styleFrom(backgroundColor: AppColors.accentSage),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Pulihkan'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;

    setState(() {
      _cloudBusy = true;
      _cloudStatus = 'Mengunduh cadangan dari Google Drive...';
      _cloudOk = null;
    });
    final res = await CloudBackupService.instance.restoreFromGoogleDrive();
    if (!mounted) return;
    final latest = SettingsRepository.instance.current;
    _nameController.text = latest.userName;
    _selectedTheme = latest.themeMode;
    _showSifrMarks = latest.showSifrMarks;
    setState(() {
      _cloudBusy = false;
      _cloudOk = res.success;
      _cloudStatus = res.message;
    });
  }

  Future<void> _copyInstantBackupCode() async {
    if (_cloudBusy) return;
    HapticHelper.lightTap();
    setState(() => _cloudBusy = true);
    try {
      final code = await CloudBackupService.instance.exportBackupCode();
      await Clipboard.setData(ClipboardData(text: code));
      if (!mounted) return;
      setState(() {
        _cloudBusy = false;
        _cloudOk = true;
        _cloudStatus =
            'Kode cadangan disalin! Simpan di Google Keep, catatan, atau kirim ke HP baru.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _cloudBusy = false;
        _cloudOk = false;
        _cloudStatus = 'Gagal membuat kode cadangan ($e)';
      });
    }
  }

  Future<void> _openRestoreCodeDialog() async {
    if (_cloudBusy) return;
    HapticHelper.lightTap();
    final ctrl = TextEditingController();
    final rawCode = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Pulihkan dari Kode Cadangan'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tempel kode cadangan (berawalan MT2:...) yang sebelumnya Anda salin:',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: 'MT2:eyJzY2hlbWFWZXJzaW9uIjoy...',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Batal'),
          ),
          FilledButton(
            style:
                FilledButton.styleFrom(backgroundColor: AppColors.accentSage),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text),
            child: const Text('Pulihkan Data'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (rawCode == null || !mounted) return;

    setState(() => _cloudBusy = true);
    final res = await CloudBackupService.instance.importBackupCode(rawCode);
    if (!mounted) return;
    final latest = SettingsRepository.instance.current;
    _nameController.text = latest.userName;
    _selectedTheme = latest.themeMode;
    _showSifrMarks = latest.showSifrMarks;
    setState(() {
      _cloudBusy = false;
      _cloudOk = res.success;
      _cloudStatus = res.message;
    });
  }

  Future<void> _refreshGps() async {
    if (_updatingLocation) return;
    HapticHelper.lightTap();
    setState(() => _updatingLocation = true);
    final res = await LocationService.instance.updateCurrentLocationOnline();
    if (!mounted) return;
    setState(() => _updatingLocation = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(res.message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _testAiConnection() async {
    if (_testingAi) return;
    HapticHelper.lightTap();
    final trimmedKey = _apiKeyController.text.trim();
    setState(() {
      _testingAi = true;
      _aiTestStatus = null;
    });
    final res = await AiCoachRepository.instance.testConnection(trimmedKey);
    if (res.success) {
      // Otomatis simpan API key baru yang terbukti aktif agar langsung dipakai di AI Coach
      final current = SettingsRepository.instance.current;
      await SettingsRepository.instance.updateSettings(
        current.copyWith(aiApiKey: trimmedKey),
      );
    }
    if (!mounted) return;
    setState(() {
      _testingAi = false;
      _aiTestOk = res.success;
      _aiTestStatus = res.success
          ? '${res.message} — API key otomatis tersimpan!'
          : res.message;
    });
  }

  Future<void> _save() async {
    HapticHelper.pageFlip();
    AiCoachRepository.instance.clearModelCache();
    final current = SettingsRepository.instance.current;
    await SettingsRepository.instance.updateSettings(
      current.copyWith(
        userName: _nameController.text.trim().isEmpty
            ? 'Penghafal Al-Qur\'an'
            : _nameController.text.trim(),
        themeMode: _selectedTheme,
        aiApiKey: _apiKeyController.text.trim(),
        showSifrMarks: _showSifrMarks,
      ),
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Pengaturan tersimpan permanen di perangkat'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final surface = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final border =
        isDark ? AppColors.darkPaperBorder : AppColors.lightPaperBorder;
    final secondaryText =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return ValueListenableBuilder<UserSettings>(
      valueListenable: SettingsRepository.instance.notifier,
      builder: (context, settings, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('Profil & Pengaturan'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // 1. Kartu Profil & Cadangan Cloud (Login Google + Google Drive + Kode Instan)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (settings.cloudPhotoUrl.isNotEmpty)
                          ClipRRect(
                            borderRadius: BorderRadius.circular(22),
                            child: Image.network(
                              settings.cloudPhotoUrl,
                              width: 44,
                              height: 44,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const CircleAvatar(
                                radius: 22,
                                backgroundColor: AppColors.accentSage,
                                child: Icon(Icons.person_rounded,
                                    color: Colors.white),
                              ),
                            ),
                          )
                        else
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color:
                                  AppColors.accentSage.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.cloud_sync_rounded,
                              color: AppColors.accentSage,
                            ),
                          ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Profil & Cadangan Cloud',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                settings.isCloudSignedIn
                                    ? settings.cloudAccountEmail
                                    : 'Simpan progres hafalan & kalender ke Cloud',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: settings.isCloudSignedIn
                                      ? AppColors.statusMutqin
                                      : secondaryText,
                                  fontWeight: settings.isCloudSignedIn
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        labelText: 'Nama Panggilan',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _formatSyncTime(settings.lastCloudSyncIso),
                      style: TextStyle(fontSize: 11.5, color: secondaryText),
                    ),
                    const SizedBox(height: 10),

                    if (!settings.isCloudSignedIn)
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.accentSage,
                            padding: const EdgeInsets.symmetric(vertical: 11),
                          ),
                          onPressed: _cloudBusy ? null : _signInGoogle,
                          icon: _cloudBusy
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.login_rounded, size: 18),
                          label: const Text(
                            'Masuk dengan Akun Google (Drive Cloud)',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                      )
                    else ...[
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.accentSage,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: _cloudBusy ? null : _backupToDrive,
                              icon: const Icon(Icons.cloud_upload_rounded,
                                  size: 17),
                              label: const Text('Cadangkan',
                                  style: TextStyle(fontSize: 12.5)),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 10),
                              ),
                              onPressed: _cloudBusy ? null : _restoreFromDrive,
                              icon: const Icon(Icons.cloud_download_rounded,
                                  size: 17),
                              label: const Text('Pulihkan',
                                  style: TextStyle(fontSize: 12.5)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                          onPressed: _cloudBusy ? null : _signOutGoogle,
                          icon: const Icon(Icons.logout_rounded, size: 15),
                          label: const Text('Keluar Akun Google',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),
                    Divider(height: 1, color: border),
                    const SizedBox(height: 10),
                    Text(
                      'Cadangan Kode Instan (Tanpa Setup / Pindah HP)',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: secondaryText,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _cloudBusy ? null : _copyInstantBackupCode,
                            icon: const Icon(Icons.copy_all_rounded, size: 16),
                            label: const Text('Salin Kode',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _cloudBusy ? null : _openRestoreCodeDialog,
                            icon: const Icon(Icons.restore_rounded, size: 16),
                            label: const Text('Pulihkan Kode',
                                style: TextStyle(fontSize: 12)),
                          ),
                        ),
                      ],
                    ),

                    if (_cloudStatus != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (_cloudOk == false
                                  ? AppColors.statusCritical
                                  : AppColors.statusMutqin)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _cloudStatus!,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _cloudOk == false
                                ? AppColors.statusCritical
                                : AppColors.statusMutqin,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 14),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tampilan Teks Mushaf (Rasm Utsmani KFGQPC)',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        'Tampilkan Tanda Sifr (Bulatan Kecil Alif)',
                        style: TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Nonaktifkan agar lafadz seperti قَالُوا dan آمَنُوا tampil bersih tanpa simbol bulatan di belakang Alif.',
                        style: TextStyle(fontSize: 11.5, color: secondaryText),
                      ),
                      value: _showSifrMarks,
                      activeThumbColor: AppColors.accentSage,
                      onChanged: (val) {
                        HapticHelper.lightTap();
                        setState(() => _showSifrMarks = val);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Lokasi Online (GPS & Alamat Saat Ini)',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      settings.currentAddress,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.accentSage,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Koordinat: ${settings.latitude.toStringAsFixed(4)}, ${settings.longitude.toStringAsFixed(4)}',
                      style: TextStyle(fontSize: 11.5, color: secondaryText),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _updatingLocation ? null : _refreshGps,
                        icon: _updatingLocation
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.my_location_rounded, size: 17),
                        label: Text(_updatingLocation
                            ? 'Meminta Izin & Mendeteksi Lokasi...'
                            : 'Perbarui Lokasi Saat Ini (Online)'),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Tampilan Tema (Tersimpan Permanen)',
                      style:
                          TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_rounded, size: 16),
                            label: Text('Terang'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_rounded, size: 16),
                            label: Text('Gelap'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_rounded, size: 16),
                            label: Text('Ikuti HP'),
                          ),
                        ],
                        selected: {_selectedTheme},
                        onSelectionChanged: (sel) {
                          HapticHelper.lightTap();
                          setState(() => _selectedTheme = sel.first);
                        },
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 14),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'AI Coach API Key (Gemini Terbaru)',
                          style: TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        TextButton(
                          onPressed: () {
                            _apiKeyController.clear();
                          },
                          child: const Text('Hapus'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'API key tidak disertakan sebagai default. Masukkan key aktif Google AI Studio, Vertex AI, atau OpenAI. Jika ditolak, ganti key lalu tes koneksi; kosongkan key untuk mode lokal.',
                      style: TextStyle(fontSize: 12, color: secondaryText),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _apiKeyController,
                      obscureText: _obscureApiKey,
                      decoration: InputDecoration(
                        labelText: 'Gemini AI Studio / Vertex / OpenAI Key',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        suffixIcon: IconButton(
                          tooltip: _obscureApiKey ? 'Tampilkan' : 'Sembunyikan',
                          icon: Icon(
                            _obscureApiKey
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 19,
                          ),
                          onPressed: () =>
                              setState(() => _obscureApiKey = !_obscureApiKey),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: _testingAi ? null : _testAiConnection,
                        icon: _testingAi
                            ? const SizedBox(
                                width: 15,
                                height: 15,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.bolt_rounded, size: 18),
                        label: Text(_testingAi
                            ? 'Menguji & Mendeteksi Model Gemini...'
                            : 'Tes Koneksi AI Sekarang'),
                      ),
                    ),
                    if (_aiTestStatus != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (_aiTestOk == true
                                  ? AppColors.statusMutqin
                                  : AppColors.statusCritical)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _aiTestStatus!,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: _aiTestOk == true
                                ? AppColors.statusMutqin
                                : AppColors.statusCritical,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              const SizedBox(height: 14),

              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.asset(
                            'assets/images/app_logo.png',
                            width: 28,
                            height: 28,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.verified_rounded,
                                    size: 20, color: AppColors.accentSage),
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Murojaah Tracker • Lisensi Mushaf (KFGQPC)',
                            style: TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Teks Rasm Utsmani dan font KFGQPC Uthmanic Script HAFS bersumber dari '
                      'King Fahd Glorious Quran Printing Complex (KFGQPC), Madinah Al-Munawwarah, '
                      'digunakan secara utuh sesuai ketentuan lisensi non-komersial KFGQPC EULA.',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: secondaryText,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.accentSage,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                onPressed: _save,
                icon: const Icon(Icons.check_circle_rounded),
                label: const Text(
                  'Simpan Pengaturan',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
