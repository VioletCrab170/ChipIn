import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/currency.dart';
import '../../game/models.dart';

// ---------------------------------------------------------------------------
// Poker chip
// ---------------------------------------------------------------------------

/// Casino-standard chip colors by value.
Color chipColor(int v) => switch (v) {
      1 => const Color(0xFFF2EFE6),
      5 => const Color(0xFFE53935),
      10 => const Color(0xFF1E88E5),
      25 => const Color(0xFF2E9D57),
      50 => const Color(0xFFFF8F00),
      100 => const Color(0xFF212121),
      500 => const Color(0xFF7E57C2),
      1000 => const Color(0xFFFDD835),
      5000 => const Color(0xFFD81B60),
      10000 => const Color(0xFF00ACC1),
      50000 => const Color(0xFF6D4C41),
      _ => const Color(0xFF546E7A),
    };

Color _onColor(Color c) =>
    c.computeLuminance() > 0.45 ? const Color(0xFF1A1A1A) : Colors.white;

class PokerChip extends StatelessWidget {
  const PokerChip({super.key, required this.value, this.size = 56});

  final int value;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: CustomPaint(painter: _ChipPainter(value)),
      );
}

class _ChipPainter extends CustomPainter {
  _ChipPainter(this.value);
  final int value;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    final base = chipColor(value);
    final on = _onColor(base);
    final insert = base.computeLuminance() > 0.45
        ? const Color(0xFF1E88E5)
        : Colors.white;

    // Drop shadow.
    canvas.drawCircle(
      c + Offset(0, r * 0.06),
      r,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.08),
    );

    // Body with soft radial light.
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.4),
          radius: 1.1,
          colors: [Color.lerp(base, Colors.white, 0.18)!, base,
            Color.lerp(base, Colors.black, 0.18)!],
          stops: const [0, 0.6, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );

    // Edge inserts — 6 rounded blocks around the rim.
    final edge = Paint()..color = insert;
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      canvas.save();
      canvas.translate(c.dx, c.dy);
      canvas.rotate(a);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: Offset(0, -r * 0.84),
              width: r * 0.34,
              height: r * 0.3),
          Radius.circular(r * 0.06),
        ),
        edge,
      );
      canvas.restore();
    }

    // Inner dashed ring.
    final ring = Paint()
      ..color = on.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.05;
    const dashes = 24;
    for (var i = 0; i < dashes; i++) {
      final start = i * 2 * math.pi / dashes;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r * 0.62), start,
          math.pi / dashes, false, ring);
    }

    // Center inlay.
    canvas.drawCircle(c, r * 0.5,
        Paint()..color = Color.lerp(base, Colors.white, 0.1)!);

    final label = compactValue(value);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: on,
          fontSize: r * (label.length <= 2 ? 0.52 : label.length == 3 ? 0.42 : 0.34),
          fontWeight: FontWeight.w900,
          letterSpacing: -0.5,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_ChipPainter old) => old.value != value;
}

// ---------------------------------------------------------------------------
// Banknote
// ---------------------------------------------------------------------------

const List<Color> _notePalette = [
  Color(0xFF8D6E63),
  Color(0xFF26A69A),
  Color(0xFF5C6BC0),
  Color(0xFFEF6C00),
  Color(0xFF43A047),
  Color(0xFFD81B60),
  Color(0xFF00897B),
  Color(0xFF6A1B9A),
  Color(0xFF1565C0),
  Color(0xFFC62828),
];

Color noteColor(int value, CurrencyInfo cur) {
  final i = cur.notes.indexOf(value);
  return _notePalette[(i < 0 ? 0 : i) % _notePalette.length];
}

class CashNote extends StatelessWidget {
  const CashNote({
    super.key,
    required this.value,
    required this.currency,
    this.width = 96,
  });

  final int value;
  final CurrencyInfo currency;
  final double width;

