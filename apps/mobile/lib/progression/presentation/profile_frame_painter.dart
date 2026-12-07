import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

/// Production profile photo frame geometry (PZD-63).
///
/// Single shared painter used by profile / public / preview / leaderboard /
/// Studio. Artwork remains UAT-candidate until owner visual approval.
final class ProfileFramePainter extends CustomPainter {
  ProfileFramePainter({
    required this.tier,
    required this.reduceMotion,
    required this.photoRadius,
    this.prototypeOverride,
    this.simplify = false,
  });

  final ProfileFrameTier tier;
  final bool reduceMotion;
  final double photoRadius;
  final ProfileFramePrototypeId? prototypeOverride;
  final bool simplify;

  static ProfileFramePrototypeId prototypeForTier(ProfileFrameTier tier) =>
      switch (tier) {
        ProfileFrameTier.neutral => ProfileFramePrototypeId.proto01Hairline,
        ProfileFrameTier.bronze => ProfileFramePrototypeId.proto02DualBand,
        ProfileFrameTier.silver => ProfileFramePrototypeId.proto03BeveledCoin,
        ProfileFrameTier.gold => ProfileFramePrototypeId.proto04FacetedOctagon,
        ProfileFrameTier.platinum => ProfileFramePrototypeId.proto05LaurelNotch,
        ProfileFrameTier.diamond => ProfileFramePrototypeId.proto06OrbitDots,
        ProfileFrameTier.legendary => ProfileFramePrototypeId.proto07CrestShield,
        ProfileFrameTier.mythic => ProfileFramePrototypeId.proto08PrismSplit,
        ProfileFrameTier.immortal => ProfileFramePrototypeId.proto09HaloArc,
        ProfileFrameTier.infinity => ProfileFramePrototypeId.proto10InfinityRibbon,
      };

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2;
    final palette = ProfileFramePrototypePalette.forTier(tier);
    final prototype = prototypeOverride ?? prototypeForTier(tier);
    paintProfileFrameGeometry(
      canvas: canvas,
      center: center,
      outerRadius: outerRadius,
      photoRadius: photoRadius,
      prototype: prototype,
      palette: palette,
      reduceMotion: reduceMotion,
      simplify: simplify,
    );
  }

  @override
  bool shouldRepaint(covariant ProfileFramePainter oldDelegate) =>
      oldDelegate.tier != tier ||
      oldDelegate.reduceMotion != reduceMotion ||
      oldDelegate.photoRadius != photoRadius ||
      oldDelegate.prototypeOverride != prototypeOverride ||
      oldDelegate.simplify != simplify;
}
