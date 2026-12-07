import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry_premium_candidate.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

/// Studio / UAT entry for the **premium candidate** (not production-wired).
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
  paintProfileFrameGeometryPremiumCandidate(
    canvas: canvas,
    center: center,
    outerRadius: outerRadius,
    photoRadius: photoRadius,
    prototype: ProfileFramePainter.prototypeForTier(tier),
    palette: palette,
    reduceMotion: reduceMotion,
    simplify: simplify,
  );
}
