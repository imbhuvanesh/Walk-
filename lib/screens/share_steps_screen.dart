import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../app/theme.dart';
import '../models/daily_activity.dart';
import '../providers/activity_provider.dart';
import '../providers/settings_provider.dart';
import '../services/export_service.dart';
import '../widgets/stairs_icon.dart';

class ShareStepsScreen extends StatefulWidget {
  const ShareStepsScreen({super.key});

  @override
  State<ShareStepsScreen> createState() => _ShareStepsScreenState();
}

class _ShareStepsScreenState extends State<ShareStepsScreen> {
  final PageController _pageController = PageController();
  final List<GlobalKey> _cardKeys = [
    GlobalKey(),
    GlobalKey(),
    GlobalKey(),
  ];
  int _pageIndex = 0;
  bool _sharing = false;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _shareCurrentCard() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      // Wait for current frame to be cleanly painted before capture
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final exportService = context.read<ExportService>();
      await exportService.shareCapturedScreenshot(
        _cardKeys[_pageIndex],
        filePrefix: 'walk_pp_share',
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

  @override
  Widget build(BuildContext context) {
    final activity = context.watch<ActivityProvider>();
    final settings = context.watch<SettingsProvider>();
    final today = activity.todayActivity;
    final sevenDays = activity.getActivitiesForLastDays(7);
    final streak = activity.currentStreak;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: WalkColors.settingsDarkBg,
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(
              children: [
                // Top Bar: Close (X) + Share Steps
                Row(
                  children: [
                    Material(
                      color: const Color(0xFF2C2C2E),
                      shape: const CircleBorder(),
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.14),
                            ),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 22,
                          ),
                        ),
                      ),
                    ),
                    const Expanded(
                      child: Center(
                        child: Text(
                          'Share Steps',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),

                const SizedBox(height: 16),

                // Swipeable Share Card Preview (wrapped in RepaintBoundary per style)
                Expanded(
                  child: PageView(
                    controller: _pageController,
                    onPageChanged: (i) => setState(() => _pageIndex = i),
                    children: [
                      // Page 1: Exact white + soft mint reference card
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: RepaintBoundary(
                            key: _cardKeys[0],
                            child: _ShareCardContent(
                              today: today,
                              sevenDays: sevenDays,
                              streak: streak,
                              dailyGoal: settings.dailyGoal,
                              strideLengthCm: settings.strideLengthCm,
                              distanceUnit: settings.distanceUnit,
                              hasBarometer: activity.hasBarometer,
                              darkCard: false,
                              compactTodayOnly: false,
                            ),
                          ),
                        ),
                      ),
                      // Page 2: Dark card variant
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: RepaintBoundary(
                            key: _cardKeys[1],
                            child: _ShareCardContent(
                              today: today,
                              sevenDays: sevenDays,
                              streak: streak,
                              dailyGoal: settings.dailyGoal,
                              strideLengthCm: settings.strideLengthCm,
                              distanceUnit: settings.distanceUnit,
                              hasBarometer: activity.hasBarometer,
                              darkCard: true,
                              compactTodayOnly: false,
                            ),
                          ),
                        ),
                      ),
                      // Page 3: Today Spotlight variant
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: RepaintBoundary(
                            key: _cardKeys[2],
                            child: _ShareCardContent(
                              today: today,
                              sevenDays: sevenDays,
                              streak: streak,
                              dailyGoal: settings.dailyGoal,
                              strideLengthCm: settings.strideLengthCm,
                              distanceUnit: settings.distanceUnit,
                              hasBarometer: activity.hasBarometer,
                              darkCard: false,
                              compactTodayOnly: true,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 3-dot pill indicator matching reference
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2C2E),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(3, (i) {
                      final active = i == _pageIndex;
                      return Container(
                        width: 7,
                        height: 7,
                        margin: EdgeInsets.only(right: i < 2 ? 7 : 0),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active
                              ? Colors.white
                              : Colors.white.withValues(alpha: 0.32),
                        ),
                      );
                    }),
                  ),
                ),

                const SizedBox(height: 16),

