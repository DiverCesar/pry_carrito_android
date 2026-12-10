import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

class CyberHudFrame extends StatelessWidget {
  const CyberHudFrame({
    super.key,
    required this.child,
    this.borderColor = AppColors.borderColor,
    this.backgroundColor = AppColors.cardBg,
    this.accentColor,
    this.padding = const EdgeInsets.all(14),
    this.bevelSize = 14,
  });

  final Widget child;
  final Color borderColor;
  final Color backgroundColor;
  final Color? accentColor;
  final EdgeInsetsGeometry padding;
  final double bevelSize;

  @override
  Widget build(BuildContext context) {
    final shape = BeveledRectangleBorder(
      borderRadius: BorderRadius.only(
        topRight: Radius.circular(bevelSize),
        bottomLeft: Radius.circular(bevelSize),
        topLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      ),
      side: BorderSide(color: borderColor, width: 1.1),
    );

    return CustomPaint(
      foregroundPainter: accentColor != null
          ? _CornerBracketPainter(color: accentColor!)
          : null,
      child: Material(
        color: backgroundColor,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

class _CornerBracketPainter extends CustomPainter {
  const _CornerBracketPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    const len = 12.0;
    // Top-left bracket
    canvas.drawPath(
      Path()
        ..moveTo(0, len)
        ..lineTo(0, 0)
        ..lineTo(len, 0),
      paint,
    );
    // Bottom-right bracket
    canvas.drawPath(
      Path()
        ..moveTo(size.width - len, size.height)
        ..lineTo(size.width, size.height)
        ..lineTo(size.width, size.height - len),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _CornerBracketPainter oldDelegate) =>
      oldDelegate.color != color;
}

class CyberTag extends StatelessWidget {
  const CyberTag({
    super.key,
    required this.label,
    required this.color,
    this.icon,
  });

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: 0.16),
        shape: BeveledRectangleBorder(
          borderRadius: const BorderRadius.only(
            topRight: Radius.circular(7),
            bottomLeft: Radius.circular(7),
          ),
          side: BorderSide(color: color.withValues(alpha: 0.65), width: 1),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}
