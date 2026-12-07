import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

Future<ByteData> _renderRawRgba({
  required double outerSize,
  required double photoSize,
  required ProfileFramePrototypeId prototype,
  required bool simplify,
}) async {
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  final outerRadius = outerSize / 2;
  final photoRadius = photoSize / 2;
  final center = Offset(outerRadius, outerRadius);
  paintProfileFrameGeometry(
    canvas: canvas,
    center: center,
    outerRadius: outerRadius,
    photoRadius: photoRadius,
    prototype: prototype,
    palette: ProfileFramePrototypePalette.forTier(ProfileFrameTier.legendary),
    reduceMotion: true,
    simplify: simplify,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(outerSize.ceil(), outerSize.ceil());
  final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
  expect(bytes, isNotNull);
  return bytes!;
}

void _assertApertureAndBounds({
  required ByteData rgba,
  required int width,
  required int height,
  required double outerRadius,
  required double photoRadius,
}) {
  final centerX = width / 2.0;
  final centerY = height / 2.0;
  // Conservative AA margins: aperture interior and outside outer edge must be clear.
  final apertureLimit = photoRadius - 2.0;
  final outerLimit = outerRadius + 1.0;
  var apertureOpaque = 0;
  var outsideOpaque = 0;
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      final offset = (y * width + x) * 4;
      final alpha = rgba.getUint8(offset + 3);
      if (alpha == 0) continue;
      final dx = x + 0.5 - centerX;
      final dy = y + 0.5 - centerY;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d < apertureLimit) apertureOpaque++;
      if (d > outerLimit) outsideOpaque++;
    }
  }
  expect(
    apertureOpaque,
    0,
    reason: 'frame ink entered transparent photo aperture '
        '(photoR=$photoRadius, opaque=$apertureOpaque)',
  );
  expect(
    outsideOpaque,
    0,
    reason: 'frame ink escaped outer radius '
        '(outerR=$outerRadius, opaque=$outsideOpaque)',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('preserves approved 104 / 28 photo wells', () {
    expect(ProfileFrame.profilePhotoSize, 104);
    expect(ProfileFrame.compactPhotoSize, 28);
    expect(ProfileFrame.profileOuterSize, 120);
    expect(ProfileFrame.compactOuterSize, 36);
  });

  test('rendered pixels keep clear aperture and outer bounds for all tiers',
      () async {
    for (final tier in ProfileFrameTier.values) {
      for (final layout in ProfileFrameLayout.values) {
        final outer = layout == ProfileFrameLayout.profile
            ? ProfileFrame.profileOuterSize
            : ProfileFrame.compactOuterSize;
        final photo = layout == ProfileFrameLayout.profile
            ? ProfileFrame.profilePhotoSize
            : ProfileFrame.compactPhotoSize;
        final proto = ProfileFramePainter.prototypeForTier(tier);
        final rgba = await _renderRawRgba(
          outerSize: outer,
          photoSize: photo,
          prototype: proto,
          simplify: layout == ProfileFrameLayout.compact,
        );
        _assertApertureAndBounds(
          rgba: rgba,
          width: outer.ceil(),
          height: outer.ceil(),
          outerRadius: outer / 2,
          photoRadius: photo / 2,
        );
      }
    }
  });

  test('Crest Shield and Infinity ornaments also clear the aperture', () async {
    for (final proto in [
      ProfileFramePrototypeId.proto07CrestShield,
      ProfileFramePrototypeId.proto10InfinityRibbon,
    ]) {
      for (final simplify in [false, true]) {
        final outer = simplify
            ? ProfileFrame.compactOuterSize
            : ProfileFrame.profileOuterSize;
        final photo = simplify
            ? ProfileFrame.compactPhotoSize
            : ProfileFrame.profilePhotoSize;
        final rgba = await _renderRawRgba(
          outerSize: outer,
          photoSize: photo,
          prototype: proto,
          simplify: simplify,
        );
        _assertApertureAndBounds(
          rgba: rgba,
          width: outer.ceil(),
          height: outer.ceil(),
          outerRadius: outer / 2,
          photoRadius: photo / 2,
        );
      }
    }
  });
}
