import 'dart:ui';
import 'package:flutter/material.dart';

/// Liquid Glass container inspired by iOS 26 translucent surfaces.
/// Set [enableBlur] to true for floating overlays (header buttons, nav bar)
/// and false inside dense scrollable lists for 60fps mid-range performance.
class GlassContainer extends StatelessWidget {
  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final bool enableBlur;
  final Color? tintColor;
  final Color? borderColor;
  final double? width;
  final double? height;

  const GlassContainer({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(22)),
    this.padding,
    this.margin,
    this.enableBlur = false,
    this.tintColor,
    this.borderColor,
    this.width,
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = tintColor ??
        (isDark
            ? const Color(0xCC1E1E24)
            : const Color(0xE8FFFFFF));
    final border = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: 0.12)
            : Colors.black.withValues(alpha: 0.06));
    final shadowColor = isDark
        ? Colors.black.withValues(alpha: 0.40)
        : Colors.black.withValues(alpha: 0.06);

    final inner = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: borderRadius,
        border: Border.all(color: border, width: 1.0),
      ),
      child: child,
    );

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: enableBlur
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: inner,
              )
            : inner,
      ),
    );
  }
}

class GlassIconButton extends StatelessWidget {
  final Widget icon;
  final VoidCallback onTap;
  final String tooltip;
  final double size;

  const GlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.tooltip,
    this.size = 42,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(size / 2),
          onTap: onTap,
          child: GlassContainer(
            width: size,
            height: size,
            enableBlur: true,
            borderRadius: BorderRadius.circular(size / 2),
            child: Center(child: icon),
          ),
        ),
      ),
    );
  }
}
