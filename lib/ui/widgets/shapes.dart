import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Scalloped "cookie" path — one of the M3 Expressive shape set.
Path cookiePath(Rect rect, {int lobes = 12, double depth = 0.08}) {
  final c = rect.center;
  final r = rect.shortestSide / 2;
  final path = Path();
  const steps = 360;
  for (var i = 0; i <= steps; i++) {
    final t = i / steps * 2 * math.pi;
    final rr = r * (1 - depth) + r * depth * math.cos(lobes * t);
    final p = Offset(c.dx + rr * math.cos(t - math.pi / 2),
        c.dy + rr * math.sin(t - math.pi / 2));
    i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
  }
  return path..close();
}

class CookieBorder extends OutlinedBorder {
  const CookieBorder({super.side, this.lobes = 12, this.depth = 0.08});

  final int lobes;
  final double depth;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) =>
      cookiePath(rect.deflate(side.width), lobes: lobes, depth: depth);

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) =>
      cookiePath(rect, lobes: lobes, depth: depth);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {
    if (side.style == BorderStyle.none) return;
    canvas.drawPath(getOuterPath(rect), side.toPaint());
  }

  @override
  ShapeBorder scale(double t) =>
      CookieBorder(side: side.scale(t), lobes: lobes, depth: depth);

  @override
  CookieBorder copyWith({BorderSide? side}) =>
      CookieBorder(side: side ?? this.side, lobes: lobes, depth: depth);

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.all(side.width);
}

/// A pressable surface that squishes and morphs corner radius on press —
/// the M3 Expressive "shape morph" interaction.
class MorphButton extends StatefulWidget {
  const MorphButton({
    super.key,
    required this.onTap,
    required this.child,
    required this.color,
    this.radius = 28,
    this.pressedRadius = 14,
    this.padding = const EdgeInsets.all(20),
  });

  final VoidCallback? onTap;
  final Widget child;
  final Color color;
  final double radius;
  final double pressedRadius;
  final EdgeInsets padding;

  @override
  State<MorphButton> createState() => _MorphButtonState();
}

class _MorphButtonState extends State<MorphButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTapCancel: enabled ? () => setState(() => _down = false) : null,
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? 0.96 : 1,
        duration: const Duration(milliseconds: 220),
        curve: const Cubic(0.42, 1.67, 0.21, 0.90),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: const Cubic(0.42, 1.67, 0.21, 0.90),
          padding: widget.padding,
          decoration: ShapeDecoration(
            color: enabled ? widget.color : widget.color.withValues(alpha: 0.4),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                  _down ? widget.pressedRadius : widget.radius),
            ),
          ),
          child: widget.child,
        ),
      ),
    );
  }
}
