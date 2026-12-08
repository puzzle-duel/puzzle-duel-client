import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';

/// PZD-65 Heraldic prestige frames — production painter.
///
/// Binding geometry:
/// - Photo aperture stays **104 / 28** (clear, unpainted).
/// - Layout footprint stays **120 / 36**.
/// - Decorative silhouettes may extend into [paintExtent] beyond the footprint
///   so crowns, ribbons, sunrays and clasps remain readable without shrinking
///   the avatar.
///
/// Each tier has a distinct silhouette — not a recolored thin ring.
void paintProfileFrameGeometryHeraldic({
  required Canvas canvas,
  required Offset center,
  required double outerRadius,
  required double photoRadius,
  required double paintExtent,
  required ProfileFrameTier tier,
  required bool darkTheme,
  required bool reduceMotion,
  bool simplify = false,
}) {
  assert(outerRadius > 0);
  assert(photoRadius > 0 && photoRadius < outerRadius);
  assert(paintExtent >= outerRadius * 2);

  final palette = HeraldicFramePalette.forTier(tier, darkTheme: darkTheme);
  final compact = simplify;
  final scale = outerRadius / 60.0;
  final ringBudget = math.max(1.0, outerRadius - photoRadius);

  final layerBounds = Rect.fromCircle(
    center: center,
    radius: paintExtent / 2 + 2,
  );
  canvas.saveLayer(layerBounds, Paint());

  Path oval(double r) => Path()
    ..addOval(Rect.fromCircle(center: center, radius: r));

  Path evenOdd(Path outer, {double holeR = 0}) {
    final path = Path()..fillType = PathFillType.evenOdd;
    path.addPath(outer, Offset.zero);
    path.addPath(oval(holeR > 0 ? holeR : photoRadius), Offset.zero);
    return path;
  }

  Paint metalFill(Rect bounds) => Paint()
    ..shader = ui.Gradient.linear(
      Offset(bounds.left + bounds.width * 0.12, bounds.top + bounds.height * 0.04),
      Offset(bounds.right - bounds.width * 0.12, bounds.bottom - bounds.height * 0.04),
      [palette.hi, palette.mid, palette.lo],
      const [0.0, 0.42, 1.0],
    )
    ..isAntiAlias = true;

  void drawShadow(Path outer) {
    if (reduceMotion) return;
    final dx = compact ? 0.7 * scale : 1.6 * scale;
    final dy = compact ? 1.0 * scale : 2.2 * scale;
    canvas.save();
    canvas.translate(dx, dy);
    canvas.drawPath(
      evenOdd(outer, holeR: photoRadius),
      Paint()
        ..color = const Color(0x4D000000)
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  void drawFilled(Path outer) {
    final bounds = outer.getBounds();
    canvas.drawPath(evenOdd(outer), metalFill(bounds));
  }

  void drawEdge(Path outer, {double? width}) {
    final sw = width ?? (compact ? 1.1 : 1.7);
    canvas.drawPath(
      outer,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw
        ..strokeJoin = StrokeJoin.round
        ..color = palette.edge
        ..isAntiAlias = true,
    );
  }

  void drawLip() {
    final gap = compact ? 1.15 : 2.2;
    final sw = compact ? 0.9 : 1.6;
    canvas.drawCircle(
      center,
      photoRadius + gap,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = sw
        ..color = palette.lip
        ..isAntiAlias = true,
    );
  }

  void drawSpecular() {
    if (reduceMotion) return;
    final reach = compact ? 6.0 : 12.0;
    final path = _annularSector(
      center,
      photoRadius + 1.4,
      photoRadius + reach,
      206 * math.pi / 180,
      250 * math.pi / 180,
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0x6BFFFFFF)
        ..isAntiAlias = true,
    );
  }

  void caseSeal({double extra = 0}) {
    final rOut = math.min(
      photoRadius + math.max(ringBudget * 0.92, compact ? 3.2 : 7.5) + extra,
      outerRadius - 0.4,
    );
    final outer = oval(rOut);
    drawShadow(outer);
    drawFilled(outer);
    drawEdge(outer);
    drawLip();
    drawSpecular();
  }

  bool ornamentOk(Offset p, double rad) {
    final d = (p - center).distance;
    return d - rad >= photoRadius + 0.8;
  }

  Offset polar(double r, double deg) {
    final a = deg * math.pi / 180;
    return Offset(center.dx + math.cos(a) * r, center.dy + math.sin(a) * r);
  }

  Path polygon(double r, int sides, {double rotDeg = 0}) {
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final a = (rotDeg + 360 * i / sides) * math.pi / 180;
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
    return path;
  }

  Path shieldPath({
    required double top,
    required double half,
    required double shoulderY,
    required double pointY,
  }) {
    return Path()
      ..moveTo(center.dx, top)
      ..lineTo(center.dx + half, top + (compact ? 3.5 : 12) * scale)
      ..lineTo(center.dx + half, shoulderY)
      ..lineTo(center.dx, pointY)
      ..lineTo(center.dx - half, shoulderY)
      ..lineTo(center.dx - half, top + (compact ? 3.5 : 12) * scale)
      ..close();
  }

  void gemAt(Offset c, double size, Color fill) {
    final local = Path()
      ..moveTo(c.dx, c.dy - size)
      ..lineTo(c.dx + size * 0.72, c.dy)
      ..lineTo(c.dx, c.dy + size)
      ..lineTo(c.dx - size * 0.72, c.dy)
      ..close();
    canvas.drawPath(
      local,
      Paint()
        ..color = fill
        ..isAntiAlias = true,
    );
    canvas.drawPath(
      local,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.45, size * 0.12)
        ..color = palette.lo
        ..isAntiAlias = true,
    );
  }

  void infinityClasp(double y, double lobeR, double stroke) {
    final left = Offset(center.dx - lobeR * 0.95, y);
    final right = Offset(center.dx + lobeR * 0.95, y);
    final path = Path()
      ..addOval(Rect.fromCircle(center: left, radius: lobeR * 0.55))
      ..addOval(Rect.fromCircle(center: right, radius: lobeR * 0.55));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = palette.accent
        ..isAntiAlias = true,
    );
    if (!reduceMotion) {
      canvas.drawCircle(
        Offset(center.dx, y),
        stroke * 0.55,
        Paint()
          ..color = const Color(0xCCFFFFFF)
          ..isAntiAlias = true,
      );
    }
  }

  void crown({required double topY, required double width, required double height}) {
    final left = center.dx - width / 2;
    final right = center.dx + width / 2;
    final baseY = topY + height;
    final path = Path()
      ..moveTo(left, baseY)
      ..lineTo(left, topY + height * 0.35)
      ..lineTo(left + width * 0.18, topY + height * 0.55)
      ..lineTo(left + width * 0.32, topY)
      ..lineTo(left + width * 0.5, topY + height * 0.42)
      ..lineTo(left + width * 0.68, topY)
      ..lineTo(left + width * 0.82, topY + height * 0.55)
      ..lineTo(right, topY + height * 0.35)
      ..lineTo(right, baseY)
      ..close();
    canvas.drawPath(path, metalFill(path.getBounds()));
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = compact ? 0.7 : 1.2
        ..color = palette.edge
        ..isAntiAlias = true,
    );
  }

  switch (tier) {
    case ProfileFrameTier.neutral:
      // Beaded steel seal.
      caseSeal(extra: compact ? 0 : 0.6);
      final n = compact ? 8 : 18;
      final br = compact ? 0.85 : 2.0;
      final rr = photoRadius + ringBudget * (compact ? 0.55 : 0.62);
      for (var i = 0; i < n; i++) {
        final p = polar(rr, 360 * i / n);
        if (!ornamentOk(p, br)) continue;
        canvas.drawCircle(
          p,
          br,
          Paint()
            ..color = palette.hi
            ..isAntiAlias = true,
        );
        canvas.drawCircle(
          p,
          br,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.4
            ..color = palette.lo
            ..isAntiAlias = true,
        );
      }

    case ProfileFrameTier.bronze:
      // Riveted copper seal + heraldic ribbon under the photo.
      caseSeal();
      final n = compact ? 4 : 8;
      final rad = compact ? 0.9 : 2.2;
      for (var i = 0; i < n; i++) {
        final p = polar(photoRadius + ringBudget * 0.48, 360 * i / n + 22);
        if (!ornamentOk(p, rad)) continue;
        final rect = Rect.fromCenter(center: p, width: rad * 2, height: rad * 2);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(rad * 0.15)),
          Paint()
            ..color = palette.lo
            ..isAntiAlias = true,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect, Radius.circular(rad * 0.15)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.4
            ..color = palette.hi
            ..isAntiAlias = true,
        );
      }
      final bw = (compact ? 16.0 : 56.0) * scale;
      final bh = (compact ? 2.8 : 6.5) * scale;
      // Sit just outside the photo lip, still inside the 120/36 footprint.
      final y = center.dy + photoRadius + (compact ? 0.9 : 1.6) * scale;
      final x = center.dx - bw / 2;
      final notch = compact ? 3.5 : 10.0;
      final ribbon = Path()
        ..moveTo(x, y)
        ..lineTo(x + notch, y + bh)
        ..lineTo(x + bw - notch, y + bh)
        ..lineTo(x + bw, y)
        ..close();
      canvas.drawPath(
        ribbon,
        Paint()
          ..color = palette.mid
          ..isAntiAlias = true,
      );
      canvas.drawPath(
        ribbon,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = compact ? 0.5 : 1.0
          ..color = palette.lo
          ..isAntiAlias = true,
      );

    case ProfileFrameTier.silver:
      // Laurel leaves flanking a silver seal.
      caseSeal();
      final angles = compact
          ? const [150.0, 180.0, 210.0]
          : const [125.0, 145.0, 165.0, 195.0, 215.0, 235.0];
      final rr = photoRadius + ringBudget * (compact ? 0.7 : 0.95);
      final rx = compact ? 2.2 : 6.0;
      final ry = compact ? 1.05 : 2.35;
      for (final sign in [-1.0, 1.0]) {
        for (final deg in angles) {
          final mapped = sign < 0 ? deg : -deg;
          final p = polar(rr, mapped);
          if (!ornamentOk(p, math.max(rx, ry) * 0.55)) continue;
          final rot = (mapped + 90) * math.pi / 180;
          canvas.save();
          canvas.translate(p.dx, p.dy);
          canvas.rotate(rot);
          final leaf = Path()
            ..addOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2));
          canvas.drawPath(
            leaf,
            Paint()
              ..color = palette.hi
              ..isAntiAlias = true,
          );
          canvas.drawPath(
            leaf,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 0.45
              ..color = palette.lo
              ..isAntiAlias = true,
          );
          canvas.restore();
        }
      }

    case ProfileFrameTier.gold:
      // Crowned geometric heater shield — outer silhouette is the prestige.
      final half = compact ? 15.2 : 58.0;
      final top = center.dy - (compact ? 16.5 : 66.0);
      final shoulder = center.dy + (compact ? 8.0 : 22.0);
      final point = center.dy + (compact ? 17.2 : 70.0);
      final outer = shieldPath(
        top: top,
        half: half,
        shoulderY: shoulder,
        pointY: point,
      );
      drawShadow(outer);
      drawFilled(outer);
      drawEdge(outer, width: compact ? 1.05 : 2.0);
      drawLip();
      drawSpecular();
      crown(
        topY: top - (compact ? 2.2 : 6.0) * scale,
        width: (compact ? 10.0 : 36.0) * scale,
        height: (compact ? 3.4 : 10.0) * scale,
      );

    case ProfileFrameTier.platinum:
      // Octagonal jeweled seal.
      final r = compact ? 16.0 : 59.0;
      final outer = polygon(r, 8, rotDeg: 22.5);
      drawShadow(outer);
      drawFilled(outer);
      drawEdge(outer);
      drawLip();
      drawSpecular();
      gemAt(
        Offset(center.dx, center.dy - (compact ? 12.4 : 48.0)),
        compact ? 1.55 : 4.4,
        const Color(0xFFD5E4EE),
      );

    case ProfileFrameTier.diamond:
      // Multi-facet crystal hex (rhombus cannot keep wall around 104 well).
      final r = compact ? 16.2 : 58.5;
      final outer = polygon(r, 6, rotDeg: 30);
      drawShadow(outer);
      drawFilled(outer);
      final inner = polygon(photoRadius + (compact ? 2.2 : 6.5), 6, rotDeg: 30);
      canvas.drawPath(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = compact ? 0.6 : 1.25
          ..color = const Color(0xE6F7FBFF)
          ..isAntiAlias = true,
      );
      // Facet seams stop outside the photo.
      for (final deg in [30.0, 90.0, 150.0, 210.0, 270.0, 330.0]) {
        final a0 = polar(photoRadius + (compact ? 1.6 : 3.2), deg);
        final a1 = polar(compact ? 15.2 : 52.0, deg);
        canvas.drawLine(
          a0,
          a1,
          Paint()
            ..color = const Color(0xD9F7FBFF)
            ..strokeWidth = compact ? 0.45 : 0.9
            ..isAntiAlias = true,
        );
      }
      drawEdge(outer, width: compact ? 0.95 : 1.2);
      drawLip();

    case ProfileFrameTier.legendary:
      // Heraldic shield + crown + prestige enamel chief.
      final half = compact ? 15.8 : 57.0;
      final top = center.dy - (compact ? 16.0 : 62.0);
      final shoulder = center.dy + (compact ? 9.0 : 24.0);
      final point = center.dy + (compact ? 17.5 : 68.0);
      final outer = shieldPath(
        top: top,
        half: half,
        shoulderY: shoulder,
        pointY: point,
      );
      drawShadow(outer);
      drawFilled(outer);
      drawEdge(outer, width: compact ? 1.1 : 2.0);
      crown(
        topY: top - (compact ? 2.4 : 7.0) * scale,
        width: (compact ? 11.0 : 38.0) * scale,
        height: (compact ? 3.6 : 11.0) * scale,
      );
      final bandTop = center.dy - photoRadius - (compact ? 2.4 : 5.5);
      final bandH = compact ? 1.8 : 4.6;
      if (bandTop > top + (compact ? 4 : 10)) {
        final band = Path()
          ..moveTo(center.dx - (compact ? 7.0 : 20.0), bandTop)
          ..lineTo(center.dx + (compact ? 7.0 : 20.0), bandTop)
          ..lineTo(center.dx + (compact ? 5.0 : 14.0), bandTop + bandH)
          ..lineTo(center.dx - (compact ? 5.0 : 14.0), bandTop + bandH)
          ..close();
        canvas.drawPath(
          band,
          Paint()
            ..color = const Color(0xFF6E1C32)
            ..isAntiAlias = true,
        );
      }
      drawLip();

    case ProfileFrameTier.mythic:
      // Purple enamel seal + crescent moon in the side margin (never over face).
      caseSeal();
      final mx = center.dx - (compact ? 13.2 : 54.0);
      final mr = compact ? 3.4 : 11.0;
      final cut = compact ? 2.4 : 7.6;
      final moon = Path()
        ..fillType = PathFillType.evenOdd
        ..addOval(Rect.fromCircle(center: Offset(mx, center.dy), radius: mr))
        ..addOval(
          Rect.fromCircle(
            center: Offset(mx + mr * 0.42, center.dy),
            radius: cut,
          ),
        );
      canvas.drawPath(
        moon,
        Paint()
          ..color = palette.accent
          ..isAntiAlias = true,
      );
      gemAt(
        Offset(mx, center.dy - mr * 0.12),
        compact ? 1.0 : 2.6,
        const Color(0xFFE6D6F2),
      );

    case ProfileFrameTier.immortal:
      // Sunray architecture + strong gold housing (not a thin halo).
      final rayCount = compact ? 10 : 16;
      final innerR = photoRadius + (compact ? 1.4 : 2.4);
      // Keep most of the sunburst inside the footprint; slight overflow OK.
      final outerR = outerRadius + (compact ? 3.2 : 8.0);
      final rayPath = Path();
      for (var i = 0; i < rayCount; i++) {
        final a0 = -math.pi / 2 + i * (2 * math.pi / rayCount);
        final a1 = a0 + math.pi / rayCount;
        final mid = (a0 + a1) / 2;
        final tip = Offset(
          center.dx + math.cos(mid) * outerR,
          center.dy + math.sin(mid) * outerR,
        );
        final p0 = Offset(
          center.dx + math.cos(a0) * innerR,
          center.dy + math.sin(a0) * innerR,
        );
        final p1 = Offset(
          center.dx + math.cos(a1) * innerR,
          center.dy + math.sin(a1) * innerR,
        );
        rayPath.moveTo(p0.dx, p0.dy);
        rayPath.lineTo(tip.dx, tip.dy);
        rayPath.lineTo(p1.dx, p1.dy);
        rayPath.close();
      }
      drawShadow(rayPath);
      drawFilled(rayPath);
      drawEdge(rayPath, width: compact ? 0.85 : 1.4);
      // Inner gold seal wall.
      final seal = oval(math.min(outerRadius - 0.6, photoRadius + ringBudget * 0.88));
      canvas.drawPath(evenOdd(seal), metalFill(seal.getBounds()));
      drawLip();
      drawSpecular();

    case ProfileFrameTier.infinity:
      // Ultimate dual-seal + infinity clasps (unique top prestige).
      final darkSeal = oval(math.min(outerRadius - 0.35, photoRadius + ringBudget * 0.95));
      drawShadow(darkSeal);
      canvas.drawPath(
        evenOdd(darkSeal),
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(center.dx - outerRadius, center.dy - outerRadius),
            Offset(center.dx + outerRadius, center.dy + outerRadius),
            [
              const Color(0xFF2A3038),
              palette.mid,
              const Color(0xFF12161C),
            ],
            const [0.0, 0.45, 1.0],
          )
          ..isAntiAlias = true,
      );
      drawEdge(darkSeal, width: compact ? 1.05 : 1.8);
      // Secondary outer keyline for dual-seal reading.
      canvas.drawCircle(
        center,
        outerRadius + (compact ? 1.6 : 4.0),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = compact ? 1.0 : 1.6
          ..color = palette.accent.withValues(alpha: 0.9)
          ..isAntiAlias = true,
      );
      drawLip();
      if (compact) {
        infinityClasp(center.dy - photoRadius - 2.2, 3.6, 1.2);
        infinityClasp(center.dy + photoRadius + 2.2, 3.4, 1.15);
      } else {
        infinityClasp(center.dy - photoRadius - 5.5, 6.4, 3.0);
        infinityClasp(center.dy + photoRadius + 5.5, 6.0, 2.8);
      }
      drawSpecular();
  }

  // Hard guarantee: photo aperture stays clear after all ornament AA.
  canvas.drawCircle(
    center,
    photoRadius,
    Paint()
      ..blendMode = BlendMode.clear
      ..style = PaintingStyle.fill
      ..isAntiAlias = true,
  );
  canvas.restore();
}

