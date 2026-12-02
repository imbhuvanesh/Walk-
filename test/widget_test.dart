import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:walk_pp/models/daily_activity.dart';
import 'package:walk_pp/services/export_service.dart';
import 'package:walk_pp/widgets/activity_chart.dart';
import 'package:walk_pp/widgets/bottom_navigation.dart';
import 'package:walk_pp/widgets/step_counter.dart';

void main() {
  group('DailyActivity & Historical Import', () {
    test('calculates miles and kilometers accurately from stride length', () {
      final act = DailyActivity(
        dateKey: '2026-12-02',
        steps: 10000,
        floors: 8,
        goal: 10000,
        updatedAt: DateTime(2026, 12, 2),
      );

      expect(act.distanceMeters(76.0), closeTo(7600.0, 0.01));
      expect(act.distanceInUnit(76.0, DistanceUnit.kilometers), closeTo(7.6, 0.01));
      expect(act.distanceInUnit(76.0, DistanceUnit.miles), closeTo(4.722, 0.01));
      expect(act.formattedDistance(76.0, DistanceUnit.kilometers), '7.6km');
      expect(act.formattedDistance(76.0, DistanceUnit.miles), '4.7mi');
      expect(act.goalAchieved, isTrue);
    });

    test('parses CSV walk history and deduplicates duplicate date rows', () {
      const csv = '''
Date,Steps,Floors,Goal
2026-11-28,4200,2,10000
2026-11-28,7500,5,10000
2026-11-29,11200,9,10000
''';
      final parsed = ExportService.parseWalkHistoryText(csv, defaultGoal: 10000);
      expect(parsed.length, 2);
      final day28 = parsed.firstWhere((e) => e.dateKey == '2026-11-28');
      expect(day28.steps, 7500);
      expect(day28.floors, 5);
    });
  });

  group('UI Widgets', () {
    testWidgets('StepCounter renders steps, distance, and floors', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: StepCounter(
              steps: 6029,
              floors: 10,
              strideLengthCm: 76.0,
              distanceUnit: DistanceUnit.miles,
              hasBarometer: true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));

      expect(find.text('6,029'), findsOneWidget);
      expect(find.text('2.8mi'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
    });

    testWidgets('ActivityChart enforces strictly last 7 days', (tester) async {
      final now = DateTime.now();
      final tenDays = List.generate(10, (i) {
        final d = now.subtract(Duration(days: 9 - i));
        return DailyActivity(
          dateKey: DailyActivity.formatDateKey(d),
          steps: 1000 + i * 500,
          floors: i,
          goal: 10000,
          updatedAt: d,
        );
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 360,
              child: ActivityChart(
                days: tenDays,
                dailyGoal: 10000,
                strideLengthCm: 76.0,
                distanceUnit: DistanceUnit.miles,
                hasBarometer: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));

      expect(find.text('1,000'), findsNothing);
      expect(find.text('1,500'), findsNothing);
      expect(find.text('2,000'), findsNothing);
      expect(find.text('2,500'), findsOneWidget);
      expect(find.text('5,500'), findsOneWidget);
    });

    testWidgets('WalkBottomNavigation switches between Steps and Settings',
        (tester) async {
      int selected = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              return Scaffold(
                body: Align(
                  alignment: Alignment.bottomCenter,
                  child: WalkBottomNavigation(
                    currentIndex: selected,
                    forceDarkStyle: selected == 1,
                    onTap: (i) => setState(() => selected = i),
                  ),
                ),
              );
            },
          ),
        ),
      );

      for (final label in ['Steps', 'Settings']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Routes'), findsNothing);

      await tester.tap(find.text('Settings'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(selected, 1);
    });
  });
}
