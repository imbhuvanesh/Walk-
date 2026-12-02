import 'package:flutter/material.dart';

/// Three ascending filled bars/steps matching the floor & Steps tab icon
/// in the reference design.
class StairsIcon extends StatelessWidget {
  final Color color;
  final double size;

  const StairsIcon({
    super.key,
    required this.color,
    this.size = 16,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size * 0.85),
      painter: _StairsPainter(color),
    );
  }
}

class _StairsPainter extends CustomPainter {
  final Color color;
  const _StairsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    final gap = size.width * 0.08;
    final barW = (size.width - gap * 2) / 3;
    final heights = [0.42, 0.70, 1.0];

    for (int i = 0; i < 3; i++) {
      final h = size.height * heights[i];
      final x = i * (barW + gap);
      final y = size.height - h;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barW, h),
        Radius.circular(barW * 0.25),
      );
      canvas.drawRRect(rect, paint);
    }
  }

  @override
  bool shouldRepaint(_StairsPainter oldDelegate) => oldDelegate.color != color;
}
