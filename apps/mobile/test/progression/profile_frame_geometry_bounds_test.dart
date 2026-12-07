import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

void main() {
  test('profile and compact sizes leave a clear photo aperture band', () {
    expect(ProfileFrame.profileOuterSize, 120);
    expect(ProfileFrame.profilePhotoSize, 96);
    expect(ProfileFrame.compactOuterSize, 36);
    expect(ProfileFrame.compactPhotoSize, 24);
    expect(
      ProfileFrame.profileOuterSize - ProfileFrame.profilePhotoSize,
      greaterThanOrEqualTo(16),
    );
    expect(
      ProfileFrame.compactOuterSize - ProfileFrame.compactPhotoSize,
      greaterThanOrEqualTo(6),
    );
  });

  test('geometry max ink stays within outer radius for every tier × size', () {
    for (final tier in ProfileFrameTier.values) {
      for (final layout in ProfileFrameLayout.values) {
        final outer = layout == ProfileFrameLayout.profile
            ? ProfileFrame.profileOuterSize / 2
            : ProfileFrame.compactOuterSize / 2;
        final photo = layout == ProfileFrameLayout.profile
            ? ProfileFrame.profilePhotoSize / 2
            : ProfileFrame.compactPhotoSize / 2;
        final proto = ProfileFramePainter.prototypeForTier(tier);
        final maxInk = profileFrameMaxInkRadius(
          outerRadius: outer,
          photoRadius: photo,
          prototype: proto,
          simplify: layout == ProfileFrameLayout.compact,
        );
        expect(maxInk, lessThanOrEqualTo(outer));
        expect(maxInk, greaterThan(photo));
      }
    }
  });

  test('shared geometry paints without throw for all prototypes', () {
    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    for (final proto in ProfileFramePrototypeId.values) {
      for (final simplify in [false, true]) {
        final outer = simplify ? 18.0 : 60.0;
        final photo = simplify ? 12.0 : 48.0;
        paintProfileFrameGeometry(
          canvas: canvas,
          center: Offset.zero,
          outerRadius: outer,
          photoRadius: photo,
          prototype: proto,
          palette: ProfileFramePrototypePalette.forTier(ProfileFrameTier.gold),
          reduceMotion: true,
          simplify: simplify,
        );
      }
    }
  });
}
