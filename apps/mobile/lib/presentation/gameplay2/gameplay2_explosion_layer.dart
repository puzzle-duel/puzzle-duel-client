import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// Shape-colored clearance burst. Under reduced motion, board cells flash only.
final class Gameplay2ExplosionLayer extends StatefulWidget {
  const Gameplay2ExplosionLayer({
    super.key,
    required this.boardSize,
    required this.cellExtent,
    required this.gap,
    required this.padding,
    required this.flashes,
  });

  final int boardSize;
  final double cellExtent;
  final double gap;
  final double padding;
  final List<({int row, int col, V4Shape? shape})> flashes;

  @override
  State<Gameplay2ExplosionLayer> createState() =>
      _Gameplay2ExplosionLayerState();
}

final class _Gameplay2ExplosionLayerState extends State<Gameplay2ExplosionLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Color _colorFor(V4Shape? shape) {
    return switch (shape) {
      V4Shape.circle => GameTokens.circleFill,
      V4Shape.diamond => GameTokens.diamondFill,
      V4Shape.triangle => GameTokens.triangleFill,
      null => GameTokens.cellFlash,
    };
  }

  Offset _cellCenter(int row, int col) {
    final x =
        widget.padding +
        widget.gap +
        col * (widget.cellExtent + widget.gap) +
        widget.cellExtent / 2;
    final y =
        widget.padding +
        widget.gap +
        row * (widget.cellExtent + widget.gap) +
        widget.cellExtent / 2;
    return Offset(x, y);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return CustomPaint(
          painter: _BurstPainter(
            t: Curves.easeOut.transform(_controller.value),
            centers: [
              for (final f in widget.flashes)
                _CellBurst(
                  center: _cellCenter(f.row, f.col),
                  color: _colorFor(f.shape),
                ),
            ],
          ),
          size: Size.infinite,
        );
      },
    );
  }
}

final class _CellBurst {
  const _CellBurst({required this.center, required this.color});
  final Offset center;
  final Color color;
}

final class _BurstPainter extends CustomPainter {
  _BurstPainter({required this.t, required this.centers});

  final double t;
  final List<_CellBurst> centers;

  @override
  void paint(Canvas canvas, Size size) {
    // Radius is board-relative, never derived from screen X (dx).
    final cellRadius = size.shortestSide / 10;
    for (final burst in centers) {
      final radius = cellRadius * (0.55 + t * 1.35);
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            burst.color.withValues(alpha: (1 - t) * 0.85),
            burst.color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: burst.center, radius: radius));
      canvas.drawCircle(burst.center, radius, paint);
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3;
        final p =
            burst.center + Offset(math.cos(a), math.sin(a)) * radius * 0.65;
        canvas.drawCircle(
          p,
          3 + t * 2,
          Paint()..color = burst.color.withValues(alpha: (1 - t) * 0.9),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.centers != centers;
}
