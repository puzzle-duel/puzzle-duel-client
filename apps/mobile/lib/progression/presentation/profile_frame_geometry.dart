import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

/// Production/Studio shared geometry (pre-premium). Premium candidate is separate
/// until owner visual approval — see PZD-63-FRAME-GEOMETRY-CONSTRAINT.md.
///
/// Rules:
/// - No ticker / animation / blur / saveLayer.
/// - Every stroke/dot/lobe stays strictly outside [photoRadius] (clear aperture).
/// - Outermost ink is clamped inside [outerRadius].
/// - Compact layouts may drop dense ornaments (`simplify: true`).
void paintProfileFrameGeometry({
  required Canvas canvas,
  required Offset center,
  required double outerRadius,
  required double photoRadius,
  required ProfileFramePrototypeId prototype,
  required ProfileFramePrototypePalette palette,
  required bool reduceMotion,
  bool simplify = false,
}) {
  assert(outerRadius > 0);
  assert(photoRadius > 0 && photoRadius < outerRadius);
  final scale = outerRadius / 60.0;
  final ringBudget = math.max(1.0, outerRadius - photoRadius);
  final ringMid = (photoRadius + outerRadius) / 2;

  double sw(double designPx) {
    final scaled = designPx * scale;
    return math.min(scaled, ringBudget * 0.55);
  }

  /// Centerline radius for a stroke that stays in the clear ring band.
  double clampRing(double r, double stroke) {
    final half = stroke / 2;
    final minR = photoRadius + half + 1.0;
    final maxR = outerRadius - half - 1.0;
    if (maxR <= minR) return (minR + maxR) / 2;
    return r.clamp(minR, maxR);
  }

  void strokeCircle(double r, Color color, double width) {
    final w = sw(width);
    final cr = clampRing(r, w);
    canvas.drawCircle(
      center,
      cr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = color
        ..isAntiAlias = true,
    );
  }

  void arc(double r, double start, double sweep, Color color, double width) {
    final w = sw(width);
    final cr = clampRing(r, w);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: cr),
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = color
        ..isAntiAlias = true,
    );
  }

  void polygon(double r, int sides, Color color, double width, {double rot = 0}) {
    final w = sw(width);
    final cr = clampRing(r, w);
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final a = rot - math.pi / 2 + i * (2 * math.pi / sides);
      final p = Offset(
        center.dx + math.cos(a) * cr,
        center.dy + math.sin(a) * cr,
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
        ..strokeWidth = w
        ..color = color
        ..isAntiAlias = true,
    );
  }

  void filledDot(double orbitR, double a, double designDot, Color color) {
    final dotR = math.min(sw(designDot), ringBudget * 0.22);
    final orbit = clampRing(orbitR, dotR * 2);
    // Keep the entire disk outside the photo aperture.
    if (orbit - dotR < photoRadius + 0.75) return;
    if (orbit + dotR > outerRadius - 0.75) return;
    canvas.drawCircle(
      Offset(center.dx + math.cos(a) * orbit, center.dy + math.sin(a) * orbit),
      dotR,
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  switch (prototype) {
    case ProfileFramePrototypeId.proto01Hairline:
      strokeCircle(ringMid, palette.primary, 2.2);
    case ProfileFramePrototypeId.proto02DualBand:
      strokeCircle(outerRadius - ringBudget * 0.28, palette.secondary, 3.0);
      strokeCircle(photoRadius + ringBudget * 0.38, palette.accent, 1.4);
    case ProfileFramePrototypeId.proto03BeveledCoin:
      strokeCircle(outerRadius - ringBudget * 0.26, palette.secondary, 3.6);
      strokeCircle(photoRadius + ringBudget * 0.42, palette.primary, 2.0);
      if (!reduceMotion && !simplify) {
        arc(
          photoRadius + ringBudget * 0.42,
          -math.pi * 0.85,
          math.pi * 0.55,
          palette.accent,
          1.6,
        );
      }
    case ProfileFramePrototypeId.proto04FacetedOctagon:
      polygon(outerRadius - ringBudget * 0.22, 8, palette.primary, 2.6);
      strokeCircle(photoRadius + ringBudget * 0.4, palette.secondary, 1.4);
    case ProfileFramePrototypeId.proto05LaurelNotch:
      strokeCircle(ringMid, palette.primary, 2.2);
      final tickCount = simplify ? 4 : 8;
      final tickW = sw(1.6);
      for (var i = 0; i < tickCount; i++) {
        final a = -math.pi / 2 + i * (2 * math.pi / tickCount);
        final innerR = clampRing(photoRadius + ringBudget * 0.4, tickW);
        final outerR = clampRing(outerRadius - ringBudget * 0.12, tickW);
        canvas.drawLine(
          Offset(center.dx + math.cos(a) * innerR, center.dy + math.sin(a) * innerR),
          Offset(center.dx + math.cos(a) * outerR, center.dy + math.sin(a) * outerR),
          Paint()
            ..color = palette.accent
            ..strokeWidth = tickW
            ..strokeCap = StrokeCap.round
            ..isAntiAlias = true,
        );
      }
    case ProfileFramePrototypeId.proto06OrbitDots:
      strokeCircle(ringMid, palette.primary, 2.4);
      final dots = simplify ? 4 : 6;
      for (var i = 0; i < dots; i++) {
        final a = -math.pi / 2 + i * (2 * math.pi / dots);
        filledDot(outerRadius - ringBudget * 0.28, a, 2.6, palette.accent);
      }
    case ProfileFramePrototypeId.proto07CrestShield:
      // Legendary: shield silhouette sampled entirely in the ring band.
      final w = sw(2.8);
      final innerR = photoRadius + w / 2 + 1.25;
      final outerR = outerRadius - w / 2 - 1.25;
      if (outerR > innerR) {
        final path = Path();
        const samples = 48;
        for (var i = 0; i <= samples; i++) {
          final t = i / samples;
          final a = -math.pi / 2 + t * 2 * math.pi;
          // Radius morph: flatter top, side bulge, pointed bottom — still in band.
          final morph = 0.55 +
              0.45 *
                  (0.55 +
                      0.45 * math.cos(a * 2).clamp(-1.0, 1.0) * 0.35 +
                      (a.abs() > 2.2 ? 0.25 : 0.0));
          final r = innerR + (outerR - innerR) * morph.clamp(0.0, 1.0);
          final p = Offset(
            center.dx + math.cos(a) * r,
            center.dy + math.sin(a) * r,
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
            ..strokeWidth = w
            ..color = palette.primary
            ..isAntiAlias = true,
        );
      }
      strokeCircle(photoRadius + ringBudget * 0.42, palette.secondary, 1.5);
      if (!simplify) {
        final chevronW = sw(2.0);
        final crownR = clampRing(photoRadius + ringBudget * 0.72, chevronW);
        final y = center.dy - crownR;
        final half = ringBudget * 0.42;
        final chevron = Path()
          ..moveTo(center.dx - half, y + ringBudget * 0.18)
          ..lineTo(center.dx, y - ringBudget * 0.08)
          ..lineTo(center.dx + half, y + ringBudget * 0.18);
        canvas.drawPath(
          chevron,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = chevronW
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round
            ..color = palette.accent
            ..isAntiAlias = true,
        );
      }
    case ProfileFramePrototypeId.proto08PrismSplit:
      final w = sw(3.0);
      final cr = clampRing(ringMid, w);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: cr),
        math.pi * 0.12,
        math.pi * 0.76,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = palette.primary
          ..isAntiAlias = true,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: cr),
        -math.pi * 0.88,
        math.pi * 0.76,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = palette.secondary
          ..isAntiAlias = true,
      );
      if (!simplify) {
        for (final a in [-math.pi / 4, math.pi / 4]) {
          filledDot(outerRadius - ringBudget * 0.22, a, 2.2, palette.accent);
        }
      }
    case ProfileFramePrototypeId.proto09HaloArc:
      strokeCircle(photoRadius + ringBudget * 0.4, palette.secondary, 2.0);
      arc(outerRadius - ringBudget * 0.3, -math.pi * 0.95, math.pi * 0.9, palette.accent, 2.8);
      if (!simplify) {
        arc(
          outerRadius - ringBudget * 0.12,
          -math.pi * 0.72,
          math.pi * 0.44,
          palette.primary,
          1.8,
        );
        final tickW = sw(1.5);
        for (final a in [-math.pi / 2, math.pi / 6, 5 * math.pi / 6]) {
          final tipR = clampRing(outerRadius - ringBudget * 0.08, tickW);
          final innerR = clampRing(photoRadius + ringBudget * 0.55, tickW);
          canvas.drawLine(
            Offset(center.dx + math.cos(a) * innerR, center.dy + math.sin(a) * innerR),
            Offset(center.dx + math.cos(a) * tipR, center.dy + math.sin(a) * tipR),
            Paint()
              ..color = palette.accent
              ..strokeWidth = tickW
              ..strokeCap = StrokeCap.round
              ..isAntiAlias = true,
          );
        }
      }
    case ProfileFramePrototypeId.proto10InfinityRibbon:
      strokeCircle(ringMid, palette.secondary, 2.2);
      final ribbonW = sw(2.2);
      // Fit lobes fully inside the ring band (no photo intersection).
      var lobe = math.min(ringBudget * 0.48, outerRadius * 0.14);
      for (var attempt = 0; attempt < 6; attempt++) {
        final halfW = lobe * 1.45 / 2;
        final minDist = photoRadius + halfW + 1.0;
        final maxDist = outerRadius - halfW - 1.0;
        if (maxDist >= minDist && lobe >= 1.0) {
          final orbit = (minDist + maxDist) / 2;
          final ribbon = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = ribbonW
            ..color = palette.accent
            ..strokeCap = StrokeCap.round
            ..isAntiAlias = true;
          for (final sign in [-1.0, 1.0]) {
            canvas.drawOval(
              Rect.fromCenter(
                center: Offset(center.dx + sign * orbit, center.dy),
                width: lobe * 1.45,
                height: lobe * 0.9,
              ),
              ribbon,
            );
          }
          break;
        }
        lobe *= 0.82;
      }
      if (!simplify) {
        for (final a in [-math.pi / 2, 0.0, math.pi / 2, math.pi]) {
          filledDot(outerRadius - ringBudget * 0.18, a, 1.6, palette.primary);
        }
      }
  }
}
