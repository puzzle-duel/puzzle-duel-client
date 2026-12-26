import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_escalation.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// One precomputed fragment. Built once per wave, drawn every frame.
final class Gameplay2BurstParticle {
  const Gameplay2BurstParticle({
    required this.origin,
    required this.color,
    required this.angle,
    required this.distance,
  });

  final Offset origin;
  final Color color;
  final double angle;
  final double distance;
}

/// Bounded, deterministic fragments. [budget] is the whole wave, not per stone.
List<Gameplay2BurstParticle> buildGameplay2BurstParticles({
  required List<Offset> centers,
  required List<Color> colors,
  required int budget,
  required int wave,
}) {
  if (centers.isEmpty || budget <= 0) return const [];
  return [
    for (var i = 0; i < budget; i++)
      Gameplay2BurstParticle(
        origin: centers[i % centers.length],
        color: colors[i % colors.length],
        angle: i * 2.399963 + wave * 0.35,
        distance: 0.35 + (i % 7) * 0.08,
      ),
  ];
}

/// Visual-only board shake. Hit testing stays on the untransformed grid.
final class Gameplay2VisualShake extends StatefulWidget {
  const Gameplay2VisualShake({
    super.key,
    required this.shakeDp,
    required this.token,
    required this.child,
  });

  final double shakeDp;
  final String? token;
  final Widget child;

  @override
  State<Gameplay2VisualShake> createState() => _Gameplay2VisualShakeState();
}

final class _Gameplay2VisualShakeState extends State<Gameplay2VisualShake>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  @override
  void initState() {
    super.initState();
    _ensure();
  }

  @override
  void didUpdateWidget(Gameplay2VisualShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shakeDp <= 0) {
      // SingleTickerProviderStateMixin permits only one ticker for this State.
      // Keep the controller for the next combo instead of disposing/recreating.
      _controller?.reset();
      return;
    }
    _ensure();
    if (oldWidget.shakeDp <= 0 || widget.token != oldWidget.token) {
      _controller?.forward(from: 0);
    }
  }

  void _ensure() {
    if (widget.shakeDp <= 0 || _controller != null) return;
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || widget.shakeDp <= 0) return widget.child;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final t = controller.value;
        final falloff = (1 - t) * math.sin(t * math.pi * 4);
        return Transform.translate(
          offset: Offset(
            widget.shakeDp * falloff,
            widget.shakeDp * falloff * 0.35,
          ),
          transformHitTests: false,
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Shape-colored clearance burst plus a tier energy layer.
///
/// Reduced motion does not mount this layer; cells flash instead.
final class Gameplay2ExplosionLayer extends StatefulWidget {
  const Gameplay2ExplosionLayer({
    super.key,
    required this.boardSize,
    required this.cellExtent,
    required this.gap,
    required this.padding,
    required this.flashes,
    this.wave = 1,
    this.celestial = true,
  });

  final int boardSize;
  final double cellExtent;
  final double gap;
  final double padding;
  final List<({int row, int col, V4Shape? shape})> flashes;
  final int wave;
  final bool celestial;

  @override
  State<Gameplay2ExplosionLayer> createState() =>
      _Gameplay2ExplosionLayerState();
}

final class _Gameplay2ExplosionLayerState extends State<Gameplay2ExplosionLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late List<Gameplay2BurstParticle> _particles;
  late List<_CellBurst> _centers;

  @override
  void initState() {
    super.initState();
    _rebuild();
    final ms = widget.celestial
        ? ComboEscalationProfile.of(widget.wave).effectMs
        : 420;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: ms),
    )..forward();
  }

  @override
  void didUpdateWidget(Gameplay2ExplosionLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flashes != widget.flashes || oldWidget.wave != widget.wave) {
      _rebuild();
    }
  }

  void _rebuild() {
    _centers = [
      for (final flash in widget.flashes)
        _CellBurst(
          center: _cellCenter(flash.row, flash.col),
          color: _colorFor(flash.shape),
        ),
    ];
    final budget = widget.celestial
        ? ComboEscalationProfile.of(widget.wave).particleBudget
        : 0;
    _particles = buildGameplay2BurstParticles(
      centers: [for (final burst in _centers) burst.center],
      colors: [for (final burst in _centers) burst.color],
      budget: budget,
      wave: widget.wave,
    );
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
    final tier = ComboEscalationProfile.of(widget.wave);
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              painter: _BurstPainter(
                t: Curves.easeOut.transform(_controller.value),
                centers: _centers,
                particles: _particles,
                celestial: widget.celestial,
                radiusScale: tier.radiusScale,
                shockwaves: tier.shockwaves,
                light: tier.light,
                accent: tier.glow,
                core: tier.core,
              ),
              size: Size.infinite,
            );
          },
        ),
      ),
    );
  }
}

