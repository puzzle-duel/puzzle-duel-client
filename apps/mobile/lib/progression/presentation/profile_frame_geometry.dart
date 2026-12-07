import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

/// Production prestige frame geometry (PZD-63 premium hybrid CustomPainter).
///
/// Matches concept material language (metal bevel, crystal, heraldic silhouettes)
/// while locking photo **104/28** and outer **120/36**. All ink stays in the
/// ring band outside [photoRadius]. Shared by profile / public / preview /
/// leaderboard / Studio.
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
  final ringBudget = math.max(1.0, outerRadius - photoRadius);
  final scale = outerRadius / 60.0;

  // One bounded saveLayer so a final aperture punch can guarantee a clear
  // photo well even when metallic AA would otherwise bleed inward.
  final layerBounds = Rect.fromCircle(center: center, radius: outerRadius + 2);
  canvas.saveLayer(layerBounds, Paint());

  double sw(double designPx) => math.min(designPx * scale, ringBudget * 0.62);

  double clampRing(double r, double stroke) {
    final half = stroke / 2;
    final minR = photoRadius + half + 1.0;
    final maxR = outerRadius - half - 1.0;
    if (maxR <= minR) return (minR + maxR) / 2;
    return r.clamp(minR, maxR);
  }

  Rect bandRect(double inner, double outer) => Rect.fromCircle(
        center: center,
        radius: (inner + outer) / 2,
      );

  Paint metalStroke({
    required double width,
    required double innerR,
    required double outerR,
  }) {
    final bounds = bandRect(innerR, outerR);
    return Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..shader = ui.Gradient.linear(
        Offset(bounds.left, bounds.top),
        Offset(bounds.right, bounds.bottom),
        [
          palette.accent,
          palette.primary,
          palette.secondary,
          palette.accent,
        ],
        const [0.0, 0.35, 0.7, 1.0],
      )
      ..isAntiAlias = true;
  }

  Paint metalFill(Rect bounds) => Paint()
    ..shader = ui.Gradient.linear(
      Offset(bounds.left, bounds.top),
      Offset(bounds.right, bounds.bottom),
      [
        palette.accent,
        palette.primary,
        palette.secondary,
        palette.primary,
      ],
      const [0.0, 0.32, 0.68, 1.0],
    )
    ..isAntiAlias = true;

  /// Filled annulus between [inner] and [outer] (both absolute radii).
  /// Hard-clips so metallic fills never AA-bleed into the photo aperture.
  void fillAnnulus(double inner, double outer, {Paint? paint}) {
    final lo = inner.clamp(photoRadius + 1.5, outerRadius - 0.75);
    final hi = outer.clamp(lo + 0.5, outerRadius - 0.5);
    if (hi <= lo) return;
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: center, radius: hi))
      ..addOval(Rect.fromCircle(center: center, radius: lo));
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(
      path,
      paint ?? metalFill(Rect.fromCircle(center: center, radius: hi)),
    );
    canvas.restore();
  }

  void bevelHighlight(double r, double width) {
    if (reduceMotion) return;
    final w = sw(width);
    final cr = clampRing(r, w);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: cr),
      -math.pi * 0.95,
      math.pi * 0.55,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..strokeCap = StrokeCap.round
        ..color = palette.accent.withValues(alpha: 0.85)
        ..isAntiAlias = true,
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: cr),
      math.pi * 0.15,
      math.pi * 0.55,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.85
        ..strokeCap = StrokeCap.round
        ..color = palette.secondary.withValues(alpha: 0.7)
        ..isAntiAlias = true,
    );
  }

  void strokeMetalRing(double r, double width) {
    final w = sw(width);
    final cr = clampRing(r, w);
    canvas.drawCircle(
      center,
      cr,
      metalStroke(
        width: w,
        innerR: photoRadius,
        outerR: outerRadius,
      ),
    );
  }

  void polygonMetal(double r, int sides, double width, {double rot = 0}) {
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
      metalStroke(width: w, innerR: photoRadius, outerR: outerRadius),
    );
  }

  void gem(double orbitR, double a, double designSize) {
    final size = math.min(sw(designSize), ringBudget * 0.32);
    final orbit = clampRing(orbitR, size);
    if (orbit - size < photoRadius + 0.75) return;
    if (orbit + size > outerRadius - 0.75) return;
    final c = Offset(
      center.dx + math.cos(a) * orbit,
      center.dy + math.sin(a) * orbit,
    );
    final path = Path()
      ..moveTo(c.dx, c.dy - size)
      ..lineTo(c.dx + size * 0.7, c.dy)
      ..lineTo(c.dx, c.dy + size)
      ..lineTo(c.dx - size * 0.7, c.dy)
      ..close();
    final bounds = path.getBounds();
    canvas.drawPath(path, metalFill(bounds));
    if (!reduceMotion) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(0.6, size * 0.12)
          ..color = palette.accent.withValues(alpha: 0.9)
          ..isAntiAlias = true,
      );
    }
  }

  void rivet(double orbitR, double a, double designDot) {
    final dotR = math.min(sw(designDot), ringBudget * 0.2);
    final orbit = clampRing(orbitR, dotR * 2);
    if (orbit - dotR < photoRadius + 0.75) return;
    if (orbit + dotR > outerRadius - 0.75) return;
    final c = Offset(
      center.dx + math.cos(a) * orbit,
      center.dy + math.sin(a) * orbit,
    );
    canvas.drawCircle(
      c,
      dotR,
      metalFill(Rect.fromCircle(center: c, radius: dotR)),
    );
    if (!reduceMotion) {
      canvas.drawCircle(
        c.translate(-dotR * 0.25, -dotR * 0.25),
        dotR * 0.35,
        Paint()..color = palette.accent.withValues(alpha: 0.75),
      );
    }
  }

  void starFlare(double a, double designLen) {
    final tickW = sw(1.6);
    final tipR = clampRing(outerRadius - ringBudget * 0.06, tickW);
    final innerR = clampRing(photoRadius + ringBudget * 0.5, tickW);
    final lenScale = (designLen * scale).clamp(0.6, 1.4);
    final mid = Offset(
      center.dx + math.cos(a) * ((innerR + tipR) / 2),
      center.dy + math.sin(a) * ((innerR + tipR) / 2),
    );
    final along = Offset(math.cos(a), math.sin(a));
    final perp = Offset(-along.dy, along.dx);
    final half = (tipR - innerR) * 0.5 * lenScale;
    final arm = ringBudget * 0.18;
    final path = Path()
      ..moveTo(mid.dx + along.dx * half, mid.dy + along.dy * half)
      ..lineTo(mid.dx + perp.dx * arm, mid.dy + perp.dy * arm)
      ..lineTo(mid.dx - along.dx * half, mid.dy - along.dy * half)
      ..lineTo(mid.dx - perp.dx * arm, mid.dy - perp.dy * arm)
      ..close();
    canvas.drawPath(path, metalFill(path.getBounds()));
  }

  // Map prototype ids to distinct premium silhouettes (tier order).
  switch (prototype) {
    case ProfileFramePrototypeId.proto01Hairline:
      // Neutral — matte thin metal with soft bevel.
      fillAnnulus(
        photoRadius + ringBudget * 0.28,
        outerRadius - ringBudget * 0.18,
      );
      strokeMetalRing(photoRadius + ringBudget * 0.55, 1.4);
      bevelHighlight(photoRadius + ringBudget * 0.55, 1.2);

    case ProfileFramePrototypeId.proto02DualBand:
      // Bronze — dual band + rivets.
      fillAnnulus(
        photoRadius + ringBudget * 0.18,
        outerRadius - ringBudget * 0.12,
      );
      strokeMetalRing(photoRadius + ringBudget * 0.42, 1.5);
      strokeMetalRing(outerRadius - ringBudget * 0.28, 2.4);
      bevelHighlight(outerRadius - ringBudget * 0.28, 1.4);
      final rivets = simplify ? 6 : 10;
      for (var i = 0; i < rivets; i++) {
        final a = -math.pi / 2 + i * (2 * math.pi / rivets);
        rivet(outerRadius - ringBudget * 0.28, a, 2.0);
      }

    case ProfileFramePrototypeId.proto03BeveledCoin:
      // Silver — thick cushion bevel coin.
      fillAnnulus(
        photoRadius + ringBudget * 0.16,
        outerRadius - ringBudget * 0.1,
      );
      strokeMetalRing(outerRadius - ringBudget * 0.22, 3.6);
      strokeMetalRing(photoRadius + ringBudget * 0.38, 1.8);
      bevelHighlight(outerRadius - ringBudget * 0.22, 2.0);

    case ProfileFramePrototypeId.proto04FacetedOctagon:
      // Gold — faceted octagon outer + circular inner rail.
      fillAnnulus(
        photoRadius + ringBudget * 0.22,
        outerRadius - ringBudget * 0.14,
      );
      polygonMetal(outerRadius - ringBudget * 0.16, 8, 3.0);
      strokeMetalRing(photoRadius + ringBudget * 0.38, 1.7);
      bevelHighlight(photoRadius + ringBudget * 0.38, 1.3);
      if (!simplify) {
        polygonMetal(outerRadius - ringBudget * 0.16, 8, 1.2, rot: math.pi / 8);
      }

    case ProfileFramePrototypeId.proto05LaurelNotch:
      // Platinum — twin rails + cardinal diamond gems.
      fillAnnulus(
        photoRadius + ringBudget * 0.2,
        outerRadius - ringBudget * 0.14,
      );
      strokeMetalRing(outerRadius - ringBudget * 0.18, 1.8);
      strokeMetalRing(photoRadius + ringBudget * 0.34, 1.8);
      bevelHighlight(photoRadius + ringBudget * 0.55, 1.2);
      final ticks = simplify
          ? const [-math.pi / 2, math.pi / 2]
          : const [-math.pi / 2, 0.0, math.pi / 2, math.pi];
      for (final a in ticks) {
        gem((photoRadius + outerRadius) / 2, a, 2.6);
      }

    case ProfileFramePrototypeId.proto06OrbitDots:
      // Diamond — crystal hex + orbit gems (icy cyan, not badge-purple).
      fillAnnulus(
        photoRadius + ringBudget * 0.2,
        outerRadius - ringBudget * 0.12,
        paint: Paint()
          ..shader = ui.Gradient.radial(
            center,
            outerRadius,
            [
              palette.accent.withValues(alpha: 0.55),
              palette.primary.withValues(alpha: 0.85),
              palette.secondary.withValues(alpha: 0.95),
            ],
            const [0.55, 0.78, 1.0],
          ),
      );
      polygonMetal(outerRadius - ringBudget * 0.14, 6, 2.8);
      strokeMetalRing(photoRadius + ringBudget * 0.36, 1.6);
      final gems = simplify ? 3 : 6;
      for (var i = 0; i < gems; i++) {
        final a = -math.pi / 2 + i * (2 * math.pi / gems);
        gem(outerRadius - ringBudget * 0.18, a, 2.2);
      }

    case ProfileFramePrototypeId.proto07CrestShield:
      // Legendary — heraldic shield in band + crown chevron.
      fillAnnulus(
        photoRadius + ringBudget * 0.22,
        outerRadius - ringBudget * 0.14,
      );
      final w = sw(2.8);
      final innerR = photoRadius + w / 2 + 1.2;
      final outerR = outerRadius - w / 2 - 1.2;
      if (outerR > innerR) {
        final path = Path();
        final samples = <({double a, double t})>[
          (a: -math.pi * 0.78, t: 0.78),
          (a: -math.pi * 0.4, t: 0.98),
          (a: 0.0, t: 1.0),
          (a: math.pi * 0.4, t: 0.98),
          (a: math.pi * 0.78, t: 0.78),
          (a: math.pi * 0.95, t: 0.5),
          (a: math.pi, t: 0.28),
          (a: -math.pi * 0.95, t: 0.5),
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
          metalStroke(width: w, innerR: photoRadius, outerR: outerRadius)
            ..strokeJoin = StrokeJoin.round,
        );
        if (!simplify) {
          canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = w * 0.45
              ..color = palette.accent.withValues(alpha: 0.55)
              ..isAntiAlias = true,
          );
        }
      }
      strokeMetalRing(photoRadius + ringBudget * 0.4, 1.5);
      if (!simplify) {
        final chevronW = sw(2.2);
        final crownR = clampRing(photoRadius + ringBudget * 0.78, chevronW);
        final y = center.dy - crownR;
        final half = ringBudget * 0.4;
        final chevron = Path()
          ..moveTo(center.dx - half, y + ringBudget * 0.18)
          ..lineTo(center.dx, y - ringBudget * 0.12)
          ..lineTo(center.dx + half, y + ringBudget * 0.18);
        canvas.drawPath(
          chevron,
          metalStroke(width: chevronW, innerR: photoRadius, outerR: outerRadius)
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round,
        );
        gem(photoRadius + ringBudget * 0.72, -math.pi / 2, 1.8);
      }

    case ProfileFramePrototypeId.proto08PrismSplit:
      // Mythic — twin crescents + apex gems.
      fillAnnulus(
        photoRadius + ringBudget * 0.24,
        outerRadius - ringBudget * 0.16,
        paint: Paint()
          ..shader = ui.Gradient.sweep(
            center,
            [
              palette.secondary.withValues(alpha: 0.35),
              palette.primary.withValues(alpha: 0.8),
              palette.accent.withValues(alpha: 0.55),
              palette.secondary.withValues(alpha: 0.35),
            ],
            const [0.0, 0.35, 0.7, 1.0],
          ),
      );
      final w = sw(3.2);
      final cr = clampRing((photoRadius + outerRadius) / 2, w);
      final crescent = metalStroke(
        width: w,
        innerR: photoRadius,
        outerR: outerRadius,
      )..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: cr),
        math.pi * 0.52,
        math.pi * 0.96,
        false,
        crescent,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: cr),
        -math.pi * 0.48,
        math.pi * 0.96,
        false,
        crescent,
      );
      if (!simplify) {
        gem(outerRadius - ringBudget * 0.2, -math.pi / 2, 2.4);
        gem(outerRadius - ringBudget * 0.2, math.pi / 2, 2.4);
      }

    case ProfileFramePrototypeId.proto09HaloArc:
      // Immortal — triple halo + cardinal star flares.
      fillAnnulus(
        photoRadius + ringBudget * 0.22,
        outerRadius - ringBudget * 0.14,
      );
      strokeMetalRing(photoRadius + ringBudget * 0.36, 1.8);
      strokeMetalRing(photoRadius + ringBudget * 0.58, 1.5);
      strokeMetalRing(outerRadius - ringBudget * 0.18, 2.2);
      bevelHighlight(outerRadius - ringBudget * 0.18, 1.4);
      final flares = simplify
          ? const [-math.pi / 2]
          : const [-math.pi / 2, 0.0, math.pi / 2, math.pi];
      for (final a in flares) {
        starFlare(a, 1.0);
      }

    case ProfileFramePrototypeId.proto10InfinityRibbon:
      // Infinity — clear metal ring + horizontal lemniscate lobes in band.
      fillAnnulus(
        photoRadius + ringBudget * 0.26,
        outerRadius - ringBudget * 0.16,
      );
      strokeMetalRing((photoRadius + outerRadius) / 2, 2.2);
      bevelHighlight((photoRadius + outerRadius) / 2, 1.3);
      final ribbonW = sw(2.6);
      var lobe = math.min(ringBudget * 0.46, outerRadius * 0.13);
      for (var attempt = 0; attempt < 6; attempt++) {
        final halfW = lobe * 1.5 / 2;
        final minDist = photoRadius + halfW + 1.0;
        final maxDist = outerRadius - halfW - 1.0;
        if (maxDist >= minDist && lobe >= 1.0) {
          final orbit = (minDist + maxDist) / 2;
          final ribbon = metalStroke(
            width: ribbonW,
            innerR: photoRadius,
            outerR: outerRadius,
          )..strokeCap = StrokeCap.round;
          for (final sign in [-1.0, 1.0]) {
            final oval = Rect.fromCenter(
              center: Offset(center.dx + sign * orbit, center.dy),
              width: lobe * 1.5,
              height: lobe * 0.92,
            );
            canvas.drawOval(oval, ribbon);
            if (!reduceMotion && !simplify) {
              canvas.drawOval(
                oval.deflate(ribbonW * 0.35),
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = math.max(0.8, ribbonW * 0.35)
                  ..color = palette.accent.withValues(alpha: 0.65)
                  ..isAntiAlias = true,
              );
            }
          }
          break;
        }
        lobe *= 0.82;
      }
  }

  // Punch the photo aperture transparent (dstOut) — production contract.
  canvas.drawCircle(
    center,
    photoRadius + 0.5,
    Paint()..blendMode = BlendMode.clear,
  );
  canvas.restore();
}

/// Tier wire → production prototype (kept for Studio / tests).
ProfileFrameTier? tierForPrototype(ProfileFramePrototypeId id) => switch (id) {
      ProfileFramePrototypeId.proto01Hairline => ProfileFrameTier.neutral,
      ProfileFramePrototypeId.proto02DualBand => ProfileFrameTier.bronze,
      ProfileFramePrototypeId.proto03BeveledCoin => ProfileFrameTier.silver,
      ProfileFramePrototypeId.proto04FacetedOctagon => ProfileFrameTier.gold,
      ProfileFramePrototypeId.proto05LaurelNotch => ProfileFrameTier.platinum,
      ProfileFramePrototypeId.proto06OrbitDots => ProfileFrameTier.diamond,
      ProfileFramePrototypeId.proto07CrestShield => ProfileFrameTier.legendary,
      ProfileFramePrototypeId.proto08PrismSplit => ProfileFrameTier.mythic,
      ProfileFramePrototypeId.proto09HaloArc => ProfileFrameTier.immortal,
      ProfileFramePrototypeId.proto10InfinityRibbon => ProfileFrameTier.infinity,
    };
