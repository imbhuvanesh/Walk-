import 'dart:ui';
import 'package:flutter/material.dart';
import '../app/theme.dart';
import 'stairs_icon.dart';

class WalkBottomNavigation extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final bool forceDarkStyle;

  const WalkBottomNavigation({
    super.key,
    required this.currentIndex,
    required this.onTap,
    this.forceDarkStyle = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark =
        forceDarkStyle || Theme.of(context).brightness == Brightness.dark;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        56,
        0,
        56,
        bottomPadding > 0 ? bottomPadding + 4 : 12,
      ),
      child: Container(
        height: 60,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(32),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.08),
              blurRadius: 22,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(32),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xD9242428)
                    : const Color(0xE0FFFFFF),
                borderRadius: BorderRadius.circular(32),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.16)
                      : Colors.white.withValues(alpha: 0.92),
                  width: 1.1,
                ),
              ),
              child: Row(
                children: [
                  _NavItem(
                    index: 0,
                    currentIndex: currentIndex,
                    label: 'Steps',
                    isDark: isDark,
                    onTap: onTap,
                    customIcon: (color) => StairsIcon(color: color, size: 20),
                  ),
                  _NavItem(
                    index: 1,
                    currentIndex: currentIndex,
                    label: 'Settings',
                    icon: Icons.settings_rounded,
                    isDark: isDark,
                    onTap: onTap,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final int index;
  final int currentIndex;
  final String label;
  final IconData? icon;
  final Widget Function(Color color)? customIcon;
  final bool isDark;
  final ValueChanged<int> onTap;

  const _NavItem({
    required this.index,
    required this.currentIndex,
    required this.label,
    required this.isDark,
    required this.onTap,
    this.icon,
    this.customIcon,
  });

  @override
  Widget build(BuildContext context) {
    final isSelected = index == currentIndex;
    final activeGreen = isDark ? WalkColors.iosDarkGreen : WalkColors.green;

    final color = isSelected
        ? activeGreen
        : (isDark ? Colors.white.withValues(alpha: 0.88) : WalkColors.lightInk);

    final pillColor = isSelected
        ? (isDark
            ? Colors.white.withValues(alpha: 0.14)
            : const Color(0xFFEBEBF0).withValues(alpha: 0.80))
        : Colors.transparent;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          padding: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: pillColor,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (customIcon != null)
                customIcon!(color)
              else
                Icon(icon, color: color, size: 20),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: color,
                  letterSpacing: -0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
