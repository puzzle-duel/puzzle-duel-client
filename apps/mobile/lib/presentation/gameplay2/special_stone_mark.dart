import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// Premium special-stone craftsmanship overlay (PZD-64 candidate).
///
/// Preserves base shape + direction from [PieceGlyph]. Not owner-approved
/// production artwork until physical board/offer size UAT passes.
class SpecialStoneMark extends StatelessWidget {
  const SpecialStoneMark({
    super.key,
    required this.kind,
    required this.size,
    this.axis,
  });

  final V4PieceKind kind;
  final double size;
  final V4Axis? axis;

  @override
  Widget build(BuildContext context) {
    if (kind == V4PieceKind.normal) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        size: Size.square(size),
        painter: PremiumSpecialStonePainter(kind: kind, axis: axis),
      ),
    );
  }
}

/// Metallic / crystal painters — visually distinct per special.
class PremiumSpecialStonePainter extends CustomPainter {
  PremiumSpecialStonePainter({required this.kind, required this.axis});

  final V4PieceKind kind;
  final V4Axis? axis;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.42;
    switch (kind) {
      case V4PieceKind.wild:
        _paintJoker(canvas, c, r);
      case V4PieceKind.bomb:
        _paintBomb(canvas, c, r);
      case V4PieceKind.lightning:
        _paintLightning(canvas, c, r, axis ?? V4Axis.vertical);
      case V4PieceKind.multiplier:
        _paintMultiplier(canvas, c, r);
      case V4PieceKind.normal:
        break;
    }
  }

  void _paintJoker(Canvas canvas, Offset c, double r) {
    // Prismatic crystal facets — unmistakable rainbow bevel.
    final facet = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + r * 0.72, c.dy - r * 0.2)
      ..lineTo(c.dx + r * 0.45, c.dy + r * 0.75)
      ..lineTo(c.dx - r * 0.45, c.dy + r * 0.75)
      ..lineTo(c.dx - r * 0.72, c.dy - r * 0.2)
      ..close();
    final fill = Paint()
      ..shader = SweepGradient(
        colors: const [
          Color(0xFFE8F7FF),
          Color(0xFFB388FF),
          Color(0xFF80D8FF),
          Color(0xFFFFD54F),
          Color(0xFFFF8A80),
          Color(0xFFE8F7FF),
        ],
        transform: GradientRotation(-math.pi / 2),
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawPath(facet, fill);
    canvas.drawPath(
      facet,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.08
        ..color = const Color(0xFFF5F0FF),
    );
    // Inner prism core
    canvas.drawCircle(
      c,
      r * 0.22,
      Paint()
        ..shader = RadialGradient(
          colors: const [Color(0xFFFFFFFF), Color(0x66B388FF)],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.22)),
    );
  }

  void _paintBomb(Canvas canvas, Offset c, double r) {
    // Metallic shell + molten energy core.
    final shell = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.4),
        colors: const [Color(0xFF9AA3B2), Color(0xFF3A3F4A), Color(0xFF1A1C22)],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r * 0.88, shell);
    canvas.drawCircle(
      c,
      r * 0.88,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.07
        ..color = const Color(0xFFE0C37A),
    );
    // Rivets
    for (var i = 0; i < 6; i++) {
      final a = i * math.pi / 3;
      final p = c + Offset(math.cos(a), math.sin(a)) * r * 0.62;
      canvas.drawCircle(p, r * 0.07, Paint()..color = const Color(0xFFC9A227));
    }
    canvas.drawCircle(
      c,
      r * 0.34,
      Paint()
        ..shader = RadialGradient(
          colors: const [
            Color(0xFFFFF3A0),
            Color(0xFFFF6D00),
            Color(0xFFB71C1C),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.34)),
    );
  }

  void _paintLightning(Canvas canvas, Offset c, double r, V4Axis axis) {
    // Electrical energy with readable axis.
    final glow = Paint()
      ..color = const Color(0x6640C4FF)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    if (axis == V4Axis.vertical) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: r * 0.35, height: r * 1.7),
          Radius.circular(r * 0.12),
        ),
        glow,
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: c, width: r * 1.7, height: r * 0.35),
          Radius.circular(r * 0.12),
        ),
        glow,
      );
    }
    final bolt = Path();
    if (axis == V4Axis.vertical) {
      bolt
        ..moveTo(c.dx - r * 0.05, c.dy - r * 0.85)
        ..lineTo(c.dx + r * 0.22, c.dy - r * 0.1)
        ..lineTo(c.dx - r * 0.05, c.dy - r * 0.05)
        ..lineTo(c.dx + r * 0.18, c.dy + r * 0.85)
        ..lineTo(c.dx - r * 0.28, c.dy + r * 0.05)
        ..lineTo(c.dx + r * 0.02, c.dy + r * 0.1)
        ..close();
    } else {
      bolt
        ..moveTo(c.dx - r * 0.85, c.dy - r * 0.05)
        ..lineTo(c.dx - r * 0.1, c.dy + r * 0.22)
        ..lineTo(c.dx - r * 0.05, c.dy - r * 0.05)
        ..lineTo(c.dx + r * 0.85, c.dy + r * 0.18)
        ..lineTo(c.dx + r * 0.05, c.dy - r * 0.28)
        ..lineTo(c.dx + r * 0.1, c.dy + r * 0.02)
        ..close();
    }
    canvas.drawPath(
      bolt,
      Paint()
        ..shader = LinearGradient(
          begin: axis == V4Axis.vertical
              ? Alignment.topCenter
              : Alignment.centerLeft,
          end: axis == V4Axis.vertical
              ? Alignment.bottomCenter
              : Alignment.centerRight,
          colors: const [
            Color(0xFFE1F5FE),
            Color(0xFF00E5FF),
            Color(0xFF2979FF),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawPath(
      bolt,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.05
        ..color = const Color(0xFFE3F2FD),
    );
  }

  void _paintMultiplier(Canvas canvas, Offset c, double r) {
    // Premium ×2 identity plaque.
    final plate = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: r * 1.55, height: r * 1.05),
      Radius.circular(r * 0.22),
    );
    canvas.drawRRect(
      plate,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: const [
            Color(0xFFFFF8E1),
            Color(0xFFFFC107),
            Color(0xFFFF8F00),
          ],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.drawRRect(
      plate,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.08
        ..color = const Color(0xFFFFFDE7),
    );
    final tp = TextPainter(
      text: TextSpan(
        text: '×2',
        style: TextStyle(
          color: const Color(0xFF3E2723),
          fontSize: r * 0.85,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(c.dx - tp.width / 2, c.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant PremiumSpecialStonePainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.axis != axis;
}
