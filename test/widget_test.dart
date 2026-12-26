import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:murojaah_tracker/core/constants/app_constants.dart';
import 'package:murojaah_tracker/core/utils/prayer_time_calculator.dart';
import 'package:murojaah_tracker/features/dashboard/dashboard_screen.dart';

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

  testWidgets('compact dashboard navigation stays readable and tappable',
      (tester) async {
    var tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 68,
              child: Row(
                children: [
                  DashboardNavItem(
                    icon: Icons.blur_on_rounded,
                    label: "Muroja'ah",
                    selected: true,
                    onTap: () => tapped = true,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text("Muroja'ah"), findsOneWidget);
    expect(find.byType(Column), findsOneWidget);
    expect(
      tester.getSize(find.byType(DashboardNavItem)).height,
      greaterThanOrEqualTo(48),
    );

    final semantics = tester.ensureSemantics();
    final navNode = tester.getSemantics(find.bySemanticsLabel("Muroja'ah"));
    final navFlags = navNode.getSemanticsData().flagsCollection;
    expect(navFlags.isButton, isTrue);
    expect(navFlags.isSelected, Tristate.isTrue);
    semantics.dispose();

    await tester.tap(find.text("Muroja'ah"));
    expect(tapped, isTrue);
  });
}
