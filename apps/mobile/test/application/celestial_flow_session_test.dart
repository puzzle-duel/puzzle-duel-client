import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  test('candidate opt-in is isolated from normal and authoritative rounds', () {
    final session = GameSession();
    addTearDown(session.dispose);
    expect(
      session.startRound(
        profile: DifficultyProfile.easy,
        seed: 42,
        practiceComboFriendly: true,
        practiceDynamicFun: true,
        practiceCelestialFlow: true,
      ),
      isTrue,
    );
    expect(session.generatorVersionId, kCelestialPracticeGenerator);
    expect(session.view.celestialQueue, hasLength(kCelestialQueueDepth));
    session.returnToMenu();
    expect(session.view.celestialQueue, isNull);
    expect(
      session.startRound(
        profile: DifficultyProfile.easy,
        seed: 42,
        practiceComboFriendly: true,
        practiceDynamicFun: true,
      ),
      isTrue,
    );
    expect(session.generatorVersionId, kPracticeDynamicFunGeneratorV1);
    expect(session.view.celestialQueue, isNull);
    session.onAuthoritativeTap = (_, _) async {};
    expect(
      session.startRound(
        profile: DifficultyProfile.easy,
        seed: 42,
        practiceComboFriendly: true,
        practiceDynamicFun: true,
        practiceCelestialFlow: true,
      ),
      isTrue,
    );
    expect(session.view.celestialQueue, isNull);
  });

  test('earned flow keeps input locked and stale progress cannot mutate state', () {
    final session = GameSession();
    addTearDown(session.dispose);
    Move? earnedMove;
    for (var seed = 0; seed < 12 && earnedMove == null; seed++) {
      expect(
        session.startRound(
          profile: DifficultyProfile.easy,
          seed: seed,
          practiceComboFriendly: true,
          practiceDynamicFun: true,
          practiceCelestialFlow: true,
        ),
        isTrue,
      );
      final board = session.view.canonicalState!;
      for (var o = 0; o < 3 && earnedMove == null; o++) {
        for (var r = 0; r < board.boardSize && earnedMove == null; r++) {
          for (var c = 0; c < board.boardSize && earnedMove == null; c++) {
            final move = Move(
              offerIndex: o,
              tap: Coordinate(row: r, column: c),
            );
            final result = applyMove(board, move);
            if (result is MoveApplied && result.comboCount > 0) {
              earnedMove = move;
            }
          }
        }
      }
    }
    expect(earnedMove, isNotNull);
    final move = earnedMove!;
    final preQueue = session.view.celestialQueue!;
    session.selectOffer(move.offerIndex);
    expect(session.submitTap(move.tap), isTrue);
    final script = session.view.activeScript!;
    final flow = script.celestialFlow!;
    final canonical = session.view.canonicalState!;
    expect(flow.flowSteps, hasLength(script.applied.comboCount));
    expect(session.view.celestialQueue, preQueue);
    expect(session.view.acceptsInput, isFalse);
    expect(session.submitTap(move.tap), isFalse);
    session.showCelestialFlowProgress(
      generation: script.generation - 1,
      resolutionId: script.resolutionId,
      completed: 1,
    );
    expect(session.view.celestialQueue, preQueue);
    session.showCelestialFlowProgress(
      generation: script.generation,
      resolutionId: script.resolutionId,
      completed: 1,
    );
    expect(session.view.celestialQueue, [
      for (final row in flow.flowSteps.first.after.queue)
        [for (final cell in row) cell.piece],
    ]);
    expect(session.view.canonicalState, canonical);
    expect(session.view.acceptsInput, isFalse);
    session.skipResolution(
      generation: script.generation,
      resolutionId: script.resolutionId,
    );
    expect(session.view.activeScript, isNull);
    expect(session.view.celestialQueue, flow.state.queue);
    expect(session.view.canonicalState, canonical);
    session.returnToMenu();
    session.showCelestialFlowProgress(
      generation: script.generation,
      resolutionId: script.resolutionId,
      completed: 1,
    );
    expect(session.view.celestialQueue, isNull);
  });
}
