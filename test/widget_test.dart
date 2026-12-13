import 'package:flutter_test/flutter_test.dart';
import 'package:murojaah_tracker/core/constants/app_constants.dart';
import 'package:murojaah_tracker/core/utils/prayer_time_calculator.dart';

void main() {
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
}
