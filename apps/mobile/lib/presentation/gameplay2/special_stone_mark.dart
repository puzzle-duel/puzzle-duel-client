import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// Overlay mark for special stones. Does not replace base shape/arrow identity.
///
/// Artwork V2 language: readable metal/crystal mark. Owner visual UAT required
/// before production asset lock. Presentation never mutates engine state.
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
        painter: _SpecialMarkPainter(kind: kind, axis: axis),
      ),
    );
  }
}

class _SpecialMarkPainter extends CustomPainter {
  _SpecialMarkPainter({required this.kind, required this.axis});

  final V4PieceKind kind;
  final V4Axis? axis;

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.shortestSide * 0.18;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = size.shortestSide * 0.04
      ..color = const Color(0xFFE8D5A3);
    final fill = Paint()..color = const Color(0xCC1A1430);

    switch (kind) {
      case V4PieceKind.wild:
        final path = Path();
        for (var i = 0; i < 5; i++) {
          final a = -math.pi / 2 + i * 2 * math.pi / 5;
          final p = Offset(c.dx + r * 1.1 * math.cos(a), c.dy + r * 1.1 * math.sin(a));
          if (i == 0) {
            path.moveTo(p.dx, p.dy);
          } else {
            path.lineTo(p.dx, p.dy);
          }
          final b = a + math.pi / 5;
          final q = Offset(c.dx + r * 0.45 * math.cos(b), c.dy + r * 0.45 * math.sin(b));
          path.lineTo(q.dx, q.dy);
        }
        path.close();
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
      case V4PieceKind.bomb:
        canvas.drawCircle(c, r, fill);
        canvas.drawCircle(c, r, stroke);
        canvas.drawCircle(c, r * 0.35, Paint()..color = const Color(0xFFFFC22A));
      case V4PieceKind.lightning:
        final path = Path();
        if (axis == V4Axis.vertical) {
          path.moveTo(c.dx, c.dy - r * 1.4);
          path.lineTo(c.dx, c.dy + r * 1.4);
        } else {
          path.moveTo(c.dx - r * 1.4, c.dy);
          path.lineTo(c.dx + r * 1.4, c.dy);
        }
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = size.shortestSide * 0.06
            ..color = const Color(0xFF7EC8FF),
        );
      case V4PieceKind.multiplier:
        final tp = TextPainter(
          text: TextSpan(
            text: '×2',
            style: TextStyle(
              color: const Color(0xFFFFC22A),
              fontWeight: FontWeight.w800,
              fontSize: size.shortestSide * 0.28,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
      case V4PieceKind.normal:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _SpecialMarkPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.axis != axis;
}
