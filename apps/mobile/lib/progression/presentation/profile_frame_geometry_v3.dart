import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

/// V3 candidate entrypoint now delegates to the **production** premium geometry.
///
/// Kept so Studio/UAT imports remain stable; there is no separate thin-stroke path.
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
  paintProfileFrameGeometry(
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
