import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

/// Production profile photo frame geometry (PZD-63).
///
/// Each [ProfileFrameTier] maps to one prototype geometry (distinct silhouette).
/// Outer paint radius is normalized so every tier shares the same footprint.
final class ProfileFramePainter extends CustomPainter {
  ProfileFramePainter({
    required this.tier,
    required this.reduceMotion,
  });

  final ProfileFrameTier tier;
  final bool reduceMotion;

  static ProfileFramePrototypeId prototypeForTier(ProfileFrameTier tier) =>
      switch (tier) {
        ProfileFrameTier.neutral => ProfileFramePrototypeId.proto01Hairline,
        ProfileFrameTier.bronze => ProfileFramePrototypeId.proto02DualBand,
        ProfileFrameTier.silver => ProfileFramePrototypeId.proto03BeveledCoin,
        ProfileFrameTier.gold => ProfileFramePrototypeId.proto04FacetedOctagon,
        ProfileFrameTier.platinum => ProfileFramePrototypeId.proto05LaurelNotch,
        ProfileFrameTier.diamond => ProfileFramePrototypeId.proto06OrbitDots,
        ProfileFrameTier.legendary => ProfileFramePrototypeId.proto07CrestShield,
        ProfileFrameTier.mythic => ProfileFramePrototypeId.proto08PrismSplit,
        ProfileFrameTier.immortal => ProfileFramePrototypeId.proto09HaloArc,
        ProfileFrameTier.infinity => ProfileFramePrototypeId.proto10InfinityRibbon,
      };

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    final palette = ProfileFramePrototypePalette.forTier(tier);
    final prototype = prototypeForTier(tier);
    _paintGeometry(canvas, center, radius, prototype, palette);
  }

  void _paintGeometry(
    Canvas canvas,
    Offset center,
    double radius,
    ProfileFramePrototypeId prototype,
    ProfileFramePrototypePalette palette,
  ) {
    switch (prototype) {
      case ProfileFramePrototypeId.proto01Hairline:
        _strokeCircle(canvas, center, radius * 0.92, palette.primary, 2.5);
      case ProfileFramePrototypeId.proto02DualBand:
        _strokeCircle(canvas, center, radius * 0.94, palette.secondary, 5);
        _strokeCircle(canvas, center, radius * 0.86, palette.accent, 1.5);
      case ProfileFramePrototypeId.proto03BeveledCoin:
        _strokeCircle(canvas, center, radius * 0.94, palette.secondary, 7);
        _strokeCircle(canvas, center, radius * 0.90, palette.primary, 3);
        if (!reduceMotion) {
          _arc(
            canvas,
            center,
            radius * 0.90,
            -math.pi * 0.85,
            math.pi * 0.55,
            palette.accent,
            2,
          );
        }
      case ProfileFramePrototypeId.proto04FacetedOctagon:
        _polygon(canvas, center, radius * 0.95, 8, palette.primary, 3.5);
        _strokeCircle(canvas, center, radius * 0.78, palette.secondary, 1.5);
      case ProfileFramePrototypeId.proto05LaurelNotch:
        _strokeCircle(canvas, center, radius * 0.88, palette.primary, 3);
        for (var i = 0; i < 8; i++) {
          final a = -math.pi / 2 + i * (math.pi / 4);
          final inner = Offset(
            center.dx + math.cos(a) * radius * 0.88,
            center.dy + math.sin(a) * radius * 0.88,
          );
          final outer = Offset(
            center.dx + math.cos(a) * radius * 0.98,
            center.dy + math.sin(a) * radius * 0.98,
          );
          canvas.drawLine(
            inner,
            outer,
            Paint()
              ..color = palette.accent
              ..strokeWidth = 2.2
              ..strokeCap = StrokeCap.round,
          );
        }
      case ProfileFramePrototypeId.proto06OrbitDots:
        _strokeCircle(canvas, center, radius * 0.82, palette.primary, 3);
        for (var i = 0; i < 6; i++) {
          final a = -math.pi / 2 + i * (math.pi / 3);
          canvas.drawCircle(
            Offset(
              center.dx + math.cos(a) * radius * 0.94,
              center.dy + math.sin(a) * radius * 0.94,
            ),
            radius * 0.055,
            Paint()..color = palette.accent,
          );
        }
      case ProfileFramePrototypeId.proto07CrestShield:
        final path = Path()
          ..moveTo(center.dx, center.dy - radius * 0.95)
          ..cubicTo(
            center.dx + radius * 0.85,
            center.dy - radius * 0.75,
            center.dx + radius * 0.88,
            center.dy + radius * 0.15,
            center.dx,
            center.dy + radius * 0.98,
          )
          ..cubicTo(
            center.dx - radius * 0.88,
            center.dy + radius * 0.15,
            center.dx - radius * 0.85,
            center.dy - radius * 0.75,
            center.dx,
            center.dy - radius * 0.95,
          )
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5
            ..color = palette.primary,
        );
        _strokeCircle(canvas, center, radius * 0.72, palette.secondary, 1.5);
      case ProfileFramePrototypeId.proto08PrismSplit:
        final rect = Rect.fromCircle(center: center, radius: radius * 0.92);
        canvas.drawArc(
          rect,
          math.pi,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = palette.primary,
        );
        canvas.drawArc(
          rect,
          0,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = palette.secondary,
        );
      case ProfileFramePrototypeId.proto09HaloArc:
        _strokeCircle(canvas, center, radius * 0.86, palette.secondary, 3);
        _arc(
          canvas,
          center,
          radius * 0.96,
          -math.pi * 0.95,
          math.pi * 0.9,
          palette.accent,
          4,
        );
      case ProfileFramePrototypeId.proto10InfinityRibbon:
        _strokeCircle(canvas, center, radius * 0.84, palette.secondary, 2.5);
        final ribbon = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..color = palette.accent
          ..strokeCap = StrokeCap.round;
        for (final sign in [-1.0, 1.0]) {
          final c = Offset(center.dx + sign * radius * 0.22, center.dy);
          canvas.drawOval(
            Rect.fromCenter(
              center: c,
              width: radius * 0.42,
              height: radius * 0.28,
            ),
            ribbon,
          );
        }
    }
  }

  void _strokeCircle(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double width,
  ) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  void _arc(
    Canvas canvas,
    Offset center,
    double radius,
    double start,
    double sweep,
    Color color,
    double width,
  ) {
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  void _polygon(
    Canvas canvas,
    Offset center,
    double radius,
    int sides,
    Color color,
    double width,
  ) {
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final a = -math.pi / 2 + i * (2 * math.pi / sides);
      final p = Offset(
        center.dx + math.cos(a) * radius,
        center.dy + math.sin(a) * radius,
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant ProfileFramePainter oldDelegate) =>
      oldDelegate.tier != tier || oldDelegate.reduceMotion != reduceMotion;
}