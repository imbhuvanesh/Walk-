import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../app/theme.dart';
import '../models/daily_activity.dart';
import 'stairs_icon.dart';

/// Read-only 7-day activity bar chart matching the reference design.
class ActivityChart extends StatelessWidget {
  final List<DailyActivity> days;
  final int dailyGoal;
  final double strideLengthCm;
  final DistanceUnit distanceUnit;
  final bool hasBarometer;

  const ActivityChart({
    super.key,
    required this.days,
    required this.dailyGoal,
    required this.strideLengthCm,
    required this.distanceUnit,
    required this.hasBarometer,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (days.isEmpty) return const SizedBox.shrink();

    // Enforce strictly the last 7 days
    final sevenDays = days.length > 7 ? days.sublist(days.length - 7) : days;
    final todayKey = DailyActivity.formatDateKey(DateTime.now());

    final totalSteps = sevenDays.fold<int>(0, (sum, d) => sum + d.steps);
    final totalMeters = totalSteps * (strideLengthCm / 100.0);
    final totalDist = distanceUnit == DistanceUnit.miles
        ? totalMeters / 1609.344
        : totalMeters / 1000.0;
    final totalGoal = sevenDays.fold<int>(
      0,
      (sum, d) => sum + (d.goal > 0 ? d.goal : dailyGoal),
    );
    final goalPct =
        totalGoal > 0 ? ((totalSteps * 100.0) / totalGoal).round() : 0;
    final formatter = NumberFormat.decimalPattern();

    int maxSteps = dailyGoal;
    for (final d in sevenDays) {
      if (d.steps > maxSteps) maxSteps = d.steps;
    }
    maxSteps = math.max(maxSteps, 1000);
    final scaleMax = (maxSteps * 1.14).ceil();

    return LayoutBuilder(
      builder: (context, constraints) {
        const horizontalPadding = 12.0;
        const topLabelHeight = 20.0;
        const dayLabelHeight = 24.0;
        const summaryBracketHeight = 24.0;
        final availableHeight = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : 320.0;
        final barRegionHeight = math.max(
          140.0,
          availableHeight -
              topLabelHeight -
              dayLabelHeight -
              summaryBracketHeight -
              8.0,
        );
        final goalLineBottomOffset =
            (dailyGoal / scaleMax).clamp(0.0, 1.0) * barRegionHeight;

        return Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            Expanded(
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: horizontalPadding),
                child: Stack(
                  children: [
                    // Horizontal goal line across the bars
                    Positioned(
                      left: 2,
                      right: 2,
                      bottom: dayLabelHeight + goalLineBottomOffset,
                      child: Container(
                        height: 1.2,
                        color: WalkColors.green.withValues(alpha: 0.45),
                      ),
                    ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: sevenDays.map((activity) {
                        final isToday = activity.dateKey == todayKey;
                        final achieved =
                            activity.steps >= dailyGoal && dailyGoal > 0;
                        final barColor = activity.steps == 0
                            ? (isDark
                                ? const Color(0xFF2C2C32)
                                : const Color(0xFFE9E9EE))
                            : (achieved ? WalkColors.green : WalkColors.orange);
                        final textColor = activity.steps == 0
                            ? (isDark
                                ? WalkColors.darkSecondaryInk
                                : WalkColors.lightSecondaryInk)
                            : (achieved ? WalkColors.green : WalkColors.orange);

                        final rawRatio =
                            (activity.steps / scaleMax).clamp(0.0, 1.0);
                        final barHeight = activity.steps == 0
                            ? 6.0
                            : math.max(46.0, rawRatio * barRegionHeight);

                        final dayLabel = DateFormat('E').format(activity.date);
                        final distStr = activity.formattedDistance(
                          strideLengthCm,
                          distanceUnit,
                        );

                        return Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Align(
                                  alignment: Alignment.bottomCenter,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 2.0,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        SizedBox(
                                          height: topLabelHeight,
                                          child: Align(
                                            alignment: Alignment.bottomCenter,
                                            child: FittedBox(
                                              fit: BoxFit.scaleDown,
                                              child: Text(
                                                formatter
                                                    .format(activity.steps),
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w500,
                                                  color: textColor,
                                                  fontFeatures: const [
                                                    FontFeature
                                                        .tabularFigures()
                                                  ],
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        AnimatedContainer(
                                          duration:
                                              const Duration(milliseconds: 350),
                                          curve: Curves.easeOutCubic,
                                          height: barHeight,
                                          width: double.infinity,
                                          decoration: BoxDecoration(
                                            color: barColor,
                                            borderRadius:
                                                const BorderRadius.vertical(
                                              top: Radius.circular(10),
                                              bottom: Radius.circular(4),
                                            ),
                                          ),
                                          child: activity.steps > 0
                                              ? Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                    horizontal: 2,
                                                    vertical: 5,
                                                  ),
                                                  child: Column(
                                                    mainAxisAlignment:
                                                        MainAxisAlignment.end,
                                                    children: [
                                                      if (!achieved &&
                                                          barHeight >= 66)
                                                        const Padding(
                                                          padding:
                                                              EdgeInsets.only(
                                                                  bottom: 2),
                                                          child: Text(
                                                            'zZZ',
                                                            style: TextStyle(
                                                              fontSize: 8.5,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                              color:
                                                                  Colors.white,
                                                              letterSpacing:
                                                                  -0.3,
                                                            ),
                                                          ),
                                                        ),
                                                      if (barHeight >= 46 &&
                                                          (hasBarometer ||
                                                              activity.floors >
                                                                  0))
                                                        Row(
                                                          mainAxisAlignment:
                                                              MainAxisAlignment
                                                                  .center,
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            Text(
                                                              '${activity.floors}',
                                                              style:
                                                                  const TextStyle(
                                                                fontSize: 10.5,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                                color: Colors
                                                                    .white,
                                                                height: 1.0,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                                width: 2),
                                                            const StairsIcon(
                                                              color:
                                                                  Colors.white,
                                                              size: 9.5,
                                                            ),
                                                          ],
                                                        ),
                                                      if (barHeight >= 46) ...[
                                                        const SizedBox(
                                                            height: 1),
                                                        FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Text(
                                                            distStr,
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 10,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color:
                                                                  Colors.white,
                                                              height: 1.05,
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                )
                                              : null,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(
                                height: dayLabelHeight,
                                child: Center(
                                  child: Text(
                                    dayLabel,
                                    maxLines: 1,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: isToday
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isToday
                                          ? WalkColors.green
                                          : (isDark
                                              ? WalkColors.darkInk
                                              : WalkColors.lightInk),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ),
            // 7-day bracket summary line
            SizedBox(
              height: summaryBracketHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Container(
                        height: 8,
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: WalkColors.green.withValues(alpha: 0.65),
                              width: 1.2,
                            ),
                            bottom: BorderSide(
                              color: WalkColors.green.withValues(alpha: 0.65),
                              width: 1.2,
                            ),
                          ),
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(6),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        '${formatter.format(totalSteps)} · ${totalDist.toStringAsFixed(1)} ${distanceUnit.shortLabel} · $goalPct% of Goal',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: WalkColors.green,
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                    Expanded(
                      child: Container(
                        height: 8,
                        margin: const EdgeInsets.only(bottom: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            right: BorderSide(
                              color: WalkColors.green.withValues(alpha: 0.65),
                              width: 1.2,
                            ),
                            bottom: BorderSide(
                              color: WalkColors.green.withValues(alpha: 0.65),
                              width: 1.2,
                            ),
                          ),
                          borderRadius: const BorderRadius.only(
                            bottomRight: Radius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
