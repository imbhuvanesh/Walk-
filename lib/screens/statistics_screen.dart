import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../app/theme.dart';
import '../models/daily_activity.dart';
import '../providers/activity_provider.dart';
import '../providers/settings_provider.dart';
import '../services/export_service.dart';

enum _TrendsRange { week, month, year }

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen({super.key});

  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  final GlobalKey _trendsCaptureKey = GlobalKey();
  _TrendsRange _range = _TrendsRange.week;
  bool _importing = false;
  bool _sharing = false;

  Future<void> _shareTrendsScreenshot() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final exportService = context.read<ExportService>();
      await exportService.shareCapturedScreenshot(
        _trendsCaptureKey,
        filePrefix: 'walk_pp_trends',
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to share screenshot: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _importHistory(BuildContext context) async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final exportService = context.read<ExportService>();
      final settings = context.read<SettingsProvider>();
      final activity = context.read<ActivityProvider>();

      final parsed = await exportService.pickAndParseWalkHistory(
        defaultGoal: settings.dailyGoal,
      );
      if (parsed == null) return;

      final result = await activity.importHistoricalActivities(parsed);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported ${result.importedCount} new, merged ${result.mergedCount} existing (${result.skippedCount} unchanged).',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final activity = context.watch<ActivityProvider>();
    final settings = context.watch<SettingsProvider>();
    final formatter = NumberFormat.decimalPattern();
    final unitCode = settings.distanceUnit.shortLabel.toUpperCase();

    final periodData = _selectPeriodActivities(activity, _range);
    final periodTitle = switch (_range) {
      _TrendsRange.week => 'Last 7 Days',
      _TrendsRange.month => 'Last 30 Days',
      _TrendsRange.year => DateTime.now().year.toString(),
    };

    final totalSteps = periodData.fold<int>(0, (s, a) => s + a.steps);
    final avgSteps =
        periodData.isEmpty ? 0 : (totalSteps / periodData.length).round();

    final totalMeters = totalSteps * (settings.strideLengthCm / 100.0);
    final totalDist = settings.distanceUnit == DistanceUnit.miles
        ? totalMeters / 1609.344
        : totalMeters / 1000.0;
    final avgDist = periodData.isEmpty ? 0.0 : totalDist / periodData.length;

    final totalFloors = periodData.fold<int>(0, (s, a) => s + a.floors);
    final avgFloors =
        periodData.isEmpty ? 0 : (totalFloors / periodData.length).round();
    final showFloors = activity.hasBarometer || totalFloors > 0;

    final daysAboveGoal = periodData.where((a) => a.goalAchieved).length;
    final totalGoal = periodData.fold<int>(
      0,
      (s, a) => s + (a.goal > 0 ? a.goal : settings.dailyGoal),
    );
    final goalPct =
        totalGoal > 0 ? ((totalSteps * 100.0) / totalGoal).round() : 0;

    DailyActivity? bestDay;
    for (final a in periodData) {
      if (bestDay == null || a.steps > bestDay.steps) {
        bestDay = a;
      }
    }
    bestDay ??= activity.bestDayActivity;

    final bestDist = bestDay == null
        ? 0.0
        : bestDay.distanceInUnit(settings.strideLengthCm, settings.distanceUnit);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Theme(
        data: WalkTheme.dark().copyWith(
          scaffoldBackgroundColor: WalkColors.settingsDarkBg,
        ),
        child: Scaffold(
          backgroundColor: WalkColors.settingsDarkBg,
          body: SafeArea(
            child: ListView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                // Top Bar: X  Trends  Share
                Row(
                  children: [
                    _CircleActionBtn(
                      icon: const Icon(Icons.close_rounded,
                          color: Colors.white, size: 22),
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text(
                          'Trends',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.3,
                          ),
                        ),
                      ),
                    ),
                    _CircleActionBtn(
                      icon: _sharing
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(CupertinoIcons.share,
                              color: Colors.white, size: 20),
                      onTap: _sharing
                          ? () {}
                          : _shareTrendsScreenshot,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Segmented Week / Month / Year Control
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2E),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      _RangeTab(
                        label: 'Week',
                        selected: _range == _TrendsRange.week,
                        onTap: () => setState(() => _range = _TrendsRange.week),
                      ),
                      _RangeTab(
                        label: 'Month',
                        selected: _range == _TrendsRange.month,
                        onTap: () =>
                            setState(() => _range = _TrendsRange.month),
                      ),
                      _RangeTab(
                        label: 'Year',
                        selected: _range == _TrendsRange.year,
                        onTap: () => setState(() => _range = _TrendsRange.year),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 16),

                // Capturable Trends visuals + statistics section
                RepaintBoundary(
                  key: _trendsCaptureKey,
                  child: Container(
                    color: WalkColors.settingsDarkBg,
                    child: Column(
                      children: [
                        // Dark Green-Tinted Chart Card
                        _TrendsCard(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                          child: SizedBox(
                            height: 215,
                            child: _TrendsBarChart(
                              range: _range,
                              periodActivities: periodData,
                              allActivities: activity.allRecordedActivities,
                              dailyGoal: settings.dailyGoal,
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Summary Metrics Card matching reference layout
                        _TrendsCard(
                          padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                periodTitle,
                                style: const TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white,
                                  letterSpacing: -0.4,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MetricBlock(
                                      value: formatter.format(totalSteps),
                                      label: 'TOTAL STEPS',
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricBlock(
                                      value: formatter.format(avgSteps),
                                      label: 'AVERAGE STEPS',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MetricBlock(
                                      value: totalDist.toStringAsFixed(1),
                                      unitSuffix: unitCode,
                                      label: 'TOTAL DISTANCE',
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricBlock(
                                      value: avgDist.toStringAsFixed(1),
                                      unitSuffix: unitCode,
                                      label: 'AVERAGE DISTANCE',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MetricBlock(
                                      value: showFloors ? '$totalFloors' : '--',
                                      label: 'TOTAL FLOORS',
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricBlock(
                                      value: showFloors ? '$avgFloors' : '--',
                                      label: 'AVERAGE FLOORS',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MetricBlock(
                                      value: '$daysAboveGoal',
                                      unitSuffix:
                                          daysAboveGoal == 1 ? 'DAY' : 'DAYS',
                                      label: 'ABOVE GOAL',
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricBlock(
                                      value: '$goalPct',
                                      unitSuffix: '%',
                                      label: 'OF GOAL',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 14),

                        // Best Day Card
                        _TrendsCard(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                bestDay == null
                                    ? 'No Data Yet'
                                    : DateFormat('d MMMM yyyy')
                                        .format(bestDay.date),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                  letterSpacing: -0.3,
                                ),
                              ),
                              const SizedBox(height: 2),
                              const Text(
                                'BEST DAY',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: WalkColors.iosDarkGreen,
                                  letterSpacing: 0.4,
                                ),
                              ),
                              const SizedBox(height: 14),
                              Row(
                                children: [
                                  Expanded(
                                    child: _MetricBlock(
                                      value:
                                          formatter.format(bestDay?.steps ?? 0),
                                      label: 'STEPS',
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricBlock(
                                      value: bestDist.toStringAsFixed(1),
                                      unitSuffix: unitCode,
                                      label: 'DISTANCE',
                                    ),
                                  ),
                                  Expanded(
                                    child: _MetricBlock(
                                      value: showFloors
                                          ? '${bestDay?.floors ?? 0}'
                                          : '--',
                                      label: 'FLOORS',
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // Import Historical Data Button matching reference bottom
                Material(
                  color: WalkColors.settingsDarkCard,
                  borderRadius: BorderRadius.circular(20),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: _importing ? null : () => _importHistory(context),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.06),
                        ),
                      ),
                      child: Center(
                        child: _importing
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: WalkColors.iosDarkGreen,
                                ),
                              )
                            : const Text(
                                'Import Historical Data',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<DailyActivity> _selectPeriodActivities(
    ActivityProvider activity,
    _TrendsRange range,
  ) {
    switch (range) {
      case _TrendsRange.week:
        return activity.getActivitiesForLastDays(7);
      case _TrendsRange.month:
        return activity.getActivitiesForLastDays(30);
      case _TrendsRange.year:
        final year = DateTime.now().year;
        final recorded = activity.allRecordedActivities
            .where((a) => a.date.year == year)
            .toList();
        return recorded.isEmpty ? activity.getActivitiesForLastDays(7) : recorded;
    }
  }
}

class _TrendsBarChart extends StatelessWidget {
  final _TrendsRange range;
  final List<DailyActivity> periodActivities;
  final List<DailyActivity> allActivities;
  final int dailyGoal;

  const _TrendsBarChart({
    required this.range,
    required this.periodActivities,
    required this.allActivities,
    required this.dailyGoal,
  });

  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat.decimalPattern();

    if (range == _TrendsRange.year) {
      // Aggregate by year
      final byYear = <int, int>{};
      for (final a in allActivities) {
        byYear[a.date.year] = (byYear[a.date.year] ?? 0) + a.steps;
      }
      final currentYear = DateTime.now().year;
      byYear.putIfAbsent(currentYear, () => 0);
      final years = byYear.keys.toList()..sort();
      final maxSteps = math.max(
        1000,
        byYear.values.fold<int>(0, math.max),
      );

      return BarChart(
        BarChartData(
          maxY: maxSteps * 1.22,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(
            show: true,
            border: const Border(
              bottom: BorderSide(color: Color(0xFF7B8E7F), width: 1.4),
            ),
          ),
          titlesData: FlTitlesData(
            leftTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            topTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                getTitlesWidget: (v, _) {
                  final idx = v.toInt();
                  if (idx < 0 || idx >= years.length) return const SizedBox();
                  final total = byYear[years[idx]] ?? 0;
                  return Text(
                    _compactSteps(total),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: WalkColors.iosDarkGreen,
                    ),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 26,
                getTitlesWidget: (v, _) {
                  final idx = v.toInt();
                  if (idx < 0 || idx >= years.length) return const SizedBox();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      '${years[idx]}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipItem: (group, _, rod, _) => BarTooltipItem(
                '${years[group.x]}\n${formatter.format(rod.toY.round())} steps',
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          barGroups: List.generate(years.length, (i) {
            final steps = byYear[years[i]] ?? 0;
            return BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: steps.toDouble(),
                  width: years.length == 1 ? 52 : 32,
                  color: WalkColors.iosDarkGreen,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(8),
                  ),
                ),
              ],
            );
          }),
        ),
      );
    }

    int maxVal = dailyGoal;
    for (final d in periodActivities) {
      if (d.steps > maxVal) maxVal = d.steps;
    }
    maxVal = math.max(maxVal, 1000);

    return BarChart(
      BarChartData(
        maxY: maxVal * 1.22,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(
          show: true,
          border: const Border(
            bottom: BorderSide(color: Color(0xFF7B8E7F), width: 1.4),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            HorizontalLine(
              y: dailyGoal.toDouble(),
              color: WalkColors.iosDarkGreen.withValues(alpha: 0.45),
              strokeWidth: 1.1,
              dashArray: [5, 4],
            ),
          ],
        ),
        titlesData: FlTitlesData(
          leftTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: range == _TrendsRange.week,
              reservedSize: 20,
              getTitlesWidget: (v, _) {
                final idx = v.toInt();
                if (idx < 0 || idx >= periodActivities.length) {
                  return const SizedBox();
                }
                final s = periodActivities[idx].steps;
                if (s == 0) return const SizedBox();
                return Text(
                  _compactSteps(s),
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: s >= dailyGoal
                        ? WalkColors.iosDarkGreen
                        : WalkColors.orange,
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              getTitlesWidget: (v, _) {
                final idx = v.toInt();
                if (idx < 0 || idx >= periodActivities.length) {
                  return const SizedBox();
                }
                if (range == _TrendsRange.month &&
                    idx % 5 != 0 &&
                    idx != periodActivities.length - 1) {
                  return const SizedBox();
                }
                final label = range == _TrendsRange.week
                    ? DateFormat('E').format(periodActivities[idx].date)
                    : DateFormat('M/d').format(periodActivities[idx].date);
                return Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipItem: (group, _, rod, _) {
              final d = periodActivities[group.x];
              return BarTooltipItem(
                '${DateFormat('MMM d').format(d.date)}\n${formatter.format(d.steps)} steps',
                const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              );
            },
          ),
        ),
        barGroups: List.generate(periodActivities.length, (i) {
          final d = periodActivities[i];
          final achieved = d.steps >= dailyGoal && dailyGoal > 0;
          return BarChartGroupData(
            x: i,
            barRods: [
              BarChartRodData(
                toY: d.steps.toDouble(),
                width: range == _TrendsRange.week ? 26 : 6.5,
                color: d.steps == 0
                    ? const Color(0xFF334738)
                    : (achieved ? WalkColors.iosDarkGreen : WalkColors.orange),
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(range == _TrendsRange.week ? 7 : 3),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  String _compactSteps(int steps) {
    if (steps >= 1000000) {
      return '${(steps / 1000000).toStringAsFixed(1)}M';
    }
    if (steps >= 10000) {
      return '${(steps / 1000).round()}K';
    }
    if (steps >= 1000) {
      return '${(steps / 1000).toStringAsFixed(1)}K';
    }
    return '$steps';
  }
}

class _CircleActionBtn extends StatelessWidget {
  final Widget icon;
  final VoidCallback onTap;

  const _CircleActionBtn({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF28282A),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.12),
            ),
          ),
          child: Center(child: icon),
        ),
      ),
    );
  }
}

class _RangeTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RangeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? WalkColors.iosDarkGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrendsCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const _TrendsCard({required this.child, required this.padding});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: WalkColors.trendsDarkCard,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.05),
        ),
      ),
      child: child,
    );
  }
}

class _MetricBlock extends StatelessWidget {
  final String value;
  final String? unitSuffix;
  final String label;

  const _MetricBlock({
    required this.value,
    this.unitSuffix,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: -0.3,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
              if (unitSuffix != null)
                TextSpan(
                  text: ' $unitSuffix',
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: WalkColors.iosDarkGreen,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: Color(0xFFA5B5A9),
            letterSpacing: 0.4,
          ),
        ),
      ],
    );
  }
}
