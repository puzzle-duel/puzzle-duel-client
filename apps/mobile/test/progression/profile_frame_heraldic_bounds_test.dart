import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry_heraldic.dart';

Future<ByteData> _renderHeraldic({
  required double outerSize,
  required double photoSize,
  required double paintSize,
  required ProfileFrameTier tier,
  required bool simplify,
  required bool reduceMotion,
  required bool darkTheme,
  required double devicePixelRatio,
}) async {
  final pixelSize = (paintSize * devicePixelRatio).ceil();
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.scale(devicePixelRatio);
  final center = Offset(paintSize / 2, paintSize / 2);
  paintProfileFrameGeometryHeraldic(
    canvas: canvas,
    center: center,
    outerRadius: outerSize / 2,
    photoRadius: photoSize / 2,
    paintExtent: paintSize,
    tier: tier,
    darkTheme: darkTheme,
    reduceMotion: reduceMotion,
    simplify: simplify,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(pixelSize, pixelSize);
  final bytes = await image.toByteData(format: ImageByteFormat.rawRgba);
  expect(bytes, isNotNull);
  return bytes!;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('heraldic keeps approved photo wells and layout footprints', () {
    expect(ProfileFrame.profilePhotoSize, 104);
    expect(ProfileFrame.compactPhotoSize, 28);
    // Owner Option C production profile; compact unchanged.
    expect(ProfileFrame.profileOuterSize, 253);
    expect(ProfileFrame.compactOuterSize, 36);
    expect(ProfileFrame.profilePaintSize, ProfileFrame.profileOuterSize);
    expect(ProfileFrame.compactPaintSize, ProfileFrame.compactOuterSize);
  });

  test('heraldic aperture stays clear across tiers, DPR and themes', () async {
    const dprs = <double>[1.0, 2.0, 3.0];
    for (final tier in ProfileFrameTier.values) {
      for (final layout in ProfileFrameLayout.values) {
        for (final dpr in dprs) {
          for (final dark in [true, false]) {
            final outer = layout == ProfileFrameLayout.profile
                ? ProfileFrame.profileOuterSize
                : ProfileFrame.compactOuterSize;
            final photo = layout == ProfileFrameLayout.profile
                ? ProfileFrame.profilePhotoSize
                : ProfileFrame.compactPhotoSize;
            final paint = layout == ProfileFrameLayout.profile
                ? ProfileFrame.profilePaintSize
                : ProfileFrame.compactPaintSize;
            final rgba = await _renderHeraldic(
              outerSize: outer,
              photoSize: photo,
              paintSize: paint,
              tier: tier,
              simplify: layout == ProfileFrameLayout.compact,
              reduceMotion: false,
              darkTheme: dark,
              devicePixelRatio: dpr,
            );
            final pixelSize = (paint * dpr).ceil();
            final center = (paint / 2) * dpr;
            final photoR = (photo / 2) * dpr;
            final apertureLimit = photoR - 2.0 * (photoR / 52).clamp(1.0, 3.0);
            var apertureOpaque = 0;
            var paintOpaque = 0;
            for (var y = 0; y < pixelSize; y++) {
              for (var x = 0; x < pixelSize; x++) {
                final offset = (y * pixelSize + x) * 4;
                final alpha = rgba.getUint8(offset + 3);
                if (alpha == 0) continue;
                paintOpaque++;
                final dx = x + 0.5 - center;
                final dy = y + 0.5 - center;
                final d = math.sqrt(dx * dx + dy * dy);
                if (d < apertureLimit) apertureOpaque++;
              }
            }
            expect(
              apertureOpaque,
              0,
              reason:
                  '${tier.wire}/${layout.name}/dpr=$dpr/dark=$dark: ink entered photo aperture',
            );
            expect(
              paintOpaque,
              greaterThan(0),
              reason:
                  '${tier.wire}/${layout.name}/dpr=$dpr/dark=$dark: expected heraldic ink',
            );
          }
        }
      }
    }
  });
}