                // Full-width green Share button
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton(
                    onPressed: _sharing ? null : _shareCurrentCard,
                    style: FilledButton.styleFrom(
                      backgroundColor: WalkColors.green,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                    child: _sharing
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Share',
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w500,
                              letterSpacing: -0.2,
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
}

class _ShareCardContent extends StatelessWidget {
  final DailyActivity today;
  final List<DailyActivity> sevenDays;
  final int streak;
  final int dailyGoal;
  final double strideLengthCm;
  final DistanceUnit distanceUnit;
  final bool hasBarometer;
  final bool darkCard;
  final bool compactTodayOnly;

  const _ShareCardContent({
    required this.today,
    required this.sevenDays,
    required this.streak,
    required this.dailyGoal,
    required this.strideLengthCm,
    required this.distanceUnit,
    required this.hasBarometer,
    required this.darkCard,
    required this.compactTodayOnly,
  });

  @override
  Widget build(BuildContext context) {
    final formatter = NumberFormat.decimalPattern();
    final nowDate = today.date;
    final weekday = DateFormat('EEEE').format(nowDate).toUpperCase();
    final dateStr = DateFormat('d MMM yyyy').format(nowDate).toUpperCase();
    final unitUpper = distanceUnit.shortLabel.toUpperCase();
    final distVal = today.distanceInUnit(strideLengthCm, distanceUnit);
    final streakLabel = streak == 1 ? '1 day' : '$streak days';

    final cardBg = darkCard ? const Color(0xFF151517) : Colors.white;
    final stripBg =
        darkCard ? const Color(0xFF1A2C1F) : const Color(0xFFEAF8EE);
    final primaryText = darkCard ? Colors.white : const Color(0xFF111113);
    final secondaryText = const Color(0xFF8E8E93);
    final showFloors = hasBarometer || today.floors > 0;

    int maxSteps = dailyGoal;
    for (final d in sevenDays) {
      if (d.steps > maxSteps) maxSteps = d.steps;
    }
    maxSteps = math.max(maxSteps, 1000);
    final scaleMax = (maxSteps * 1.15).ceil();

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: double.infinity,
        color: cardBg,
        child: Column(
          mainAxisSize: MainAxisSize.max,
          children: [
            // Top Mint Date Header Strip
            Container(
              width: double.infinity,
              color: stripBg,
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    weekday,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: WalkColors.green,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    dateStr,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: secondaryText,
                      letterSpacing: 0.4,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 14),

            // Big Step Count
            Text(
              formatter.format(today.steps),
              style: TextStyle(
                fontSize: compactTodayOnly ? 60 : 50,
                fontWeight: FontWeight.w600,
                color: primaryText,
                height: 1.0,
                letterSpacing: -1.5,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),

            const SizedBox(height: 6),

            // Distance • Floors row
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${distVal.toStringAsFixed(1)} $unitUpper',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w500,
                    color: secondaryText,
                  ),
                ),
                Text(
                  ' • ',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w500,
                    color: secondaryText,
                  ),
                ),
                Text(
                  showFloors ? '${today.floors}' : '--',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w500,
                    color: secondaryText,
                  ),
                ),
                const SizedBox(width: 4),
                StairsIcon(
                  color: secondaryText,
                  size: 16,
                ),
              ],
            ),

            const SizedBox(height: 10),

