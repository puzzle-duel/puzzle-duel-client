import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';

enum ProfileFrameLayout { profile, compact }

/// Fixed-footprint photo well with earned prestige frame overlay.
///
/// Profile/public/preview/leaderboard/Studio share this widget so geometry
/// stays normalized. Photo aperture stays fully open; frame ink is painted
/// in the ring band outside the photo.
final class ProfileFrame extends StatelessWidget {
  const ProfileFrame({
    super.key,
    required this.photoUrl,
    required this.semanticLabel,
    required this.frameTier,
    this.layout = ProfileFrameLayout.profile,
    this.frameKey,
    this.prototypeOverride,
  });

  final String? photoUrl;
  final String semanticLabel;
  final ProfileFrameTier frameTier;
  final ProfileFrameLayout layout;
  final Key? frameKey;

  /// Studio-only geometry override; production always maps tier → prototype.
  final ProfileFramePrototypeId? prototypeOverride;

  /// Approved PZD-61 photo well is 104 px; outer 120 leaves a 16 px ring band.
  static const double profilePhotoSize = 104;
  static const double profileOuterSize = 120;

  /// Approved leaderboard photo well is 28 px; outer 36 leaves an 8 px ring band.
  static const double compactPhotoSize = 28;
  static const double compactOuterSize = 36;

  double get _photoSize => layout == ProfileFrameLayout.profile
      ? profilePhotoSize
      : compactPhotoSize;

  double get _outerSize =>
      layout == ProfileFrameLayout.profile ? profileOuterSize : compactOuterSize;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final simplify = layout == ProfileFrameLayout.compact;
    // Isolate static frame ink from unrelated ancestor repaints (leaderboard scroll,
    // scaffold chrome, banners).
    return RepaintBoundary(
      child: SizedBox(
        key: frameKey,
        width: _outerSize,
        height: _outerSize,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.hardEdge,
          children: [
            ProviderPhoto(
              photoUrl: photoUrl,
              size: _photoSize,
              semanticLabel: semanticLabel,
            ),
            IgnorePointer(
              child: CustomPaint(
                size: Size(_outerSize, _outerSize),
                painter: ProfileFramePainter(
                  tier: frameTier,
                  reduceMotion: reduceMotion,
                  photoRadius: _photoSize / 2,
                  prototypeOverride: prototypeOverride,
                  simplify: simplify,
                ),
              ),
            ),
          ],
        ),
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
        // PZD-61 accepted 104 px photo well; keep when progression is off.
        size: 104,
        semanticLabel: semanticLabel,
      ),
    );
  }
}
