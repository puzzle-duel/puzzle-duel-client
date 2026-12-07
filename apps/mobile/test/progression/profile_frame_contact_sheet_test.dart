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

/// Owner visual UAT artifact — not an approval of final artwork.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('renders all ten tiers contact sheet at production profile size',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(720, 420));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: GameTokens.bgDeep,
          body: Center(
            child: RepaintBoundary(
              child: ColoredBox(
                color: GameTokens.bgDeep,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final tier in ProfileFrameTier.values)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ProfileFrame(
                              photoUrl: null,
                              semanticLabel: tier.wire,
                              frameTier: tier,
                              layout: ProfileFrameLayout.profile,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              tier.wire,
                              style: const TextStyle(
                                color: GameTokens.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProfileFrame), findsNWidgets(10));
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/profile_frame_contact_sheet_v2.png'),
      skip: _ciPixelGoldenSkip,
    );
  }, skip: _ciPixelGoldenSkip);
}
