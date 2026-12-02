import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../app/theme.dart';
import '../models/daily_activity.dart';
import '../providers/activity_provider.dart';
import '../providers/settings_provider.dart';
import '../services/export_service.dart';
import '../services/step_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _ignoringBattery = false;
  bool _busyExport = false;

  @override
  void initState() {
    super.initState();
    _refreshBatteryStatus();
  }

  Future<void> _refreshBatteryStatus() async {
    final stepService = context.read<StepService>();
    final ignoring = await stepService.isIgnoringBatteryOptimizations();
    if (mounted) setState(() => _ignoringBattery = ignoring);
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final activity = context.watch<ActivityProvider>();
    final formatter = NumberFormat.decimalPattern();
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final bottomPadding = (bottomInset > 0 ? bottomInset + 4 : 12) + 84.0;

    return Theme(
      data: WalkTheme.dark().copyWith(
        scaffoldBackgroundColor: WalkColors.settingsDarkBg,
      ),
      child: ColoredBox(
        color: WalkColors.settingsDarkBg,
        child: SafeArea(
          bottom: false,
          child: ListView(
            physics: const BouncingScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, 12, 16, bottomPadding),
            children: [
              const Padding(
                padding: EdgeInsets.only(left: 4, bottom: 14),
                child: Text(
                  'Settings',
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.8,
                    color: Colors.white,
                  ),
                ),
              ),

              // 1. Daily Step Goal
              const _SettingsHeading('Daily Step Goal'),
              _DarkCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    Text(
                      formatter.format(settings.dailyGoal),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                        letterSpacing: -0.5,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                    const Spacer(),
                    _GoalStepperPill(
                      canDecrement: settings.dailyGoal > 500,
                      canIncrement: settings.dailyGoal < 50000,
                      onDecrement: () {
                        final next = (settings.dailyGoal - 500).clamp(500, 50000);
                        settings.setDailyGoal(next);
                      },
                      onIncrement: () {
                        final next = (settings.dailyGoal + 500).clamp(500, 50000);
                        settings.setDailyGoal(next);
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 22),

              // 2. Distance Units
              const _SettingsHeading('Distance Units'),
              _DarkCard(
                padding: const EdgeInsets.all(6),
                borderRadius: 24,
                child: Container(
                  decoration: BoxDecoration(
                    color: WalkColors.settingsDarkTrack,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    children: [
                      _UnitSegment(
                        label: 'Miles',
                        selected: settings.distanceUnit == DistanceUnit.miles,
                        onTap: () =>
                            settings.setDistanceUnit(DistanceUnit.miles),
                      ),
                      _UnitSegment(
                        label: 'Kilometers',
                        selected:
                            settings.distanceUnit == DistanceUnit.kilometers,
                        onTap: () =>
                            settings.setDistanceUnit(DistanceUnit.kilometers),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              // 3. Get Help
              const _SettingsHeading('Get Help'),
              _DarkCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _HelpRow(
                      title: 'Sensors & Background Tracking',
                      subtitle: activity.hasStepCounter
                          ? 'Hardware step counter active'
                          : 'Check sensor & battery permissions',
                      onTap: () => _showSensorsSheet(context, activity),
                    ),
                    const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: Color(0xFF333336),
                    ),
                    _HelpRow(
                      title: 'Export, Backup & Reset',
                      subtitle: 'CSV export, JSON backup/restore, or reset data',
                      onTap: () => _showDataToolsSheet(context),
                    ),
                    const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: Color(0xFF333336),
                    ),
                    _HelpRow(
                      title: 'Contact Support',
                      subtitle: 'iambhuvanesh.a@gmail.com',
                      onTap: () => _openSupport(context),
                    ),
                    const Divider(
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                      color: Color(0xFF333336),
                    ),
                    _HelpRow(
                      title: 'Privacy & About Walk++',
                      subtitle: '100% offline • Version 1.2.0',
                      onTap: () => _showAboutAndPrivacySheet(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSensorsSheet(BuildContext context, ActivityProvider activity) {
    final stepService = context.read<StepService>();
    final settings = context.read<SettingsProvider>();
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: WalkColors.settingsDarkCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final currentSettings = ctx.watch<SettingsProvider>();
          final currentActivity = ctx.watch<ActivityProvider>();
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Sensors & Background Tracking',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 14),
                _SheetStatusRow(
                  'Hardware Step Counter',
                  currentActivity.hasStepCounter ? 'Available' : 'Unavailable',
                  currentActivity.hasStepCounter,
                ),
                const SizedBox(height: 10),
                _SheetStatusRow(
                  'Barometer (Floors)',
                  currentActivity.hasBarometer ? 'Available' : 'Unavailable',
                  currentActivity.hasBarometer,
                ),
                const SizedBox(height: 10),
                _SheetStatusRow(
                  'Activity Permission',
                  currentActivity.hasActivityPermission
                      ? 'Granted'
                      : 'Not Granted',
                  currentActivity.hasActivityPermission,
                ),
                const Divider(height: 24, color: Color(0xFF333336)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Background Step Service',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Runs a low-power foreground health service for continuous counting.',
                    style: TextStyle(color: Color(0xFFAEAEB2), fontSize: 12.5),
                  ),
                  value: currentSettings.backgroundTrackingEnabled,
                  activeTrackColor: WalkColors.iosDarkGreen,
                  onChanged: (val) async {
                    if (val && !currentActivity.hasActivityPermission) {
                      final ok = await currentActivity.requestStepPermission();
                      if (!ok) return;
                    }
                    await settings.setBackgroundTrackingEnabled(val);
                    await currentActivity.refreshSensors();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Battery Optimization',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _ignoringBattery
                        ? 'Unrestricted background execution enabled'
                        : 'Exempt Walk++ for reliable background steps',
                    style:
                        const TextStyle(color: Color(0xFFAEAEB2), fontSize: 12.5),
                  ),
                  trailing: TextButton(
                    onPressed: () async {
                      await stepService.requestIgnoreBatteryOptimizations();
                      await Future<void>.delayed(
                        const Duration(milliseconds: 500),
                      );
                      await _refreshBatteryStatus();
                      if (ctx.mounted) setSheetState(() {});
                    },
                    child: Text(
                      _ignoringBattery ? 'Configured' : 'Manage',
                      style: const TextStyle(color: WalkColors.iosDarkGreen),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showDataToolsSheet(BuildContext context) {
    final exportService = context.read<ExportService>();
    final settings = context.read<SettingsProvider>();
    final activity = context.read<ActivityProvider>();

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: WalkColors.settingsDarkCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Export, Backup & Reset',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.table_chart_outlined,
                  color: WalkColors.iosDarkGreen),
              title: const Text('Export CSV', style: TextStyle(color: Colors.white)),
              onTap: _busyExport
                  ? null
                  : () async {
                      Navigator.of(ctx).pop();
                      setState(() => _busyExport = true);
                      try {
                        await exportService.exportCsv(
                          strideLengthCm: settings.strideLengthCm,
                          unit: settings.distanceUnit,
                        );
                      } finally {
                        if (mounted) setState(() => _busyExport = false);
                      }
                    },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading:
                  const Icon(Icons.backup_outlined, color: WalkColors.iosDarkGreen),
              title: const Text('Create JSON Backup',
                  style: TextStyle(color: Colors.white)),
              onTap: _busyExport
                  ? null
                  : () async {
                      Navigator.of(ctx).pop();
                      setState(() => _busyExport = true);
                      try {
                        await exportService
                            .createJsonBackup(settings.toBackupMap());
                      } finally {
                        if (mounted) setState(() => _busyExport = false);
                      }
                    },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading:
                  const Icon(Icons.restore_rounded, color: WalkColors.iosDarkGreen),
              title: const Text('Restore from Backup',
                  style: TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.of(ctx).pop();
                await _handleRestore(context, exportService, settings, activity);
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.delete_forever_rounded,
                  color: Color(0xFFFF453A)),
              title: const Text('Reset All Data',
                  style: TextStyle(color: Color(0xFFFF453A))),
              onTap: () async {
                Navigator.of(ctx).pop();
                await _confirmReset(context, activity);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openSupport(BuildContext context) async {
    const supportEmail = 'iambhuvanesh.a@gmail.com';
    final opened = await context.read<StepService>().openSupportEmail(
          email: supportEmail,
          subject: 'Walk++ Support',
        );
    if (!opened && context.mounted) {
      await Clipboard.setData(const ClipboardData(text: supportEmail));
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'No email app found. Support email copied: iambhuvanesh.a@gmail.com',
            ),
          ),
        );
      }
    }
  }

  void _showAboutAndPrivacySheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: WalkColors.settingsDarkCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Privacy & About Walk++',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Walk++ (v1.2.0)\n\n'
              '• All step counts and activity records stay locally on your Android device in SQLite.\n'
              '• No accounts, cloud servers, ads, or analytics SDKs are used.\n'
              '• Activity Recognition is used strictly to read your device\'s step sensor.',
              style: TextStyle(
                fontSize: 14,
                height: 1.45,
                color: Color(0xFFD1D1D6),
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                style: FilledButton.styleFrom(
                  backgroundColor: WalkColors.iosDarkGreen,
                  foregroundColor: Colors.black,
                ),
                child: const Text('Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleRestore(
    BuildContext context,
    ExportService exportService,
    SettingsProvider settings,
    ActivityProvider activity,
  ) async {
    try {
      final restoredSettings = await exportService.restoreFromJsonBackup();
      if (restoredSettings == null) return;
      await settings.restoreFromBackupMap(restoredSettings);
      await activity.reloadAfterRestore();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup restored successfully!')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Restore failed: $e')),
        );
      }
    }
  }

  Future<void> _confirmReset(
    BuildContext context,
    ActivityProvider activity,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset All Data?'),
        content: const Text(
          'This permanently deletes all recorded steps and settings on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: WalkColors.orange),
            child: const Text('Reset Everything'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await activity.resetAllData();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All local data has been reset.')),
        );
      }
    }
  }
}

class _SettingsHeading extends StatelessWidget {
  final String text;
  const _SettingsHeading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 10, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w500,
          color: WalkColors.settingsDarkMuted,
        ),
      ),
    );
  }
}

class _DarkCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;

  const _DarkCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: WalkColors.settingsDarkCard,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.05),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _GoalStepperPill extends StatelessWidget {
  final bool canDecrement;
  final bool canIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _GoalStepperPill({
    required this.canDecrement,
    required this.canIncrement,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        width: 110,
        height: 40,
        child: Row(
          children: [
            Expanded(
              child: Material(
                color: canDecrement
                    ? const Color(0xFF556A58)
                    : const Color(0xFF3A3A3D),
                child: InkWell(
                  onTap: canDecrement ? onDecrement : null,
                  child: const Center(
                    child: Icon(
                      Icons.remove_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Material(
                color: canIncrement
                    ? WalkColors.iosDarkGreen
                    : const Color(0xFF3A3A3D),
                child: InkWell(
                  onTap: canIncrement ? onIncrement : null,
                  child: const Center(
                    child: Icon(
                      Icons.add_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnitSegment extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _UnitSegment({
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
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? WalkColors.iosDarkGreen : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 16,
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

class _HelpRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _HelpRow({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 13, 14, 13),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 13,
                      color: WalkColors.settingsDarkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: WalkColors.iosDarkGreen,
              size: 22,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetStatusRow extends StatelessWidget {
  final String label;
  final String value;
  final bool ok;

  const _SheetStatusRow(this.label, this.value, this.ok);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white, fontSize: 14.5),
        ),
        const Spacer(),
        Text(
          value,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
            color: ok ? WalkColors.iosDarkGreen : WalkColors.orange,
          ),
        ),
      ],
    );
  }
}
