import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

/// PZD-63 V3 **candidate** prestige frame geometry (not production-wired).
///
/// Constraints (binding until owner revises footprints):
/// - Photo wells 104 / 28; outer 120 / 36.
/// - All ink stays outside [photoRadius]; outermost ink inside [outerRadius].
/// - Static only — no ticker, blur, saveLayer, or continuous glow.
/// - CONTACT_SHEET_V2 is rejected; do not treat this as approved until owner UAT.
void paintProfileFrameGeometryV3({
  required Canvas canvas,
  required Offset center,
  required double outerRadius,
  required double photoRadius,
  required ProfileFrameTier tier,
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

  void diamondTick(double orbitR, double a, double designSize, Color color) {
    final size = math.min(sw(designSize), ringBudget * 0.35);
    final orbit = clampRing(orbitR, size);
    if (orbit - size < photoRadius + 0.75) return;
    if (orbit + size > outerRadius - 0.75) return;
    final c = Offset(
      center.dx + math.cos(a) * orbit,
      center.dy + math.sin(a) * orbit,
    );
    final path = Path()
      ..moveTo(c.dx, c.dy - size)
      ..lineTo(c.dx + size * 0.65, c.dy)
      ..lineTo(c.dx, c.dy + size)
      ..lineTo(c.dx - size * 0.65, c.dy)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.fill
        ..color = color
        ..isAntiAlias = true,
    );
  }

  switch (tier) {
    case ProfileFrameTier.neutral:
      // Matte single hairline — starter identity, minimal metal.
      strokeCircle(ringMid, palette.primary, 1.8);

    case ProfileFrameTier.bronze:
      // Warm dual band + hex rivet notches (readable at compact).
      strokeCircle(outerRadius - ringBudget * 0.22, palette.secondary, 3.2);
      strokeCircle(photoRadius + ringBudget * 0.36, palette.accent, 1.5);
      final rivets = simplify ? 4 : 6;
      for (var i = 0; i < rivets; i++) {
        final a = -math.pi / 2 + i * (2 * math.pi / rivets);
        filledDot(outerRadius - ringBudget * 0.22, a, 1.8, palette.primary);
      }

    case ProfileFrameTier.silver:
      // Thick beveled coin + specular highlight (reduceMotion drops highlight).
      strokeCircle(outerRadius - ringBudget * 0.24, palette.secondary, 4.0);
      strokeCircle(photoRadius + ringBudget * 0.4, palette.primary, 1.8);
      if (!reduceMotion) {
        arc(
          photoRadius + ringBudget * 0.4,
          -math.pi * 0.9,
          math.pi * 0.5,
          palette.accent,
          1.7,
        );
      }

    case ProfileFrameTier.gold:
      // Faceted hex outer (distinct from silver's round coin) + inner rail.
      polygon(outerRadius - ringBudget * 0.2, 6, palette.primary, 2.8);
      strokeCircle(photoRadius + ringBudget * 0.38, palette.secondary, 1.6);
      if (!simplify) {
        polygon(
          outerRadius - ringBudget * 0.2,
          6,
          palette.accent,
          1.1,
          rot: math.pi / 6,
        );
      }

    case ProfileFrameTier.platinum:
      // Twin parallel rails + cardinal diamond ticks.
      strokeCircle(outerRadius - ringBudget * 0.18, palette.primary, 1.6);
      strokeCircle(photoRadius + ringBudget * 0.34, palette.secondary, 1.6);
      final ticks = simplify ? const [ -math.pi / 2, math.pi / 2] : const [
        -math.pi / 2,
        0.0,
        math.pi / 2,
        math.pi,
      ];
      for (final a in ticks) {
        diamondTick(ringMid, a, 2.4, palette.accent);
      }

    case ProfileFrameTier.diamond:
      // Crystalline hex + orbit facet gems (icy, not purple).
      polygon(outerRadius - ringBudget * 0.18, 6, palette.primary, 2.4);
      strokeCircle(photoRadius + ringBudget * 0.36, palette.secondary, 1.5);
      final gems = simplify ? 3 : 6;
      for (var i = 0; i < gems; i++) {
        final a = -math.pi / 2 + i * (2 * math.pi / gems);
        diamondTick(outerRadius - ringBudget * 0.18, a, 2.0, palette.accent);
      }

    case ProfileFrameTier.legendary:
      // Heraldic pointed shield silhouette entirely in the ring band.
      final w = sw(2.6);
      final innerR = photoRadius + w / 2 + 1.2;
      final outerR = outerRadius - w / 2 - 1.2;
      if (outerR > innerR) {
        final path = Path();
        // Top flat → side bulge → pointed tip at bottom.
        final samples = [
          (a: -math.pi * 0.72, t: 0.72),
          (a: -math.pi * 0.35, t: 0.95),
          (a: 0.0, t: 1.0),
          (a: math.pi * 0.35, t: 0.95),
          (a: math.pi * 0.72, t: 0.72),
          (a: math.pi * 0.92, t: 0.55),
          (a: math.pi, t: 0.35), // tip
          (a: -math.pi * 0.92, t: 0.55),
        ];
        for (var i = 0; i < samples.length; i++) {
          final s = samples[i];
          final r = innerR + (outerR - innerR) * s.t;
          final p = Offset(
            center.dx + math.cos(s.a) * r,
            center.dy + math.sin(s.a) * r,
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
            ..strokeJoin = StrokeJoin.round
            ..color = palette.primary
            ..isAntiAlias = true,
        );
      }
      strokeCircle(photoRadius + ringBudget * 0.4, palette.secondary, 1.4);
      if (!simplify) {
        final chevronW = sw(2.0);
        final crownR = clampRing(photoRadius + ringBudget * 0.78, chevronW);
        final y = center.dy - crownR;
        final half = ringBudget * 0.38;
        final chevron = Path()
          ..moveTo(center.dx - half, y + ringBudget * 0.16)
          ..lineTo(center.dx, y - ringBudget * 0.1)
          ..lineTo(center.dx + half, y + ringBudget * 0.16);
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

    case ProfileFrameTier.mythic:
      // Twin outward crescents (left/right) + apex gems — readable vs legendary.
      final w = sw(2.8);
      final cr = clampRing(ringMid, w);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: cr),
        math.pi * 0.55,
        math.pi * 0.9,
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
        -math.pi * 0.45,
        math.pi * 0.9,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = palette.secondary
          ..isAntiAlias = true,
      );
      if (!simplify) {
        filledDot(outerRadius - ringBudget * 0.2, -math.pi / 2, 2.2, palette.accent);
        filledDot(outerRadius - ringBudget * 0.2, math.pi / 2, 2.2, palette.accent);
      }

    case ProfileFrameTier.immortal:
      // Triple halo arcs + three radial flares.
      strokeCircle(photoRadius + ringBudget * 0.36, palette.secondary, 1.8);
      arc(outerRadius - ringBudget * 0.32, -math.pi * 0.95, math.pi * 0.9, palette.accent, 2.6);
      if (!simplify) {
        arc(
          outerRadius - ringBudget * 0.14,
          -math.pi * 0.7,
          math.pi * 0.4,
          palette.primary,
          1.6,
        );
      }
      final flareAngles = simplify
          ? const [-math.pi / 2]
          : const [-math.pi / 2, math.pi / 6, 5 * math.pi / 6];
      final tickW = sw(1.5);
      for (final a in flareAngles) {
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

    case ProfileFrameTier.infinity:
      // Clear ring + horizontal lemniscate lobes fully in the band.
      strokeCircle(ringMid, palette.secondary, 2.0);
      final ribbonW = sw(2.2);
      var lobe = math.min(ringBudget * 0.46, outerRadius * 0.13);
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
                height: lobe * 0.88,
              ),
              ribbon,
            );
          }
          break;
        }
        lobe *= 0.82;
      }
      if (!simplify && !reduceMotion) {
        for (final a in [-math.pi / 2, 0.0, math.pi / 2, math.pi]) {
          filledDot(outerRadius - ringBudget * 0.16, a, 1.5, palette.primary);
        }
      }
  }
}