final class _CellBurst {
  const _CellBurst({required this.center, required this.color});
  final Offset center;
  final Color color;
}

final class _BurstPainter extends CustomPainter {
  _BurstPainter({
    required this.t,
    required this.centers,
    required this.particles,
    required this.celestial,
    required this.radiusScale,
    required this.shockwaves,
    required this.light,
    required this.accent,
    required this.core,
  });

  final double t;
  final List<_CellBurst> centers;
  final List<Gameplay2BurstParticle> particles;
  final bool celestial;
  final double radiusScale;
  final int shockwaves;
  final double light;
  final Color accent;
  final Color core;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || centers.isEmpty) return;
    final cellRadius = size.shortestSide / 10;
    final scale = celestial ? radiusScale : 1.0;
    var centroid = Offset.zero;
    for (final burst in centers) {
      centroid += burst.center;
    }
    centroid = centroid / centers.length.toDouble();

    if (celestial && light > 0) {
      final glowRadius = size.shortestSide * (0.18 + 0.55 * light * t);
      final glowPaint = Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: light * (1 - t) * 0.34),
            core.withValues(alpha: light * (1 - t) * 0.10),
            const Color(0x00000000),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: centroid, radius: glowRadius));
      canvas.drawCircle(centroid, glowRadius, glowPaint);
    }

    for (final burst in centers) {
      final radius = cellRadius * (0.55 + t * 1.35) * scale;
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            burst.color.withValues(alpha: (1 - t) * 0.85),
            burst.color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: burst.center, radius: radius));
      canvas.drawCircle(burst.center, radius, paint);
      if (celestial && t < 0.22) {
        canvas.drawCircle(
          burst.center,
          cellRadius * (0.35 + t * 2.2),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = accent.withValues(alpha: (0.22 - t) * 2.2),
        );
      }
    }

    if (!celestial) {
      for (final burst in centers) {
        final radius = cellRadius * (0.55 + t * 1.35);
        for (var i = 0; i < 6; i++) {
          final angle = i * math.pi / 3;
          final point =
              burst.center +
              Offset(math.cos(angle), math.sin(angle)) * radius * 0.65;
          canvas.drawCircle(
            point,
            3 + t * 2,
            Paint()..color = burst.color.withValues(alpha: (1 - t) * 0.9),
          );
        }
      }
    } else {
      for (final particle in particles) {
        final travel = cellRadius * particle.distance * (0.4 + t * 1.5) * scale;
        final point =
            particle.origin +
            Offset(math.cos(particle.angle), math.sin(particle.angle)) * travel;
        canvas.drawCircle(
          point,
          2.2 + t * 1.6,
          Paint()..color = particle.color.withValues(alpha: (1 - t) * 0.9),
        );
      }
      for (var i = 0; i < shockwaves; i++) {
        final local = ((t - i * 0.14) / 0.72).clamp(0.0, 1.0);
        if (local <= 0) continue;
        final radius =
            size.shortestSide * (0.08 + local * (0.22 + i * 0.08)) * scale;
        canvas.drawCircle(
          centroid,
          radius,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = (3.2 - i * 0.6).clamp(1.2, 3.2)
            ..color = accent.withValues(
              alpha: (1 - local) * (0.28 + light * 0.35),
            ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter oldDelegate) =>
      oldDelegate.t != t ||
      oldDelegate.centers != centers ||
      oldDelegate.particles != particles ||
      oldDelegate.shockwaves != shockwaves;
}