Path _annularSector(
  Offset center,
  double rInner,
  double rOuter,
  double startRad,
  double endRad,
) {
  final sweep = endRad - startRad;
  final path = Path();
  path.moveTo(
    center.dx + math.cos(startRad) * rOuter,
    center.dy + math.sin(startRad) * rOuter,
  );
  path.arcTo(
    Rect.fromCircle(center: center, radius: rOuter),
    startRad,
    sweep,
    false,
  );
  path.lineTo(
    center.dx + math.cos(endRad) * rInner,
    center.dy + math.sin(endRad) * rInner,
  );
  path.arcTo(
    Rect.fromCircle(center: center, radius: rInner),
    endRad,
    -sweep,
    false,
  );
  path.close();
  return path;
}

/// Light-theme metals use a darker body so silhouettes survive `#F3F5F8`.
final class HeraldicFramePalette {
  const HeraldicFramePalette({
    required this.hi,
    required this.mid,
    required this.lo,
    required this.accent,
    required this.edge,
    required this.lip,
  });

  final Color hi;
  final Color mid;
  final Color lo;
  final Color accent;
  final Color edge;
  final Color lip;

  static HeraldicFramePalette forTier(
    ProfileFrameTier tier, {
    required bool darkTheme,
  }) {
    // hi, mid(dark), lo, accent, lightBody
    final table = switch (tier) {
      ProfileFrameTier.neutral => (
          const Color(0xFFE1E6EC),
          const Color(0xFF7C868F),
          const Color(0xFF2E353C),
          const Color(0xFFC5CCD4),
          const Color(0xFF3E4652),
        ),
      ProfileFrameTier.bronze => (
          const Color(0xFFF2C7A4),
          const Color(0xFFB56A38),
          const Color(0xFF3A2012),
          const Color(0xFFE0A36A),
          const Color(0xFF7A4520),
        ),
      ProfileFrameTier.silver => (
          const Color(0xFFF7FAFC),
          const Color(0xFFD5DEE8),
          const Color(0xFF3A4450),
          const Color(0xFFEEF3F8),
          const Color(0xFF3E4854),
        ),
      ProfileFrameTier.gold => (
          const Color(0xFFFFE3A8),
          const Color(0xFFE2B34E),
          const Color(0xFF5C3E10),
          const Color(0xFFF0D48A),
          const Color(0xFF7A5414),
        ),
      ProfileFrameTier.platinum => (
          const Color(0xFFF4F7FA),
          const Color(0xFFD5DDE6),
          const Color(0xFF2C3844),
          const Color(0xFFE7EEF4),
          const Color(0xFF2E3C4A),
        ),
      ProfileFrameTier.diamond => (
          const Color(0xFFF7FBFF),
          const Color(0xFFC5D6E4),
          const Color(0xFF1A3040),
          const Color(0xFFE7F3FA),
          const Color(0xFF243848),
        ),
      ProfileFrameTier.legendary => (
          const Color(0xFFF3DCA0),
          const Color(0xFFC9A24A),
          const Color(0xFF3A2208),
          const Color(0xFFE6C56A),
          const Color(0xFF6E5018),
        ),
      ProfileFrameTier.mythic => (
          const Color(0xFFF0E4F8),
          const Color(0xFFA07CB8),
          const Color(0xFF2A1838),
          const Color(0xFFD4B6E4),
          const Color(0xFF4A3068),
        ),
      ProfileFrameTier.immortal => (
          const Color(0xFFF4F6F8),
          const Color(0xFFC5CCD2),
          const Color(0xFF2A3036),
          const Color(0xFFE4C98A),
          const Color(0xFF4A4030),
        ),
      ProfileFrameTier.infinity => (
          const Color(0xFFF2F5F8),
          const Color(0xFF4A545E),
          const Color(0xFF12161C),
          const Color(0xFFF7FBFF),
          const Color(0xFF222830),
        ),
    };
    final body = darkTheme ? table.$2 : table.$5;
    final accent = darkTheme ? table.$4 : table.$5;
    var edge = const Color(0xFF14181E);
    if (tier == ProfileFrameTier.infinity) {
      edge = darkTheme ? const Color(0xFFF2F6FF) : const Color(0xFF14181E);
    } else if (tier == ProfileFrameTier.diamond && darkTheme) {
      edge = const Color(0xFFE7F3FA);
    }
    return HeraldicFramePalette(
      hi: table.$1,
      mid: body,
      lo: table.$3,
      accent: accent,
      edge: edge,
      lip: const Color(0xFF101418),
    );
  }
}
