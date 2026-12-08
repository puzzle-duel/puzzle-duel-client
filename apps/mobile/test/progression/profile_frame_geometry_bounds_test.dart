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
  required bool reduceMotion,
  required double devicePixelRatio,
  required double pad,
}) async {
  final logical = outerSize + pad * 2;
  final pixelSize = (logical * devicePixelRatio).ceil();
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(devicePixelRatio);
  final outerRadius = outerSize / 2;
  final photoRadius = photoSize / 2;
  final center = Offset(pad + outerRadius, pad + outerRadius);
  paintProfileFrameGeometry(
    canvas: canvas,
    center: center,
    outerRadius: outerRadius,
    photoRadius: photoRadius,
    prototype: prototype,
    palette: ProfileFramePrototypePalette.forTier(ProfileFrameTier.legendary),
    reduceMotion: reduceMotion,
    simplify: simplify,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(pixelSize, pixelSize);
  final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
  expect(bytes, isNotNull);
  return bytes!;
}

void _assertApertureRingAndBounds({
  required ByteData rgba,
  required int width,
  required int height,
  required double outerRadiusPx,
  required double photoRadiusPx,
  required double centerX,
  required double centerY,
  required String label,
}) {
  final apertureLimit = photoRadiusPx - 2.0 * (photoRadiusPx / 52).clamp(1.0, 3.0);
  final outerLimit = outerRadiusPx + 1.5 * (outerRadiusPx / 60).clamp(1.0, 3.0);
  final ringInner = photoRadiusPx + 1.0;
  final ringOuter = outerRadiusPx - 1.0;
  var apertureOpaque = 0;
  var outsideOpaque = 0;
  var ringOpaque = 0;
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
      if (d >= ringInner && d <= ringOuter) ringOpaque++;
    }
  }
  expect(
    apertureOpaque,
    0,
    reason: '$label: frame ink entered transparent photo aperture '
        '(opaque=$apertureOpaque)',
  );
  expect(
    outsideOpaque,
    0,
    reason: '$label: frame ink escaped outer radius (opaque=$outsideOpaque)',
  );
  expect(
    ringOpaque,
    greaterThan(0),
    reason: '$label: expected nonempty ring ink between photo and outer',
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('preserves approved 104 / 28 photo wells', () {
    expect(ProfileFrame.profilePhotoSize, 104);
    expect(ProfileFrame.compactPhotoSize, 28);
    expect(ProfileFrame.profileOuterSize, 253);
    expect(ProfileFrame.compactOuterSize, 36);
  });

  test(
    'padded multi-DPR pixel bounds keep clear aperture and nonempty ring',
    () async {
      const pad = 8.0;
      const dprs = <double>[1.0, 2.0, 3.0];
      const motions = <bool>[true, false];
      for (final tier in ProfileFrameTier.values) {
        for (final layout in ProfileFrameLayout.values) {
          for (final dpr in dprs) {
            for (final reduceMotion in motions) {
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
                reduceMotion: reduceMotion,
                devicePixelRatio: dpr,
                pad: pad,
              );
              final pixelSize = ((outer + pad * 2) * dpr).ceil();
              final center = (pad + outer / 2) * dpr;
              _assertApertureRingAndBounds(
                rgba: rgba,
                width: pixelSize,
                height: pixelSize,
                outerRadiusPx: (outer / 2) * dpr,
                photoRadiusPx: (photo / 2) * dpr,
                centerX: center,
                centerY: center,
                label: '${tier.wire}/${layout.name}/dpr=$dpr/rm=$reduceMotion',
              );
            }
          }
        }
      }
    },
  );
}
