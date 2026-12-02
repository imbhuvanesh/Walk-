import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../app/theme.dart';
import '../providers/activity_provider.dart';
import '../services/notification_service.dart';

class _PermissionStepSpec {
  final IconData icon;
  final String title;
  final String subtitle;
  final String whyRequired;

  const _PermissionStepSpec({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.whyRequired,
  });
}

class PermissionOnboardingScreen extends StatefulWidget {
  final VoidCallback onCompleted;

  const PermissionOnboardingScreen({
    super.key,
    required this.onCompleted,
  });

  @override
  State<PermissionOnboardingScreen> createState() =>
      _PermissionOnboardingScreenState();
}

class _PermissionOnboardingScreenState extends State<PermissionOnboardingScreen>
    with WidgetsBindingObserver {
  static const List<_PermissionStepSpec> _steps = [
    _PermissionStepSpec(
      icon: Icons.directions_walk_rounded,
      title: 'Physical Activity',
      subtitle: 'Step Counter Access',
      whyRequired:
          'Walk++ uses your device\'s built-in hardware step sensor to count daily steps accurately and offline with minimal battery impact.',
    ),
    _PermissionStepSpec(
      icon: Icons.notifications_active_rounded,
      title: 'Notifications',
      subtitle: 'Goals & Background Tracking',
      whyRequired:
          'Allows Walk++ to celebrate when you hit your daily step goal, deliver optional reminders, and keep background step counting active.',
    ),
  ];

  int _stepIndex = 0;
  bool _busy = false;
  bool _permanentlyDenied = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _skipAlreadyGrantedSteps();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _recheckCurrentStepOnResume();
    }
  }

  Future<bool> _isStepGranted(int index) async {
    switch (index) {
      case 0:
        return (await Permission.activityRecognition.status).isGranted;
      case 1:
        return (await Permission.notification.status).isGranted;
      default:
        return true;
    }
  }

  Future<void> _skipAlreadyGrantedSteps() async {
    int idx = 0;
    while (idx < _steps.length && await _isStepGranted(idx)) {
      idx++;
    }
    if (!mounted) return;
    if (idx >= _steps.length) {
      widget.onCompleted();
    } else {
      setState(() => _stepIndex = idx);
    }
  }

  Future<void> _recheckCurrentStepOnResume() async {
    if (!mounted || _busy) return;
    if (await _isStepGranted(_stepIndex)) {
      if (_stepIndex == 0 && mounted) {
        await context.read<ActivityProvider>().refreshSensors();
      }
      _advance();
    }
  }

  Future<void> _requestCurrentPermission() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      bool granted = false;
      bool permDenied = false;

      switch (_stepIndex) {
        case 0:
          final activity = context.read<ActivityProvider>();
          granted = await activity.requestStepPermission();
          permDenied =
              (await Permission.activityRecognition.status).isPermanentlyDenied;
          break;
        case 1:
          final notif = context.read<NotificationService>();
          granted = await notif.requestPermission();
          permDenied =
              (await Permission.notification.status).isPermanentlyDenied;
          break;
      }

      if (!mounted) return;
      if (granted) {
        _permanentlyDenied = false;
        _advance();
      } else {
        setState(() => _permanentlyDenied = permDenied);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _advance() async {
    int next = _stepIndex + 1;
    while (next < _steps.length && await _isStepGranted(next)) {
      next++;
    }
    if (!mounted) return;
    if (next >= _steps.length) {
      widget.onCompleted();
    } else {
      setState(() {
        _stepIndex = next;
        _permanentlyDenied = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final spec = _steps[_stepIndex];
    final bg = isDark ? WalkColors.darkBackground : Colors.white;
    final ink = isDark ? WalkColors.darkInk : WalkColors.lightInk;
    final secondaryInk =
        isDark ? WalkColors.darkSecondaryInk : WalkColors.lightSecondaryInk;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          child: Column(
            children: [
              Row(
                children: [
                  const Text(
                    'Walk++',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: WalkColors.green,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'Permission ${_stepIndex + 1} of ${_steps.length}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: secondaryInk,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: List.generate(_steps.length, (i) {
                  final active = i <= _stepIndex;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      height: 4,
                      margin:
                          EdgeInsets.only(right: i < _steps.length - 1 ? 6 : 0),
                      decoration: BoxDecoration(
                        color: active
                            ? WalkColors.green
                            : (isDark
                                ? const Color(0xFF2C2C32)
                                : const Color(0xFFE5E5EA)),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
              const Spacer(),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                child: Column(
                  key: ValueKey(_stepIndex),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 88,
                      height: 88,
                      decoration: BoxDecoration(
                        color: WalkColors.greenSoft,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Icon(
                        spec.icon,
                        color: WalkColors.green,
                        size: 42,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      spec.title,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.6,
                        color: ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      spec.subtitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: WalkColors.green,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark
                            ? WalkColors.darkSurface
                            : WalkColors.lightSurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isDark
                              ? WalkColors.darkBorder
                              : WalkColors.lightBorder,
                        ),
                      ),
                      child: Text(
                        spec.whyRequired,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.45,
                          color: ink,
                        ),
                      ),
                    ),
                    if (_permanentlyDenied) ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Permission was previously denied. Open Android Settings to enable it.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: WalkColors.orange,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy
                      ? null
                      : (_permanentlyDenied
                          ? openAppSettings
                          : _requestCurrentPermission),
                  style: FilledButton.styleFrom(
                    backgroundColor: WalkColors.green,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                  ),
                  child: _busy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          _permanentlyDenied
                              ? 'Open App Settings'
                              : 'Allow ${spec.title}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 10),
              TextButton(
                onPressed: _busy ? null : _advance,
                child: Text(
                  'Not Now',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: secondaryInk,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
