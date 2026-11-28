import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme.dart';
import 'shapes.dart';

/// The ChipIn mark: a scalloped felt-green chip (M3 Expressive "cookie"
/// shape) with a dashed chip rim, a coral inlay, and a "C" that a gold chip
/// is dropping into — "chip in".
///
/// Kept in sync with assets/logo/chipin_logo.svg.
class ChipInLogo extends StatelessWidget {
  const ChipInLogo({super.key, this.size = 96, this.spin = false});

  final double size;

  /// Slow idle rotation of the scalloped body (hero screens only).
  final bool spin;

  @override
  Widget build(BuildContext context) {
    final mark = SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: LogoPainter()),
    );
    if (!spin) return mark;
    return _Spinner(size: size);
  }
}

class _Spinner extends StatefulWidget {
  const _Spinner({required this.size});
  final double size;

  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 24))
        ..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) =>
              CustomPaint(painter: LogoPainter(bodyTurn: _c.value)),
        ),
      );
}

class LogoPainter extends CustomPainter {
  LogoPainter({this.bodyTurn = 0});

  /// 0..1 rotation applied to the scalloped body and rim only.
  final double bodyTurn;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 1024;
    canvas.save();
    canvas.scale(s);
    const c = Offset(512, 512);

    // Body.
    canvas.save();
    canvas.translate(c.dx, c.dy);
    canvas.rotate(bodyTurn * 2 * math.pi);
    canvas.translate(-c.dx, -c.dy);
    final body = cookiePath(
        Rect.fromCircle(center: c, radius: 460), lobes: 12, depth: 0.055);
    canvas.drawPath(
      body.shift(const Offset(0, 14)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18),
    );
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF19C489), Color(0xFF0B7D55)],
        ).createShader(const Rect.fromLTWH(52, 52, 920, 920)),
    );

    // Dashed chip rim: 12 dashes aligned with the lobes.
    final rim = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 46
      ..strokeCap = StrokeCap.round;
    const n = 12;
    for (var i = 0; i < n; i++) {
      final start = -math.pi / 2 + i * 2 * math.pi / n - 0.13;
      canvas.drawArc(Rect.fromCircle(center: c, radius: 345), start, 0.26,
          false, rim);
    }
    canvas.restore();

    // Coral inlay.
    canvas.drawCircle(c, 262, Paint()..color = Brand.coral);
    canvas.drawCircle(
      c,
      262,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..color = Colors.white.withValues(alpha: 0.35),
    );

    // The "C".
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: 128),
      math.pi * 0.25,
      math.pi * 1.5,
      false,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 70
        ..strokeCap = StrokeCap.round,
    );

    // Gold chip dropping in.
    canvas.drawCircle(const Offset(640, 512), 48, Paint()..color = Brand.gold);
    canvas.restore();
  }

  @override
  bool shouldRepaint(LogoPainter old) => old.bodyTurn != bodyTurn;
}

/// Mark + wordmark lockup.
class ChipInWordmark extends StatelessWidget {
  const ChipInWordmark({super.key, this.size = 40});
  final double size;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ChipInLogo(size: size),
        SizedBox(width: size * 0.25),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'Chip', style: TextStyle(color: cs.onSurface)),
            TextSpan(text: 'In', style: TextStyle(color: cs.primary)),
          ]),
          style: TextStyle(
            fontSize: size * 0.62,
            fontWeight: FontWeight.w900,
            letterSpacing: -1,
          ),
        ),
      ],
    );
  }
}
