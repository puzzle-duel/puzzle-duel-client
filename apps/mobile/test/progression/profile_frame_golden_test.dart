import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

bool get _ciPixelGoldenSkip {
  if (Platform.environment['PZD_FORCE_PROFILE_FRAME_GOLDENS'] == '1') {
    return false;
  }
  return Platform.environment.containsKey('CI') && !Platform.isMacOS;
}

Future<void> _pumpFrame(
  WidgetTester tester, {
  required ProfileFrameTier tier,
  required ProfileFrameLayout layout,
}) async {
  final outer = layout == ProfileFrameLayout.profile
      ? ProfileFrame.profileOuterSize
      : ProfileFrame.compactOuterSize;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        backgroundColor: GameTokens.bgDeep,
        body: Center(
          child: RepaintBoundary(
            child: ProfileFrame(
              photoUrl: null,
              semanticLabel: 'test',
              frameTier: tier,
              layout: layout,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(tester.getSize(find.byType(ProfileFrame)).width, outer);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('profile frame pixel goldens — profile size', () {
    for (final tier in ProfileFrameTier.values) {
      testWidgets('${tier.wire}_profile', (tester) async {
        await _pumpFrame(
          tester,
          tier: tier,
          layout: ProfileFrameLayout.profile,
        );
        await expectLater(
          find.byType(RepaintBoundary).first,
          matchesGoldenFile('goldens/profile_frame_${tier.wire}_profile.png'),
          skip: _ciPixelGoldenSkip,
        );
      }, skip: _ciPixelGoldenSkip);
    }
  });

  group('profile frame pixel goldens — compact size', () {
    for (final tier in ProfileFrameTier.values) {
      testWidgets('${tier.wire}_compact', (tester) async {
        await _pumpFrame(
          tester,
          tier: tier,
          layout: ProfileFrameLayout.compact,
        );
        await expectLater(
          find.byType(RepaintBoundary).first,
          matchesGoldenFile('goldens/profile_frame_${tier.wire}_compact.png'),
          skip: _ciPixelGoldenSkip,
        );
      }, skip: _ciPixelGoldenSkip);
    }
  });
}