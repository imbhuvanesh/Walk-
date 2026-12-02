import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../app/theme.dart';
import '../providers/activity_provider.dart';
import '../providers/settings_provider.dart';
import '../widgets/activity_chart.dart';
import '../widgets/glass_container.dart';
import '../widgets/step_counter.dart';
import 'share_steps_screen.dart';
import 'statistics_screen.dart';

class StepsScreen extends StatelessWidget {
  const StepsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final activity = context.watch<ActivityProvider>();
    final settings = context.watch<SettingsProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final navClearance = (bottomInset > 0 ? bottomInset + 4 : 12) + 68.0;

    final today = activity.todayActivity;
    // Strictly last 7 days only
    final sevenDays = activity.getActivitiesForLastDays(7);
    final streak = activity.currentStreak;
    final streakLabel = streak == 1 ? '1 day' : '$streak days';

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: navClearance),
        child: Column(
          children: [
            // Clean read-only header + Trends link
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 16, 2),
              child: Row(
                children: [
                  Text(
                    'Walk++',
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.7,
                      color: isDark ? WalkColors.darkInk : WalkColors.lightInk,
                    ),
                  ),
                  const Spacer(),
                  GlassIconButton(
                    size: 40,
                    tooltip: 'Share Steps',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ShareStepsScreen(),
                        ),
                      );
                    },
                    icon: Icon(
                      CupertinoIcons.share,
                      size: 19,
                      color: isDark ? WalkColors.darkInk : WalkColors.lightInk,
                    ),
                  ),
                  const SizedBox(width: 8),
                  GlassIconButton(
                    size: 40,
                    tooltip: 'Trends & Statistics',
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const StatisticsScreen(),
                        ),
                      );
                    },
                    icon: _StatsBoxIcon(
                      color: isDark ? WalkColors.darkInk : WalkColors.lightInk,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 4),

            // Read-only Main Step Counter
            StepCounter(
              steps: today.steps,
              floors: today.floors,
              strideLengthCm: settings.strideLengthCm,
              distanceUnit: settings.distanceUnit,
              hasBarometer: activity.hasBarometer,
            ),

            const SizedBox(height: 10),

            // Top streak bracket
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Container(
                      height: 8,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(
                            color: WalkColors.green.withValues(alpha: 0.6),
                            width: 1.2,
                          ),
                          top: BorderSide(
                            color: WalkColors.green.withValues(alpha: 0.6),
                            width: 1.2,
                          ),
                        ),
                        borderRadius: const BorderRadius.only(
                          topLeft: Radius.circular(6),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(
                      streakLabel,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: WalkColors.green,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 8,
                      margin: const EdgeInsets.only(top: 4),
                      decoration: BoxDecoration(
                        border: Border(
                          right: BorderSide(
                            color: WalkColors.green.withValues(alpha: 0.6),
                            width: 1.2,
                          ),
                          top: BorderSide(
                            color: WalkColors.green.withValues(alpha: 0.6),
                            width: 1.2,
                          ),
                        ),
                        borderRadius: const BorderRadius.only(
                          topRight: Radius.circular(6),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            if (!activity.hasActivityPermission)
              _PermissionBanner(
                onAllow: () async {
                  final granted = await activity.requestStepPermission();
                  if (!granted && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text(
                            'Activity recognition permission is needed to count steps.'),
                        action: SnackBarAction(
                          label: 'Settings',
                          onPressed: openAppSettings,
                        ),
                      ),
                    );
                  }
                },
              )
            else if (!activity.hasAnyStepSensor)
              const _SensorUnavailableBanner(),

            // Read-only 7-day Activity Chart
            Expanded(
              child: ActivityChart(
                days: sevenDays,
                dailyGoal: settings.dailyGoal,
                strideLengthCm: settings.strideLengthCm,
                distanceUnit: settings.distanceUnit,
                hasBarometer: activity.hasBarometer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatsBoxIcon extends StatelessWidget {
  final Color color;
  const _StatsBoxIcon({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 21,
      height: 18,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color, width: 1.5),
      ),
      child: Icon(
        Icons.show_chart_rounded,
        size: 14,
        color: color,
      ),
    );
  }
}

class _PermissionBanner extends StatelessWidget {
  final VoidCallback onAllow;
  const _PermissionBanner({required this.onAllow});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassContainer(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: WalkColors.greenSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.directions_walk_rounded,
              color: WalkColors.green,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Allow physical activity access to track steps.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: isDark ? WalkColors.darkInk : WalkColors.lightInk,
              ),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onAllow,
            style: FilledButton.styleFrom(
              backgroundColor: WalkColors.green,
              foregroundColor: Colors.white,
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Allow', style: TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _SensorUnavailableBanner extends StatelessWidget {
  const _SensorUnavailableBanner();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GlassContainer(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 2),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.sensors_off_rounded,
              color: WalkColors.orange, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'No hardware step counter detected on this device.',
              style: TextStyle(
                fontSize: 12,
                color: isDark
                    ? WalkColors.darkSecondaryInk
                    : WalkColors.lightSecondaryInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