            if (compactTodayOnly) ...[
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: dailyGoal > 0
                            ? (today.steps / dailyGoal).clamp(0.0, 1.0)
                            : 0.0,
                        minHeight: 14,
                        backgroundColor: darkCard
                            ? const Color(0xFF2C2C30)
                            : const Color(0xFFE9E9EE),
                        valueColor: const AlwaysStoppedAnimation<Color>(
                          WalkColors.green,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${dailyGoal > 0 ? ((today.steps * 100.0) / dailyGoal).round() : 0}% of ${formatter.format(dailyGoal)} daily goal • $streakLabel streak',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: WalkColors.green,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
            ] else ...[
              // Streak bracket matching reference
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 8,
                        margin: const EdgeInsets.only(top: 4),
                        decoration: BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: WalkColors.green.withValues(alpha: 0.65),
                              width: 1.2,
                            ),
                            top: BorderSide(
                              color: WalkColors.green.withValues(alpha: 0.65),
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
                          fontSize: 13.5,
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
                              color: WalkColors.green.withValues(alpha: 0.65),
                              width: 1.2,
                            ),
                            top: BorderSide(
                              color: WalkColors.green.withValues(alpha: 0.65),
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

              const SizedBox(height: 6),

              // 7-day bar chart inside share card
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    const topLabelH = 18.0;
                    const bottomLabelH = 34.0;
                    final barMaxH = math.max(
                      80.0,
                      constraints.maxHeight - topLabelH - bottomLabelH - 8.0,
                    );

                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: sevenDays.map((d) {
                          final achieved = d.steps >= dailyGoal && dailyGoal > 0;
                          final barColor = d.steps == 0
                              ? (darkCard
                                  ? const Color(0xFF2C2C30)
                                  : const Color(0xFFE9E9EE))
                              : (achieved ? WalkColors.green : WalkColors.orange);
                          final barH = d.steps == 0
                              ? 5.0
                              : math.max(36.0, (d.steps / scaleMax) * barMaxH);
                          final dayWord =
                              DateFormat('E').format(d.date).toUpperCase();
                          final dayNum = DateFormat('d').format(d.date);
                          final distLabel =
                              d.formattedDistance(strideLengthCm, distanceUnit);
                          final showBarFloors = hasBarometer || d.floors > 0;

                          return Expanded(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 2),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            height: topLabelH,
                                            child: Align(
                                              alignment: Alignment.bottomCenter,
                                              child: FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                  formatter.format(d.steps),
                                                  style: TextStyle(
                                                    fontSize: 10.5,
                                                    fontWeight: FontWeight.w500,
                                                    color: primaryText,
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
                                          Container(
                                            height: barH,
                                            width: double.infinity,
                                            decoration: BoxDecoration(
                                              color: barColor,
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                top: Radius.circular(7),
                                                bottom: Radius.circular(3),
                                              ),
                                            ),
                                            child: d.steps > 0 && barH >= 36
                                                ? Padding(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 1.5,
                                                      vertical: 4,
                                                    ),
                                                    child: Column(
                                                      mainAxisAlignment:
                                                          MainAxisAlignment.end,
                                                      children: [
                                                        if (showBarFloors &&
                                                            barH >= 42)
                                                          Row(
                                                            mainAxisAlignment:
                                                                MainAxisAlignment
                                                                    .center,
                                                            mainAxisSize:
                                                                MainAxisSize
                                                                    .min,
                                                            children: [
                                                              Text(
                                                                '${d.floors}',
                                                                style:
                                                                    const TextStyle(
                                                                  fontSize: 9.5,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .w700,
                                                                  color: Colors
                                                                      .white,
                                                                  height: 1.0,
                                                                ),
                                                              ),
                                                              const SizedBox(
                                                                  width: 1.5),
                                                              const StairsIcon(
                                                                color: Colors
                                                                    .white,
                                                                size: 8.5,
                                                              ),
                                                            ],
                                                          ),
                                                        const SizedBox(height: 1),
                                                        FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Text(
                                                            distLabel,
                                                            style:
                                                                const TextStyle(
                                                              fontSize: 9,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w600,
                                                              color: Colors
                                                                  .white,
                                                              height: 1.0,
                                                            ),
                                                          ),
                                                        ),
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
                                  height: bottomLabelH,
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        dayWord,
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color: primaryText,
                                          height: 1.1,
                                        ),
                                      ),
                                      Text(
                                        dayNum,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w500,
                                          color: secondaryText,
                                          height: 1.1,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    );
                  },
                ),
              ),
            ],

            // Bottom Mint Footer Strip: "Walked with Walk++"
            Container(
              width: double.infinity,
              color: stripBg,
              padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: WalkColors.green,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Icon(
                      Icons.directions_walk_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Walked with Walk++',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: WalkColors.green,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
