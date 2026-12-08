import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_prestige.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion_painter.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_vector_geometry.dart';
import 'package:puzzle_duel_mobile/progression/domain/level_frame_asset_catalog.dart';

/// Production badge medallion used by Profile, detail sheets, and Studio.
///
/// Earned badges: existing center artwork + PZD-65 PNG prestige frame (same
/// family as player level frames). Locked badges keep the muted vector
/// silhouette without a PNG frame. Award thresholds stay PZD-56.
final class BadgeMedallion extends StatelessWidget {
  const BadgeMedallion({
    super.key,
    required this.badgeId,
    required this.prestige,
    required this.earnedCount,
    required this.prestigeLabel,
    required this.semanticLabel,
    this.width = 140,
    this.showCountCapsule = true,
    this.showPrestigeLabel = true,
    this.paintBackground = false,
  });

  final BadgeId badgeId;
  final BadgePrestige? prestige;
  final int earnedCount;
  final String prestigeLabel;
  final String semanticLabel;
  final double width;
  final bool showCountCapsule;
  final bool showPrestigeLabel;
  final bool paintBackground;

  double get height =>
      width *
      (BadgeVectorGeometry.viewBoxHeight / BadgeVectorGeometry.viewBoxWidth);

  @override
  Widget build(BuildContext context) {
    final prestige = this.prestige;
    final usePngFrame = prestige != null;
    final viewScale = width / BadgeVectorGeometry.viewBoxWidth;
    // Align PNG with medallion center (viewBox Y 103 vs geometric mid 120).
    final medallionOffsetY =
        (BadgeVectorGeometry.medallionCenter.dy -
            BadgeVectorGeometry.viewBoxHeight / 2) *
        viewScale;

    LevelFrameAssetSpec? frameSpec;
    double frameSize = 0;
    if (usePngFrame) {
      frameSpec = LevelFrameAssetCatalog.specForBadgePrestige(prestige);
      // Size PNG so min aperture ≈ inner border (center artwork well).
      final targetAperture =
          BadgeVectorGeometry.innerBorderRadius * 2 * viewScale;
      final scale = targetAperture / frameSpec!.minApertureDiameterPx;
      frameSize = frameSpec.heightPx * scale;
      if (frameSpec.widthPx * scale > frameSize) {
        frameSize = frameSpec.widthPx * scale;
      }
    }

    return Semantics(
      label: semanticLabel,
      child: SizedBox(
        width: width,
        height: height,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            CustomPaint(
              size: Size(width, height),
              painter: BadgeMedallionPainter(
                badgeId: badgeId,
                prestige: prestige,
                earnedCount: earnedCount,
                prestigeLabel: prestigeLabel,
                showCountCapsule: false,
                showPrestigeLabel: false,
                paintBackground: paintBackground,
                paintLayer: usePngFrame
                    ? BadgeMedallionPaintLayer.centerBackingAndArt
                    : BadgeMedallionPaintLayer.full,
              ),
            ),
            if (usePngFrame && frameSpec != null)
              Transform.translate(
                offset: Offset(0, medallionOffsetY),
                child: IgnorePointer(
                  child: Image.asset(
                    frameSpec.assetPath,
                    width: frameSize,
                    height: frameSize,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            if (usePngFrame)
              CustomPaint(
                size: Size(width, height),
                painter: BadgeMedallionPainter(
                  badgeId: badgeId,
                  prestige: prestige,
                  earnedCount: earnedCount,
                  prestigeLabel: prestigeLabel,
                  showCountCapsule: showCountCapsule,
                  showPrestigeLabel: showPrestigeLabel,
                  paintBackground: false,
                  paintLayer: BadgeMedallionPaintLayer.chromeOnly,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
