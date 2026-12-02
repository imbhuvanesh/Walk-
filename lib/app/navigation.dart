import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../screens/settings_screen.dart';
import '../screens/steps_screen.dart';
import '../widgets/bottom_navigation.dart';

class WalkNavigationShell extends StatefulWidget {
  const WalkNavigationShell({super.key});

  @override
  State<WalkNavigationShell> createState() => _WalkNavigationShellState();
}

class _WalkNavigationShellState extends State<WalkNavigationShell> {
  int _currentIndex = 0;

  static const List<Widget> _pages = [
    StepsScreen(),
    SettingsScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    final onDarkSettings = _currentIndex == 1;
    final appIsDark = Theme.of(context).brightness == Brightness.dark;
    final statusLight = onDarkSettings || appIsDark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            statusLight ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            statusLight ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        extendBody: true,
        body: Stack(
          children: [
            IndexedStack(
              index: _currentIndex,
              children: _pages,
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: WalkBottomNavigation(
                currentIndex: _currentIndex,
                forceDarkStyle: onDarkSettings,
                onTap: (index) {
                  if (index != _currentIndex) {
                    setState(() => _currentIndex = index);
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
