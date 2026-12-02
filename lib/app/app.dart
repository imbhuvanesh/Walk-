import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../providers/settings_provider.dart';
import '../screens/permission_onboarding_screen.dart';
import 'navigation.dart';
import 'theme.dart';

class WalkApp extends StatefulWidget {
  const WalkApp({super.key});

  @override
  State<WalkApp> createState() => _WalkAppState();
}

class _WalkAppState extends State<WalkApp> {
  late bool _permissionsGateActive;

  @override
  void initState() {
    super.initState();
    final settings = context.read<SettingsProvider>();
    _permissionsGateActive = !settings.hasCompletedOnboarding;
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = context.select<SettingsProvider, ThemeMode>(
      (s) => s.themeMode,
    );

    return MaterialApp(
      title: 'Walk++',
      debugShowCheckedModeBanner: false,
      theme: WalkTheme.light(),
      darkTheme: WalkTheme.dark(),
      themeMode: themeMode,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        SystemChrome.setSystemUIOverlayStyle(
          SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
            systemNavigationBarColor: Colors.transparent,
            systemNavigationBarIconBrightness:
                isDark ? Brightness.light : Brightness.dark,
          ),
        );
        return child ?? const SizedBox.shrink();
      },
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: _permissionsGateActive
            ? PermissionOnboardingScreen(
                key: const ValueKey('permission_gate'),
                onCompleted: () {
                  context.read<SettingsProvider>().setOnboardingCompleted(true);
                  setState(() {
                    _permissionsGateActive = false;
                  });
                },
              )
            : const WalkNavigationShell(
                key: ValueKey('main_shell'),
              ),
      ),
    );
  }
}
