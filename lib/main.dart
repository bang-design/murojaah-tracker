import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'app.dart';
import 'data/datasources/local_database.dart';
import 'data/repositories/mushaf_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Kunci orientasi portrait agar grid 15 baris mushaf tetap proporsional di HP
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);

  // Inisialisasi database SQLite offline & data sampel 15 baris
  await LocalDatabase.instance.init();
  await MushafRepository.instance.preloadSamplePages();

  runApp(const MurojaahApp());
}
