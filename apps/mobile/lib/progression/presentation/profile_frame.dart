import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/level_frame_asset_catalog.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/level_frame_artwork.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';

enum ProfileFrameLayout { profile, compact }

/// Prestige frame overlay for profile / compact surfaces.
///
/// Production uses owner-approved PZD-65 PNG assets via
/// [LevelFrameAssetCatalog] (no CustomPainter redraw). Studio may still show
/// legacy thin rings with [useLegacyGeometry].
///
/// **Owner-approved Option C (Profile Hero):** outer/paint **253**, inscribed
/// photo **104**, `BoxFit.contain` — full ornaments visible for every tier.
/// **Compact / leaderboard** stays Option A layout **36** (aperture photo);
/// Hero geometry must not propagate into Compact without a separate approval.
final class ProfileFrame extends StatelessWidget {
  const ProfileFrame({
    super.key,
    required this.photoUrl,
    required this.semanticLabel,
    required this.frameTier,
    this.layout = ProfileFrameLayout.profile,
    this.frameKey,
    this.prototypeOverride,
    this.useLegacyGeometry = false,
  });

  final String? photoUrl;
  final String semanticLabel;
  final ProfileFrameTier frameTier;
  final ProfileFrameLayout layout;
  final Key? frameKey;

  /// Studio-only geometry override for the legacy ring painter.
  final ProfileFramePrototypeId? prototypeOverride;

  /// When true, paints the pre-PZD-65 thin-ring geometry (Studio compare only).
  final bool useLegacyGeometry;

  /// Owner Option C profile artwork square (104 inscribed, full PNG visible).
  static const double profileOuterSize =
      LevelFrameAssetCatalog.profileArtworkSquareFor104;

  /// Compact / leaderboard layout slot — unchanged at 36.
  static const double compactOuterSize =
      LevelFrameAssetCatalog.compactLayoutSquare;

  /// Genuine inscribed profile photo well (Option C).
  static const double profilePhotoSize = 104;

  /// Historical Option A compact photo target (PNG aperture at 36 is smaller).
  static const double compactPhotoSize = 28;

  /// Profile paint canvas equals outer (BoxFit.contain inside 253).
  static const double profilePaintSize = profileOuterSize;

  /// Compact paint equals layout slot.
  static const double compactPaintSize = compactOuterSize;

  /// Legacy Studio compare uses the old thin-ring outer.
  static const double legacyProfileOuterSize = 120;

  double get _outerSize => layout == ProfileFrameLayout.profile
      ? profileOuterSize
      : compactOuterSize;

  double get _paintSize => layout == ProfileFrameLayout.profile
      ? profilePaintSize
      : compactPaintSize;

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final simplify = layout == ProfileFrameLayout.compact;

    return RepaintBoundary(
      child: SizedBox(
        key: frameKey,
        width: useLegacyGeometry && layout == ProfileFrameLayout.profile
            ? legacyProfileOuterSize
            : _outerSize,
        height: useLegacyGeometry && layout == ProfileFrameLayout.profile
            ? legacyProfileOuterSize
            : _outerSize,
        child: useLegacyGeometry
            ? _LegacyRingFrame(
                photoUrl: photoUrl,
                semanticLabel: semanticLabel,
                frameTier: frameTier,
                photoSize: layout == ProfileFrameLayout.profile
                    ? profilePhotoSize
                    : compactPhotoSize,
                outerSize: layout == ProfileFrameLayout.profile
                    ? legacyProfileOuterSize
                    : compactOuterSize,
                reduceMotion: reduceMotion,
                simplify: simplify,
                prototypeOverride: prototypeOverride,
              )
            : _PngFrame(
                photoUrl: photoUrl,
                semanticLabel: semanticLabel,
                frameTier: frameTier,
                paintSize: _paintSize,
                targetPhotoSize: layout == ProfileFrameLayout.profile
                    ? profilePhotoSize
                    : null,
              ),
      ),
    );
  }
}

/// Production PNG path.
final class _PngFrame extends StatelessWidget {
  const _PngFrame({
    required this.photoUrl,
    required this.semanticLabel,
    required this.frameTier,
    required this.paintSize,
    required this.targetPhotoSize,
  });

  final String? photoUrl;
  final String semanticLabel;
  final ProfileFrameTier frameTier;
  final double paintSize;

  /// Profile Option C clamps to 104 when measured aperture is larger.
  final double? targetPhotoSize;

  @override
  Widget build(BuildContext context) {
    final spec = LevelFrameAssetCatalog.specForTier(frameTier);
    final measured =
        LevelFrameAssetCatalog.photoSizeForFrame(spec, paintSize);
    final photoSize = targetPhotoSize == null
        ? measured
        : (measured < targetPhotoSize! ? measured : targetPhotoSize!);
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        LevelFrameArtwork(
          spec: spec,
          frameSize: paintSize,
          photoSizeOverride: photoSize,
          semanticLabel: null,
          child: ProviderPhoto(
            photoUrl: photoUrl,
            size: photoSize,
            semanticLabel: semanticLabel,
          ),
        ),
      ],
    );
  }
}

final class _LegacyRingFrame extends StatelessWidget {
  const _LegacyRingFrame({
    required this.photoUrl,
    required this.semanticLabel,
    required this.frameTier,
    required this.photoSize,
    required this.outerSize,
    required this.reduceMotion,
    required this.simplify,
    required this.prototypeOverride,
  });

  final String? photoUrl;
  final String semanticLabel;
  final ProfileFrameTier frameTier;
  final double photoSize;
  final double outerSize;
  final bool reduceMotion;
  final bool simplify;
  final ProfileFramePrototypeId? prototypeOverride;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: outerSize,
      height: outerSize,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          ProviderPhoto(
            photoUrl: photoUrl,
            size: photoSize,
            semanticLabel: semanticLabel,
          ),
          IgnorePointer(
            child: CustomPaint(
              size: Size(outerSize, outerSize),
              painter: ProfileFramePainter(
                tier: frameTier,
                reduceMotion: reduceMotion,
                photoRadius: photoSize / 2,
                prototypeOverride: prototypeOverride,
                simplify: simplify,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// PZD-61 neutral ring when progression is off or absent.
final class ProfileNeutralPhotoFrame extends StatelessWidget {
  const ProfileNeutralPhotoFrame({
    super.key,
    required this.photoUrl,
    required this.semanticLabel,
    this.frameKey,
  });

  final String? photoUrl;
  final String semanticLabel;
  final Key? frameKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: frameKey ?? const Key('profile-hero-photo-frame'),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: GameTokens.border, width: 2),
      ),
      child: ProviderPhoto(
        photoUrl: photoUrl,
        size: ProfileFrame.profilePhotoSize,
        semanticLabel: semanticLabel,
      ),
    );
  }
}
