import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_haptics.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_combo_friendly_config.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    PracticeComboFriendlyConfig.debugOverride = null;
  });

  test('combo-friendly flag is independently testable', () {
    PracticeComboFriendlyConfig.debugOverride = true;
    expect(PracticeComboFriendlyConfig.enabled, isTrue);
    PracticeComboFriendlyConfig.debugOverride = false;
    expect(PracticeComboFriendlyConfig.enabled, isFalse);
  });

  test('[1,2] cumulative reward drives normal then HARİKA (3×) with one cue/wave', () {
    final audio = RecordingGameplay2Audio();
    final haptics = Gameplay2HapticDirector(
      transport: RecordingHapticTransport(),
    );
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: haptics,
    );

    final script = _scriptWithForcedCumulative(const [1, 3]);
    feedback.beginResolution(script, reducedMotion: false);

    feedback.handleStep(
      AnimationStep.clear(1, [Coordinate(row: 0, column: 0)]),
      clearCells: [(row: 0, col: 0, shape: Shape.circle)],
    );
    expect(feedback.comboCue, isNull, reason: '1× stays without headline');
    expect(
      audio.events.where((e) => e.isCelestialExplosion).toList(),
      [Gameplay2SfxId.clearWave1],
    );
    expect(haptics.patterns.map((p) => p.id).toList(), ['w1']);

    feedback.handleStep(
      AnimationStep.clear(2, [
        Coordinate(row: 1, column: 0),
        Coordinate(row: 1, column: 1),
        Coordinate(row: 1, column: 2),
        Coordinate(row: 2, column: 0),
        Coordinate(row: 2, column: 1),
        Coordinate(row: 2, column: 2),
      ]),
      clearCells: [
        (row: 1, col: 0, shape: Shape.diamond),
        (row: 1, col: 1, shape: Shape.diamond),
        (row: 1, col: 2, shape: Shape.diamond),
        (row: 2, col: 0, shape: Shape.triangle),
        (row: 2, col: 1, shape: Shape.triangle),
        (row: 2, col: 2, shape: Shape.triangle),
      ],
    );

    expect(feedback.comboCue?.wave, 3, reason: 'cumulative 3× → HARİKA');
    expect(feedback.explosionFlash?.cells, hasLength(6));
    expect(
      audio.events.where((e) => e.isCelestialExplosion).toList(),
      [
        Gameplay2SfxId.clearWave1,
        Gameplay2SfxId.clearWave3,
      ],
    );
    expect(haptics.patterns.map((p) => p.id).toList(), ['w1', 'w3']);
    feedback.dispose();
  });

  test('[1,2,1] ends at EFSANE (4×) without duplicate per-group cues', () {
    final audio = RecordingGameplay2Audio();
    final haptics = Gameplay2HapticDirector(
      transport: RecordingHapticTransport(),
    );
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: haptics,
    );
    final script = _scriptWithForcedCumulative(const [1, 3, 4]);
    feedback.beginResolution(script, reducedMotion: false);
    for (var wave = 1; wave <= 3; wave++) {
      feedback.handleStep(
        AnimationStep.clear(wave, [Coordinate(row: wave, column: 0)]),
        clearCells: [(row: wave, col: 0, shape: Shape.circle)],
      );
    }
    expect(feedback.comboCue?.wave, 4);
    expect(
      audio.events.where((e) => e.isCelestialExplosion),
      hasLength(3),
    );
    expect(haptics.patterns, hasLength(3));
    feedback.dispose();
  });
}

/// Builds a Practice script whose applied trace exposes the given cumulative
/// reward combos. Physical wave count matches [cumulative] length.
AnimationScript _scriptWithForcedCumulative(List<int> cumulative) {
  assert(cumulative.isNotEmpty);
  final base = generateChallenge(
        ChallengeGenerationConfig.profile(DifficultyProfile.easy),
        7,
      ) as GeneratedChallenge;

  MoveApplied? applied;
  for (var o = 0; o < 3 && applied == null; o++) {
    for (var r = 0; r < base.state.boardSize && applied == null; r++) {
      for (var c = 0; c < base.state.boardSize; c++) {
        if (base.state.cells[r][c] != null) continue;
        if (base.state.blocked.any((b) => b.row == r && b.column == c)) continue;
        final result = applyMove(
          base.state,
          Move(offerIndex: o, tap: Coordinate(row: r, column: c)),
        );
        if (result is MoveApplied && result.waves.isNotEmpty) {
          applied = result;
          break;
        }
      }
    }
  }
  expect(applied, isNotNull);

  final waves = <WaveResult>[
    for (var i = 0; i < cumulative.length; i++)
      WaveResult(
        wave: i + 1,
        cleared: [
          Coordinate(row: i % 5, column: 0),
        ],
        scoreDelta: 300 * (i + 1),
        moved: const [],
        matchGroupCount: i == 0
            ? cumulative[0]
            : cumulative[i] - cumulative[i - 1],
      ),
  ];

  final forced = MoveApplied(
    landing: applied!.landing,
    turnsUsed: applied.turnsUsed,
    scoreDelta: waves.fold<int>(0, (a, w) => a + w.scoreDelta),
    waves: waves,
    finalState: applied.finalState,
  );
  expect(forced.cumulativeComboByWave, cumulative);

  return AnimationScript(
    generation: 1,
    resolutionId: 99,
    preState: base.state,
    applied: forced,
    placedPiece: base.state.offers.first.pieceOrNull!,
  );
}
