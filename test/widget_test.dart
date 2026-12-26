import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:murojaah_tracker/core/constants/app_constants.dart';
import 'package:murojaah_tracker/core/theme/app_theme.dart';
import 'package:murojaah_tracker/core/utils/prayer_time_calculator.dart';
import 'package:murojaah_tracker/data/models/mushaf_page.dart';
import 'package:murojaah_tracker/data/models/user_settings.dart';
import 'package:murojaah_tracker/features/dashboard/dashboard_screen.dart';

void main() {
  test('Gemini API key is opt-in and not bundled', () {
    expect(const UserSettings().aiApiKey, isEmpty);
  });

  test('Mushaf verse translation supports old cache payloads', () {
    const verse = MushafVerseAudio(
      ayah: 1,
      surah: 1,
      arabic: 'بِسْمِ اللَّهِ',
      translation: 'Dengan nama Allah.',
      audioUrl: '',
    );
    expect(
      MushafVerseAudio.fromJson(verse.toJson()).translation,
      'Dengan nama Allah.',
    );

    final oldPayload = Map<String, dynamic>.from(verse.toJson())
      ..remove('translation');
    expect(
      MushafVerseAudio.fromJson(oldPayload).translation,
      isEmpty,
    );
  });

  test('Mushaf constants & coordinate prayer calculator sanity check', () {
    expect(AppConstants.totalMushafPages, 604);
    expect(AppConstants.juzForPage(1), 1);
    expect(AppConstants.juzForPage(604), 30);

    final schedule = PrayerTimeCalculator.calculateFromCoordinates(
      latitude: -3.4422,
      longitude: 114.8325,
      addressLabel: 'Banjarbaru, Kalimantan Selatan',
      date: DateTime(2026, 12, 13),
    );
    expect(schedule.fajr.isBefore(schedule.dhuhr), isTrue);
    expect(schedule.dhuhr.isBefore(schedule.asr), isTrue);
    expect(schedule.asr.isBefore(schedule.maghrib), isTrue);
    expect(schedule.maghrib.isBefore(schedule.isha), isTrue);
  });

  testWidgets('dashboard navigation fits a phone and dispatches tab selection',
      (tester) async {
    var selectedIndex = 0;
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          bottomNavigationBar: DashboardNavigationBar(
            selectedIndex: 0,
            onDestinationSelected: (index) => selectedIndex = index,
          ),
          body: const SizedBox.expand(),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Hafalan'), findsOneWidget);
    expect(find.text('Audio'), findsOneWidget);
    expect(find.text("Muroja'ah"), findsOneWidget);
    expect(tester.getSize(find.byType(DashboardNavigationBar)).width, 320);
    expect(tester.getSize(find.byType(NavigationBar)).width, lessThan(320));

    await tester.tap(find.text('Audio'));
    expect(selectedIndex, 2);
    expect(tester.takeException(), isNull);
  });
}
