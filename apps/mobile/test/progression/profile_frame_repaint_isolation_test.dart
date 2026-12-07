import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_painter.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';

final class _CountingGeometryPainter extends CustomPainter {
  _CountingGeometryPainter({
    required this.tier,
    required this.photoRadius,
  });

  final ProfileFrameTier tier;
  final double photoRadius;
  int paintCount = 0;

  @override
  void paint(Canvas canvas, Size size) {
    paintCount += 1;
    final center = Offset(size.width / 2, size.height / 2);
    paintProfileFrameGeometry(
      canvas: canvas,
      center: center,
      outerRadius: size.shortestSide / 2,
      photoRadius: photoRadius,
      prototype: ProfileFramePainter.prototypeForTier(tier),
      palette: ProfileFramePrototypePalette.forTier(tier),
      reduceMotion: true,
      simplify: size.shortestSide < 40,
    );
  }

  @override
  bool shouldRepaint(covariant _CountingGeometryPainter oldDelegate) =>
      oldDelegate.tier != tier || oldDelegate.photoRadius != photoRadius;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('identical frame props do not re-invoke paint', (tester) async {
    final painter = _CountingGeometryPainter(
      tier: ProfileFrameTier.gold,
      photoRadius: ProfileFrame.profilePhotoSize / 2,
    );
    Widget build() => MaterialApp(
          home: Scaffold(
            body: Center(
              child: CustomPaint(
                size: const Size(
                  ProfileFrame.profileOuterSize,
                  ProfileFrame.profileOuterSize,
                ),
                painter: painter,
              ),
            ),
          ),
        );

    await tester.pumpWidget(build());
    expect(painter.paintCount, 1);

    await tester.pumpWidget(build());
    expect(
      painter.paintCount,
      1,
      reason: 'shouldRepaint false must not invoke paint again',
    );
  });

  testWidgets('tier change invokes paint exactly once more', (tester) async {
    var tier = ProfileFrameTier.bronze;
    late _CountingGeometryPainter painter;

    Future<void> pumpTier(ProfileFrameTier next) async {
      tier = next;
      painter = _CountingGeometryPainter(
        tier: tier,
        photoRadius: ProfileFrame.compactPhotoSize / 2,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: CustomPaint(
                size: const Size(
                  ProfileFrame.compactOuterSize,
                  ProfileFrame.compactOuterSize,
                ),
                painter: painter,
              ),
            ),
          ),
        ),
      );
    }

    await pumpTier(ProfileFrameTier.bronze);
    expect(painter.paintCount, 1);
    final first = painter;
    await pumpTier(ProfileFrameTier.legendary);
    expect(identical(first, painter), isFalse);
    expect(painter.paintCount, 1);
  });

  test('ProfileFramePainter shouldRepaint only on meaningful deltas', () {
    final a = ProfileFramePainter(
      tier: ProfileFrameTier.mythic,
      reduceMotion: false,
      photoRadius: 52,
    );
    final same = ProfileFramePainter(
      tier: ProfileFrameTier.mythic,
      reduceMotion: false,
      photoRadius: 52,
    );
    final tierChanged = ProfileFramePainter(
      tier: ProfileFrameTier.immortal,
      reduceMotion: false,
      photoRadius: 52,
    );
    expect(a.shouldRepaint(same), isFalse);
    expect(a.shouldRepaint(tierChanged), isTrue);
  });
}
