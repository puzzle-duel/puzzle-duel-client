import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_v3_candidate_painter.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

import 'load_material_fonts.dart';

bool get _ciPixelGoldenSkip {
  if (Platform.environment['PZD_FORCE_PROFILE_FRAME_GOLDENS'] == '1') {
    return false;
  }
  return Platform.environment.containsKey('CI') && !Platform.isMacOS;
}

Widget _v3Frame({
  required ProfileFrameTier tier,
  required ProfileFrameLayout layout,
  required bool reduceMotion,
}) {
  final photo = layout == ProfileFrameLayout.profile
      ? ProfileFrame.profilePhotoSize
      : ProfileFrame.compactPhotoSize;
  final outer = layout == ProfileFrameLayout.profile
      ? ProfileFrame.profileOuterSize
      : ProfileFrame.compactOuterSize;
  return SizedBox(
    width: outer,
    height: outer,
    child: CustomPaint(
      painter: ProfileFrameV3CandidatePainter(
        tier: tier,
        reduceMotion: reduceMotion,
        photoRadius: photo / 2,
        simplify: layout == ProfileFrameLayout.compact,
      ),
      child: Center(
        child: Container(
          width: photo,
          height: photo,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: GameTokens.surface,
            border: Border.all(color: GameTokens.border.withValues(alpha: 0.35)),
          ),
          child: Icon(
            Icons.person,
            size: photo * 0.55,
            color: GameTokens.textSecondary,
          ),
        ),
      ),
    ),
  );
}

/// Exact-footprint V3 candidate sheet for owner visual UAT.
/// Production [ProfileFrame] remains on prior geometry until approval.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(loadMaterialFontsForGoldens);

  testWidgets('V3 candidate contact sheet at approved 104/28 footprints',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 560));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'Roboto'),
        home: Scaffold(
          backgroundColor: GameTokens.bgDeep,
          body: Center(
            child: RepaintBoundary(
              child: ColoredBox(
                color: GameTokens.bgDeep,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'PREMIUM CANDIDATE — pending owner visual approval',
                        style: TextStyle(
                          color: GameTokens.textSecondary,
                          fontSize: 12,
                          fontFamily: 'Roboto',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          for (final tier in ProfileFrameTier.values)
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                _v3Frame(
                                  tier: tier,
                                  layout: ProfileFrameLayout.profile,
                                  reduceMotion: false,
                                ),
                                const SizedBox(height: 6),
                                _v3Frame(
                                  tier: tier,
                                  layout: ProfileFrameLayout.compact,
                                  reduceMotion: false,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${TournamentCopy(const Locale('en')).profileFramePrestigeName(tier)} / '
                                  '${TournamentCopy(const Locale('tr')).profileFramePrestigeName(tier)}',
                                  style: const TextStyle(
                                    color: GameTokens.textSecondary,
                                    fontSize: 9,
                                    fontFamily: 'Roboto',
                                  ),
                                ),
                              ],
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
    expect(ProfileFrame.profilePhotoSize, 104);
    expect(ProfileFrame.compactPhotoSize, 28);
    expect(ProfileFrame.profileOuterSize, 253);
    expect(ProfileFrame.compactOuterSize, 36);
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile('goldens/profile_frame_contact_sheet_v3_candidate.png'),
      skip: _ciPixelGoldenSkip,
    );
  }, skip: _ciPixelGoldenSkip);

  testWidgets('V3 candidate reduced-motion sheet keeps footprints', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 320));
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
                        _v3Frame(
                          tier: tier,
                          layout: ProfileFrameLayout.profile,
                          reduceMotion: true,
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
    await expectLater(
      find.byType(RepaintBoundary).first,
      matchesGoldenFile(
        'goldens/profile_frame_contact_sheet_v3_candidate_reduced_motion.png',
      ),
      skip: _ciPixelGoldenSkip,
    );
  }, skip: _ciPixelGoldenSkip);
}