  @override
  Widget build(BuildContext context) {
    final h = width * 0.5;
    final color = noteColor(value, currency);
    return Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(h * 0.16),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(color, Colors.white, 0.25)!, color,
            Color.lerp(color, Colors.black, 0.2)!],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: h * 0.12,
            offset: Offset(0, h * 0.06),
          ),
        ],
      ),
      child: CustomPaint(
        painter: _NotePainter(),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: h * 0.14, vertical: h * 0.08),
          child: Stack(
            children: [
              Align(
                alignment: Alignment.topLeft,
                child: Text(
                  compactValue(value),
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: h * 0.32,
                    height: 1,
                  ),
                ),
              ),
              Align(
                alignment: Alignment.center,
                child: Container(
                  width: h * 0.56,
                  height: h * 0.56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: 0.2),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.5),
                        width: h * 0.02),
                  ),
                  child: FittedBox(
                    child: Padding(
                      padding: EdgeInsets.all(h * 0.06),
                      child: Text(
                        currency.symbol,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: h * 0.3,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.bottomRight,
                child: Text(
                  currency.code,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontWeight: FontWeight.w700,
                    fontSize: h * 0.16,
                    letterSpacing: 1,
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

/// Guilloche-style wave lines.
class _NotePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = Colors.white.withValues(alpha: 0.12)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (var k = 0; k < 5; k++) {
      final path = Path();
      for (var x = 0.0; x <= size.width; x += 2) {
        final y = size.height * (0.2 + k * 0.15) +
            math.sin(x / size.width * math.pi * 4 + k) * size.height * 0.05;
        x == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(path, p);
    }
  }

  @override
  bool shouldRepaint(_NotePainter old) => false;
}

// ---------------------------------------------------------------------------
// Unified token + stacks
// ---------------------------------------------------------------------------

/// One chip or one banknote, depending on the table's money style.
class MoneyToken extends StatelessWidget {
  const MoneyToken({
    super.key,
    required this.value,
    required this.config,
    this.size = 56,
  });

  final int value;
  final GameConfig config;
  final double size;

  @override
  Widget build(BuildContext context) => config.moneyStyle == MoneyStyle.chips
      ? PokerChip(value: value, size: size)
      : CashNote(value: value, currency: config.currency, width: size * 1.7);
}

/// Visual pile representing [amount]: columns of stacked chips, or a fan
/// of banknotes grouped by denomination.
class MoneyPile extends StatelessWidget {
  const MoneyPile({
    super.key,
    required this.amount,
    required this.config,
    this.size = 40,
    this.maxColumns = 5,
  });

  final int amount;
  final GameConfig config;
  final double size;
  final int maxColumns;

  @override
  Widget build(BuildContext context) {
    if (amount <= 0) return SizedBox(height: size);
    final parts = breakdown(amount, config.denominations).entries
        .take(maxColumns)
        .toList();
    if (config.moneyStyle == MoneyStyle.chips) {
      const maxPerStack = 8;
      final step = size * 0.14;
      return Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final e in parts)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: size * 0.04),
              child: SizedBox(
                width: size,
                height: size + step * (math.min(e.value, maxPerStack) - 1),
                child: Stack(
                  children: [
                    for (var i = 0; i < math.min(e.value, maxPerStack); i++)
                      Positioned(
                        left: 0,
                        bottom: i * step,
                        child: PokerChip(value: e.key, size: size),
                      ),
                  ],
                ),
              ),
            ),
        ],
      );
    }
    // Cash: overlapping fan of notes, count badge per denomination.
    final w = size * 1.7;
    final overlap = w * 0.42;
    return SizedBox(
      height: w * 0.5 + 14,
      width: w + overlap * (parts.length - 1) + 8,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var i = 0; i < parts.length; i++)
            Positioned(
              left: i * overlap,
              top: (i.isEven ? 4 : 10).toDouble(),
              child: Transform.rotate(
                angle: (i - (parts.length - 1) / 2) * 0.07,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    CashNote(
                        value: parts[i].key,
                        currency: config.currency,
                        width: w),
                    if (parts[i].value > 1)
                      Positioned(
                        left: -6,
                        top: -10,
                        child: _CountBadge(parts[i].value),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CountBadge extends StatelessWidget {
  const _CountBadge(this.count);
  final int count;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: cs.inverseSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '×$count',
        style: TextStyle(
          color: cs.onInverseSurface,
          fontWeight: FontWeight.w800,
          fontSize: 11,
        ),
      ),
    );
  }
}
