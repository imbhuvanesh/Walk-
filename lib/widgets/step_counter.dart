import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../app/theme.dart';
import '../models/daily_activity.dart';
import 'stairs_icon.dart';

class StepCounter extends StatelessWidget {
  final int steps;
  final int floors;
  final double strideLengthCm;
  final DistanceUnit distanceUnit;
  final bool hasBarometer;
  final VoidCallback? onFloorsTap;

  const StepCounter({
    super.key,
    required this.steps,
    required this.floors,
    required this.strideLengthCm,
    required this.distanceUnit,
    required this.hasBarometer,
    this.onFloorsTap,
  });

  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat.decimalPattern();
    final meters = steps * (strideLengthCm / 100.0);
    final distValue = distanceUnit == DistanceUnit.miles
        ? meters / 1609.344
        : meters / 1000.0;
    final distText = '${distValue.toStringAsFixed(1)}${distanceUnit.shortLabel}';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TweenAnimationBuilder<int>(
          tween: IntTween(begin: 0, end: steps),
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeOutCubic,
          builder: (context, animatedSteps, _) {
            return Text(
              formatter.format(animatedSteps),
              style: const TextStyle(
                fontSize: 66,
                fontWeight: FontWeight.w500,
                color: WalkColors.green,
                height: 0.98,
                letterSpacing: -1.8,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            );
          },
        ),
        const SizedBox(height: 2),
        Text(
          distText,
          style: const TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.w500,
            color: WalkColors.green,
            height: 1.12,
            letterSpacing: -0.3,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 1),
        GestureDetector(
          onTap: onFloorsTap,
          behavior: HitTestBehavior.opaque,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                hasBarometer ? '$floors' : '--',
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w500,
                  color: WalkColors.green,
                  height: 1.12,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 4),
              const StairsIcon(
                color: WalkColors.green,
                size: 16,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
