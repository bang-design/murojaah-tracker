import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'data/models/user_settings.dart';
import 'data/repositories/settings_repository.dart';
import 'features/dashboard/dashboard_screen.dart';

class MurojaahApp extends StatelessWidget {
  const MurojaahApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<UserSettings>(
      valueListenable: SettingsRepository.instance.notifier,
      builder: (context, settings, _) {
        return MaterialApp(
          title: AppConstants.appName,
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: settings.themeMode,
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [
            Locale('id', 'ID'),
            Locale('ar', 'SA'),
          ],
          home: const DashboardScreen(),
        );
      },
    );
  }
}
