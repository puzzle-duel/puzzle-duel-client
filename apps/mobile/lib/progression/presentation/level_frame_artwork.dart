import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/level_frame_asset_catalog.dart';

/// Exact-source PZD-65 PNG frame overlay.
///
/// Renders [child] beneath the transparent aperture and the canonical PNG above
/// with [BoxFit.contain]. No recolor, crop, gradient, or CustomPainter redraw.
final class LevelFrameArtwork extends StatelessWidget {
  const LevelFrameArtwork({
    super.key,
    required this.spec,
    required this.frameSize,
    required this.child,
    this.photoSizeOverride,
    this.semanticLabel,
  });

  final LevelFrameAssetSpec spec;
  final double frameSize;
  final Widget child;

  /// Optional photo well clamp. Production Profile Option C passes **104**
  /// when the measured aperture at [frameSize] is larger.
  final double? photoSizeOverride;
  final String? semanticLabel;

  double get photoSize {
    final measured =
        LevelFrameAssetCatalog.photoSizeForFrame(spec, frameSize);
    final override = photoSizeOverride;
    if (override == null) return measured;
    return measured < override ? measured : override;
  }

  @override
  Widget build(BuildContext context) {
    final well = photoSize;
    final overlay = IgnorePointer(
      child: Image.asset(
        spec.assetPath,
        width: frameSize,
        height: frameSize,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
        semanticLabel: semanticLabel,
      ),
    );

    return SizedBox(
      width: frameSize,
      height: frameSize,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          SizedBox(
            width: well,
            height: well,
            child: ClipOval(child: child),
          ),
          overlay,
        ],
      ),
    );
  }
}
