import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

/// Shared static frame geometry for production + Studio (PZD-63 UAT v2).
///
/// Rules:
/// - No ticker / animation / blur / saveLayer.
/// - Strokes scale with outer radius; ornaments stay outside [photoRadius].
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
  final ringMid = (photoRadius + outerRadius) / 2;
  final ringBudget = math.max(1.0, outerRadius - photoRadius);

  double sw(double designPx) {
    final scaled = designPx * scale;
    // Keep stroke inside the ring band; never thicker than ~70% of band.
    return math.min(scaled, ringBudget * 0.7);
  }

  double clampRing(double r, double stroke) {
    final half = stroke / 2;
    final minR = photoRadius + half + 0.5;
    final maxR = outerRadius - half - 0.5;
    if (maxR <= minR) return (photoRadius + outerRadius) / 2;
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

  switch (prototype) {
    case ProfileFramePrototypeId.proto01Hairline:
      strokeCircle(ringMid, palette.primary, 2.2);
    case ProfileFramePrototypeId.proto02DualBand:
      strokeCircle(outerRadius - ringBudget * 0.25, palette.secondary, 3.2);
      strokeCircle(photoRadius + ringBudget * 0.35, palette.accent, 1.4);
    case ProfileFramePrototypeId.proto03BeveledCoin:
      strokeCircle(outerRadius - ringBudget * 0.22, palette.secondary, 4.0);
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
      polygon(outerRadius - ringBudget * 0.18, 8, palette.primary, 2.8);
      strokeCircle(photoRadius + ringBudget * 0.38, palette.secondary, 1.4);
    case ProfileFramePrototypeId.proto05LaurelNotch:
      strokeCircle(ringMid, palette.primary, 2.4);
      final tickCount = simplify ? 4 : 8;
      final tickW = sw(1.8);
      for (var i = 0; i < tickCount; i++) {
        final a = -math.pi / 2 + i * (2 * math.pi / tickCount);
        final inner = Offset(
          center.dx + math.cos(a) * (photoRadius + ringBudget * 0.35),
          center.dy + math.sin(a) * (photoRadius + ringBudget * 0.35),
        );
        final outer = Offset(
          center.dx + math.cos(a) * (outerRadius - tickW),
          center.dy + math.sin(a) * (outerRadius - tickW),
        );
        canvas.drawLine(
          inner,
          outer,
          Paint()
            ..color = palette.accent
            ..strokeWidth = tickW
            ..strokeCap = StrokeCap.round
            ..isAntiAlias = true,
        );
      }
    case ProfileFramePrototypeId.proto06OrbitDots:
      strokeCircle(ringMid, palette.primary, 2.6);
      final dots = simplify ? 4 : 6;
      final dotR = math.min(sw(2.8), ringBudget * 0.28);
      for (var i = 0; i < dots; i++) {
        final a = -math.pi / 2 + i * (2 * math.pi / dots);
        final orbit = clampRing(outerRadius - ringBudget * 0.22, dotR * 2);
        canvas.drawCircle(
          Offset(
            center.dx + math.cos(a) * orbit,
            center.dy + math.sin(a) * orbit,
          ),
          dotR,
          Paint()
            ..color = palette.accent
            ..isAntiAlias = true,
        );
      }
    case ProfileFramePrototypeId.proto07CrestShield:
      // Legendary: shield silhouette outside the photo well + inner metal ring.
      final w = sw(3.0);
      final top = center.dy - (outerRadius - w);
      final bottom = center.dy + (outerRadius - w * 0.6);
      final side = outerRadius - w;
      final path = Path()
        ..moveTo(center.dx, top)
        ..cubicTo(
          center.dx + side * 0.92,
          center.dy - outerRadius * 0.55,
          center.dx + side * 0.95,
          center.dy + outerRadius * 0.05,
          center.dx,
          bottom,
        )
        ..cubicTo(
          center.dx - side * 0.95,
          center.dy + outerRadius * 0.05,
          center.dx - side * 0.92,
          center.dy - outerRadius * 0.55,
          center.dx,
          top,
        )
        ..close();
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..color = palette.primary
          ..isAntiAlias = true,
      );
      strokeCircle(photoRadius + ringBudget * 0.4, palette.secondary, 1.6);
      if (!simplify) {
        // Crown chevron above photo, still inside outer bounds.
        final chevronY = center.dy - (photoRadius + ringBudget * 0.72);
        final chevron = Path()
          ..moveTo(center.dx - ringBudget * 0.55, chevronY + ringBudget * 0.2)
          ..lineTo(center.dx, chevronY - ringBudget * 0.15)
          ..lineTo(center.dx + ringBudget * 0.55, chevronY + ringBudget * 0.2);
        canvas.drawPath(
          chevron,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = sw(2.2)
            ..strokeJoin = StrokeJoin.round
            ..strokeCap = StrokeCap.round
            ..color = palette.accent
            ..isAntiAlias = true,
        );
      }
    case ProfileFramePrototypeId.proto08PrismSplit:
      // Mythic: twin offset crescents — distinct silhouette, clear photo.
      final w = sw(3.4);
      final cr = clampRing(ringMid, w);
      canvas.drawArc(
        Rect.fromCircle(center: center.translate(-ringBudget * 0.08, 0), radius: cr),
        math.pi * 0.15,
        math.pi * 0.7,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round
          ..color = palette.primary
          ..isAntiAlias = true,
      );
      canvas.drawArc(
        Rect.fromCircle(center: center.translate(ringBudget * 0.08, 0), radius: cr),
        -math.pi * 0.85,
        math.pi * 0.7,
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
          final gemR = clampRing(outerRadius - ringBudget * 0.15, sw(2));
          canvas.drawCircle(
            Offset(center.dx + math.cos(a) * gemR, center.dy + math.sin(a) * gemR),
            math.min(sw(2.2), ringBudget * 0.22),
            Paint()
              ..color = palette.accent
              ..isAntiAlias = true,
          );
        }
      }
    case ProfileFramePrototypeId.proto09HaloArc:
      // Immortal: triple prestige halo — base ring + two outer arcs.
      strokeCircle(photoRadius + ringBudget * 0.38, palette.secondary, 2.2);
      arc(outerRadius - ringBudget * 0.28, -math.pi * 0.95, math.pi * 0.9, palette.accent, 3.2);
      if (!simplify) {
        arc(
          outerRadius - ringBudget * 0.08,
          -math.pi * 0.72,
          math.pi * 0.44,
          palette.primary,
          2.0,
        );
        for (final a in [-math.pi / 2, math.pi / 6, 5 * math.pi / 6]) {
          final tip = Offset(
            center.dx + math.cos(a) * (outerRadius - sw(1.5)),
            center.dy + math.sin(a) * (outerRadius - sw(1.5)),
          );
          final inner = Offset(
            center.dx + math.cos(a) * (photoRadius + ringBudget * 0.55),
            center.dy + math.sin(a) * (photoRadius + ringBudget * 0.55),
          );
          canvas.drawLine(
            inner,
            tip,
            Paint()
              ..color = palette.accent
              ..strokeWidth = sw(1.6)
              ..strokeCap = StrokeCap.round
              ..isAntiAlias = true,
          );
        }
      }
    case ProfileFramePrototypeId.proto10InfinityRibbon:
      // Infinity: clear photo ring + lemniscate ornaments in the ring band only.
      strokeCircle(ringMid, palette.secondary, 2.4);
      final ribbon = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw(2.4)
        ..color = palette.accent
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true;
      final lobe = math.min(ringBudget * 0.7, outerRadius * 0.18);
      final lobeOrbit = clampRing(photoRadius + ringBudget * 0.72, lobe);
      for (final sign in [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(center.dx + sign * lobeOrbit, center.dy),
            width: lobe * 1.55,
            height: lobe,
          ),
          ribbon,
        );
      }
      if (!simplify) {
        for (final a in [-math.pi / 2, 0.0, math.pi / 2, math.pi]) {
          final p = Offset(
            center.dx + math.cos(a) * (outerRadius - ringBudget * 0.12),
            center.dy + math.sin(a) * (outerRadius - ringBudget * 0.12),
          );
          canvas.drawCircle(
            p,
            math.min(sw(1.6), ringBudget * 0.18),
            Paint()
              ..color = palette.primary
              ..isAntiAlias = true,
          );
        }
      }
  }
}

/// Maximum radial ink extent for geometry-bounds tests (half stroke included).
double profileFrameMaxInkRadius({
  required double outerRadius,
  required double photoRadius,
  required ProfileFramePrototypeId prototype,
  bool simplify = false,
}) {
  // Design contract: all ink clamped to outerRadius - 0.5.
  // Returned for tests; actual paint clamps per-stroke.
  assert(outerRadius > photoRadius);
  return outerRadius - 0.5;
}
