import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';

enum ProfileFrameLayout { profile, compact }

/// Fixed-footprint photo well with earned prestige frame overlay.
final class ProfileFrame extends StatelessWidget {
  const ProfileFrame({
    super.key,
    required this.photoUrl,
    required this.semanticLabel,
    required this.frameTier,
    this.layout = ProfileFrameLayout.profile,
    this.frameKey,
  });

  final String? photoUrl;
  final String semanticLabel;
  final ProfileFrameTier frameTier;
  final ProfileFrameLayout layout;
  final Key? frameKey;

  static const double profilePhotoSize = 104;
  static const double profileOuterSize = 112;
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
    return SizedBox(
      key: frameKey,
      width: _outerSize,
      height: _outerSize,
      child: Stack(
        alignment: Alignment.center,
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