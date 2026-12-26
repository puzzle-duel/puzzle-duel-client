import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/application/game_constants.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_haptics.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_celestial_feedback_config.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/score_flight_overlay.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

({AnimationScript script, MoveApplied applied}) _scriptWithCascade({
  int minWaves = 1,
}) {
  final generated = generateChallenge(
    ChallengeGenerationConfig.profile(DifficultyProfile.easy),
    kUatChallengeSeed,
  ) as GeneratedChallenge;

  MoveApplied? best;
  Piece? placed;
  GameState? pre;
  for (var offer = 0; offer < 3; offer++) {
    if (!generated.state.offers[offer].isSelectable) continue;
    for (var r = 0; r < generated.state.boardSize; r++) {
      for (var c = 0; c < generated.state.boardSize; c++) {
        final tap = Coordinate(row: r, column: c);
        if (generated.state.blocked.contains(tap)) continue;
        if (generated.state.cells[r][c] != null) continue;
        final result = applyMove(
          generated.state,
          Move(offerIndex: offer, tap: tap),
        );
        if (result is! MoveApplied) continue;
        if (result.waves.length < minWaves) continue;
        if (best == null || result.waves.length > best.waves.length) {
          best = result;
          placed = generated.state.offers[offer].pieceOrNull;
          pre = generated.state;
        }
      }
    }
  }
  expect(best, isNotNull, reason: 'expected a MoveApplied with waves');
  expect(placed, isNotNull);
  expect(pre, isNotNull);
  final applied = best!;
  return (
    script: AnimationScript(
      generation: 3,
      resolutionId: 42,
      preState: pre!,
      applied: applied,
      placedPiece: placed!,
    ),
    applied: applied,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    PracticeCelestialFeedbackConfig.debugOverride = null;
  });

  testWidgets('score heat escalates at 4/5/6 and expires after 4s', (
    tester,
  ) async {
    final feedback = Gameplay2PracticeFeedbackController(
      audio: RecordingGameplay2Audio(),
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
    );
    addTearDown(feedback.dispose);
    final packed = _scriptWithCascade();
    const scoreKey = Key('burning-score-test');
    const flameKey = Key('hud-score-flame');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HudScoreReadout(
            score: 12345,
            pulse: 0,
            style: const TextStyle(fontSize: 22),
            textKey: scoreKey,
            feedback: feedback,
          ),
        ),
      ),
    );
    final initialSize = tester.getSize(find.byKey(scoreKey));
    feedback.beginResolution(packed.script, reducedMotion: false);
    expect(feedback.scoreHeatTier, 0);
    feedback.handleStep(AnimationStep.clear(4, const []));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 170));
    expect(feedback.scoreHeatTier, 4);
    expect(find.byKey(const Key('hud-score-heat-4')), findsOneWidget);
    expect(find.byKey(flameKey), findsNothing);
    feedback.handleStep(AnimationStep.clear(5, const []));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 170));
    expect(feedback.scoreHeatTier, 5);
    expect(find.byKey(const Key('hud-score-heat-5')), findsOneWidget);
    expect(find.byKey(flameKey), findsNothing);
    feedback.handleStep(AnimationStep.clear(6, const []));
    await tester.pump();
    expect(feedback.scoreFlameActive, isTrue);
    expect(feedback.scoreHeatTier, 6);
    expect(find.byKey(flameKey), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 170));
    expect(tester.widget<Text>(find.byKey(scoreKey)).style?.color,
      const Color(0xFFFFF3DB));
    expect(find.ancestor(of: find.byKey(scoreKey), matching: find.byType(ShaderMask)), findsNothing);
    expect(tester.widget<Text>(find.byKey(scoreKey)).data, '12345');
    expect(tester.getSize(find.byKey(scoreKey)), initialSize);
    final serial = feedback.scoreFlameSerial;
    feedback.handleStep(AnimationStep.clear(7, const []));
    feedback.handleStep(AnimationStep.clear(4, const []));
    expect(feedback.scoreHeatTier, 6);
    feedback.handleStep(const AnimationStep.settle());
    expect(feedback.scoreFlameSerial, serial);
    await tester.pump(const Duration(milliseconds: 3829));
    expect(find.byKey(flameKey), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2));
    expect(find.byKey(flameKey), findsNothing);
    expect(feedback.scoreFlameActive, isFalse);
    expect(feedback.scoreHeatTier, 0);
    expect(tester.widget<Text>(find.byKey(scoreKey)).data, '12345');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('score flame cancels for background and new round', (
    tester,
  ) async {
    final feedback = Gameplay2PracticeFeedbackController(
      audio: RecordingGameplay2Audio(),
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
    );
    addTearDown(feedback.dispose);
    final packed = _scriptWithCascade();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: HudScoreReadout(
            score: 900,
            pulse: 0,
            style: const TextStyle(fontSize: 22),
            feedback: feedback,
          ),
        ),
      ),
    );
    feedback.beginResolution(packed.script, reducedMotion: false);
    feedback.handleStep(AnimationStep.clear(6, const []));
    await tester.pump();
    final flame = find.byKey(const Key('hud-score-flame'));
    expect(flame, findsOneWidget);
    expect(tester.widget<CustomPaint>(flame).painter, isNull);
    feedback.enterBackground();
    await tester.pump();
    expect(flame, findsNothing);
    feedback.leaveBackground();
    feedback.cancelActive();
    feedback.beginResolution(packed.script, reducedMotion: false);
    feedback.handleStep(AnimationStep.clear(6, const []));
    await tester.pump();
    expect(flame, findsOneWidget);
    feedback.cancelActive();
    await tester.pump();
    expect(flame, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('staging activation defaults on; rollback define path is testable', () {
    PracticeCelestialFeedbackConfig.debugOverride = true;
    expect(PracticeCelestialFeedbackConfig.enabled, isTrue);
    PracticeCelestialFeedbackConfig.debugOverride = false;
    expect(PracticeCelestialFeedbackConfig.enabled, isFalse);
  });

  test('tray selection emits only on user-selected index changes', () {
    final audio = RecordingGameplay2Audio();
    final haptics = RecordingHapticTransport();
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: Gameplay2HapticDirector(transport: haptics),
    );
    int? selected;
    void tap(int index, {bool accepted = true}) {
      applyTraySelection(
        select: (i) {
          if (accepted) selected = selected == i ? null : i;
        },
        readSelection: () => selected,
        feedback: feedback,
        index: index,
      );
    }

    tap(0);
    tap(1);
    tap(2);
    tap(2); // deselect
    tap(0, accepted: false);
    selected = 1; // automatic refresh: no user callback
    expect(audio.events, List.filled(3, Gameplay2SfxId.selection));
    feedback.syncAudioMuted(true);
    tap(2);
    feedback.syncAudioMuted(false);
    feedback.enterBackground();
    tap(0);
    feedback.leaveBackground();
    feedback.dispose();
    tap(1);
    expect(audio.events, List.filled(3, Gameplay2SfxId.selection));
    expect(haptics.plays, isEmpty);
  });

  test('accepted placement produces exactly one celestial place cue', () {
    final audio = RecordingGameplay2Audio();
    final transport = RecordingHapticTransport();
    final haptics = Gameplay2HapticDirector(transport: transport);
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: haptics,
    );
    final packed = _scriptWithCascade();
    feedback.beginResolution(packed.script, reducedMotion: false);
    feedback.handleStep(
      AnimationStep.place(packed.script.landing, packed.script.placedPiece),
    );
    feedback.handleStep(
      AnimationStep.place(packed.script.landing, packed.script.placedPiece),
    );

    expect(audio.events.where((e) => e == Gameplay2SfxId.place), [
      Gameplay2SfxId.place,
    ]);
    expect(haptics.patterns.where((p) => p.id == 'place').length, 1);
    feedback.dispose();
  });

  test('ranked pending placement cues once, including reduced-motion ACK', () {
    final audio = RecordingGameplay2Audio();
    final transport = RecordingHapticTransport();
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: Gameplay2HapticDirector(transport: transport),
    );
    addTearDown(feedback.dispose);
    final original = _scriptWithCascade().script;
    final pending = PendingRankedPlacement(
      generation: original.generation,
      beforeHash: 'pinned',
      landing: original.landing,
      piece: original.placedPiece,
    );
    feedback.notePendingRankedPlacement(pending);
    feedback.notePendingRankedPlacement(pending);
    expect(audio.events, [Gameplay2SfxId.place]);
    expect(feedback.haptics.patterns.where((p) => p.id == 'place').length, 1);
    expect(feedback.comboCue, isNull);
    final confirmed = AnimationScript(
      generation: original.generation,
      resolutionId: original.resolutionId,
      preState: original.preState,
      applied: original.applied,
      placedPiece: original.placedPiece,
      pendingRankedPlacement: pending,
    );
    feedback.beginResolution(confirmed, reducedMotion: true);
    expect(audio.events.where((e) => e == Gameplay2SfxId.place).length, 1);
    expect(feedback.haptics.patterns.where((p) => p.id == 'place').length, 1);
    expect(audio.events.any((e) => e.isCelestialExplosion), isTrue);
  });

  test('rejected placement routes to celestial reject without haptic', () {
    final audio = RecordingGameplay2Audio();
    final transport = RecordingHapticTransport();
    final haptics = Gameplay2HapticDirector(transport: transport);
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: haptics,
    );
    feedback.handleRejected();
    feedback.handleRejected();
    expect(audio.events, [Gameplay2SfxId.reject]);
    expect(haptics.patterns, isEmpty);
    feedback.dispose();
  });

  test('W1–W6+ clear waves map to shared explosion + haptic profiles', () {
    final audio = RecordingGameplay2Audio();
    final transport = RecordingHapticTransport();
    final haptics = Gameplay2HapticDirector(transport: transport);
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: haptics,
    );
    final packed = _scriptWithCascade();
    // Force a 7-wave identity for profile mapping without inventing engine waves.
    feedback.beginResolution(
      packed.script,
      reducedMotion: false,
      waveCountOverride: 7,
    );
    for (var wave = 1; wave <= 7; wave++) {
      feedback.handleStep(
        AnimationStep.clear(wave, [Coordinate(row: 0, column: 0)]),
        clearCells: [(row: 0, col: 0, shape: Shape.circle)],
      );
    }

    expect(audio.events.where((e) => e.isCelestialExplosion).toList(), [
      Gameplay2SfxId.clearWave1,
      Gameplay2SfxId.clearWave2,
      Gameplay2SfxId.clearWave3,
      Gameplay2SfxId.clearWave4,
      Gameplay2SfxId.clearWave5,
      Gameplay2SfxId.clearWave6,
      Gameplay2SfxId.clearWave6,
    ]);
    expect(haptics.patterns.map((p) => p.id).toList(), [
      'w1',
      'w2',
      'w3',
      'w4',
      'w5',
      'w6',
      'w6',
    ]);
    expect(feedback.comboCue?.wave, 7);
    expect(feedback.comboCue?.bonusPoints, 0);
    expect(feedback.explosionFlash?.wave, 6);
    feedback.dispose();
  });

  test('combo escalation retargets without inventing bonus text', () {
    final feedback = Gameplay2PracticeFeedbackController(
      audio: RecordingGameplay2Audio(),
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
    );
    final packed = _scriptWithCascade();
    feedback.beginResolution(packed.script, reducedMotion: false);
    feedback.handleStep(
      AnimationStep.clear(2, [Coordinate(row: 1, column: 1)]),
      clearCells: [(row: 1, col: 1, shape: Shape.diamond)],
    );
    expect(feedback.comboCue?.wave, 2);
    feedback.handleStep(
      AnimationStep.clear(3, [Coordinate(row: 2, column: 2)]),
      clearCells: [(row: 2, col: 2, shape: Shape.triangle)],
    );
    expect(feedback.comboCue?.wave, 3);
    expect(feedback.comboCue?.bonusPoints, 0);
    feedback.handleStep(
      AnimationStep.clear(2, [Coordinate(row: 0, column: 0)]),
      clearCells: [(row: 0, col: 0, shape: Shape.circle)],
    );
    expect(feedback.comboCue?.wave, 3, reason: 'must not downgrade');
    feedback.dispose();
  });

  test('mute and haptics preferences stay independent', () {
    final audio = RecordingGameplay2Audio();
    final haptics = Gameplay2HapticDirector(
      transport: RecordingHapticTransport(),
    );
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: haptics,
    );
    final packed = _scriptWithCascade();
    feedback.beginResolution(packed.script, reducedMotion: false);
    feedback.syncAudioMuted(true);
    feedback.handleStep(
      AnimationStep.place(packed.script.landing, packed.script.placedPiece),
    );
    expect(audio.events, isEmpty);
    expect(haptics.patterns.map((p) => p.id), ['place']);

    feedback.syncAudioMuted(false);
    feedback.setHapticsEnabled(false);
    feedback.handleStep(
      AnimationStep.clear(1, [Coordinate(row: 0, column: 0)]),
      clearCells: [(row: 0, col: 0, shape: Shape.circle)],
    );
    expect(audio.events.where((e) => e.isCelestialExplosion), [
      Gameplay2SfxId.clearWave1,
    ]);
    expect(haptics.patterns.map((p) => p.id), ['place']);
    feedback.dispose();
  });

  test('reduced motion keeps typography/haptics and drops explosion flash', () {
    final audio = RecordingGameplay2Audio();
    final haptics = Gameplay2HapticDirector(
      transport: RecordingHapticTransport(),
    );
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: haptics,
    );
    final packed = _scriptWithCascade(minWaves: 1);
    feedback.beginResolution(packed.script, reducedMotion: true);
    expect(audio.events, isNotEmpty);
    expect(haptics.patterns, isNotEmpty);
    expect(feedback.explosionFlash, isNull);
    if (packed.applied.waves.length >= 2) {
      expect(feedback.comboCue?.wave, packed.applied.waves.length);
      expect(feedback.comboCue?.bonusPoints, 0);
    }
    feedback.dispose();
  });

  test('restart cancel drops stale cues and pending finale', () {
    final audio = RecordingGameplay2Audio();
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
    );
    final packed = _scriptWithCascade();
    feedback.beginResolution(packed.script, reducedMotion: false);
    feedback.handleStep(
      AnimationStep.clear(3, [Coordinate(row: 0, column: 0)]),
      clearCells: [(row: 0, col: 0, shape: Shape.circle)],
    );
    expect(feedback.comboCue, isNotNull);
    feedback.handleGameEnded(identity: 'practice-finale-stale');
    feedback.cancelActive();
    expect(feedback.comboCue, isNull);
    expect(feedback.explosionFlash, isNull);
    audio.elapse(5000);
    expect(
      audio.events.where((e) => e == Gameplay2SfxId.gameEnd),
      isEmpty,
      reason: 'cancel must drop a pending Finale',
    );
    feedback.dispose();
  });

  test('game completion arms Finale exactly once per identity', () {
    final audio = RecordingGameplay2Audio();
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
    );
    final packed = _scriptWithCascade();
    feedback.beginResolution(packed.script, reducedMotion: false);
    feedback.handleStep(
      AnimationStep.place(packed.script.landing, packed.script.placedPiece),
    );
    feedback.handleGameEnded(identity: 'practice-finale-once');
    feedback.handleGameEnded(identity: 'practice-finale-once');
    audio.elapse(5000);
    expect(audio.events.where((e) => e == Gameplay2SfxId.gameEnd), [
      Gameplay2SfxId.gameEnd,
    ]);
    feedback.dispose();
  });

  test('authoritative Practice cascade drives one impact per clear wave', () {
    final audio = RecordingGameplay2Audio();
    final haptics = Gameplay2HapticDirector(
      transport: RecordingHapticTransport(),
    );
    final feedback = Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: haptics,
    );
    final packed = _scriptWithCascade(minWaves: 1);
    feedback.beginResolution(packed.script, reducedMotion: false);
    feedback.handleStep(
      AnimationStep.place(packed.script.landing, packed.script.placedPiece),
    );
    for (final wave in packed.script.waves) {
      feedback.handleStep(
        AnimationStep.clear(wave.wave, wave.cleared),
        clearCells: [
          for (final c in wave.cleared)
            (row: c.row, col: c.column, shape: Shape.circle),
        ],
      );
    }
    feedback.handleStep(const AnimationStep.settle());

    final explosions = audio.events
        .where((e) => e.isCelestialExplosion)
        .toList();
    expect(explosions.length, packed.script.waves.length);
    expect(
      haptics.patterns.where((p) => p.id.startsWith('w')).length,
      packed.script.waves.length,
    );
    expect(audio.events.where((e) => e == Gameplay2SfxId.bonus), isEmpty);
    expect(audio.events.where((e) => e == Gameplay2SfxId.wild), isEmpty);
    feedback.dispose();
  });
}
