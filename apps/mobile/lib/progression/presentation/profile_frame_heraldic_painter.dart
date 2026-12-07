import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry_heraldic.dart';

/// Production heraldic frame painter (PZD-65 B-Heraldic).
final class ProfileFrameHeraldicPainter extends CustomPainter {
  ProfileFrameHeraldicPainter({
    required this.tier,
    required this.reduceMotion,
    required this.photoRadius,
    required this.darkTheme,
    this.simplify = false,
  });

  final ProfileFrameTier tier;
  final bool reduceMotion;
  final double photoRadius;
  final bool darkTheme;
  final bool simplify;

  /// Debug/test-only paint invocation counter.
  @visibleForTesting
  static int debugPaintCount = 0;

  @visibleForTesting
  static void resetDebugPaintCount() => debugPaintCount = 0;

  @override
  void paint(Canvas canvas, Size size) {
    assert(() {
      debugPaintCount += 1;
      return true;
    }());
    final center = Offset(size.width / 2, size.height / 2);
    // Footprint outer radius stays 60/18 for profile/compact; paint canvas may
    // be larger so ornaments can extend without shrinking the avatar.
    final footprintOuter = simplify ? 18.0 : 60.0;
    final outerRadius = math.min(footprintOuter, math.min(size.width, size.height) / 2);
    paintProfileFrameGeometryHeraldic(
      canvas: canvas,
      center: center,
      outerRadius: outerRadius,
      photoRadius: photoRadius,
      paintExtent: math.min(size.width, size.height),
      tier: tier,
      darkTheme: darkTheme,
      reduceMotion: reduceMotion,
      simplify: simplify,
    );
  }

  @override
  bool shouldRepaint(covariant ProfileFrameHeraldicPainter oldDelegate) =>
      oldDelegate.tier != tier ||
      oldDelegate.reduceMotion != reduceMotion ||
      oldDelegate.photoRadius != photoRadius ||
      oldDelegate.darkTheme != darkTheme ||
      oldDelegate.simplify != simplify;
}
