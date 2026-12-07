import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry_premium_candidate.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

/// Studio / UAT-only painter for the premium candidate geometry.
///
/// Not used by production [ProfileFrame] until explicit owner visual approval.
final class ProfileFrameV3CandidatePainter extends CustomPainter {
  ProfileFrameV3CandidatePainter({
    required this.tier,
    required this.reduceMotion,
    required this.photoRadius,
    this.simplify = false,
  });

  final ProfileFrameTier tier;
  final bool reduceMotion;
  final double photoRadius;
  final bool simplify;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2;
    paintProfileFrameGeometryPremiumCandidate(
      canvas: canvas,
      center: center,
      outerRadius: outerRadius,
      photoRadius: photoRadius,
      prototype: ProfileFramePainter.prototypeForTier(tier),
      palette: ProfileFramePrototypePalette.forTier(tier),
      reduceMotion: reduceMotion,
      simplify: simplify,
    );
  }

  @override
  bool shouldRepaint(covariant ProfileFrameV3CandidatePainter oldDelegate) =>
      oldDelegate.tier != tier ||
      oldDelegate.reduceMotion != reduceMotion ||
      oldDelegate.photoRadius != photoRadius ||
      oldDelegate.simplify != simplify;
}
