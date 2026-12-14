import 'dart:async';
import 'package:flutter/material.dart';
import 'app.dart';
import 'data/datasources/local_database.dart';
import 'data/repositories/cloud_backup_service.dart';
import 'data/repositories/mushaf_repository.dart';
import 'data/repositories/settings_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SettingsRepository.instance.init();
  await LocalDatabase.instance.init();
  await MushafRepository.instance.preloadSamplePages();
  unawaited(CloudBackupService.instance.initSilentSignIn());
  runApp(const MurojaahApp());
}
