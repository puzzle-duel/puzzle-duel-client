import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  for (final difficulty in DifficultyProfile.values) {
    final description = 'final Practice obstacle-free: $difficulty';
    test(description, () {
      final challenge = generateFinalPatternPracticeChallenge(
        difficulty: difficulty,
        seed: 42,
      ) as PracticeDynamicFunChallenge;
      final state = startFinalPatternCelestialPractice(challenge);
      final old = generateSharedPatternPracticeChallenge(
        difficulty: difficulty,
        seed: 42,
      ) as PracticeDynamicFunChallenge;
      expect(challenge.generatorVersion, kFinalPatternPracticeSupplyGenerator);
      expect(state.rulesId, kFinalPatternCelestialPracticeRules);
      expect(challenge.balance.obstacleCount, 0);
      expect(challenge.state.blocked, isEmpty);
      expect(state.board.blocked, isEmpty);
      expect(old.state.blocked, isNotEmpty);
      expect(state.board.moveLimit, celestialPracticeMoveLimit(difficulty));
      expect(state.board.boardSize, old.state.boardSize);
      expect(
        state.board.cells.expand((row) => row).whereType<Piece>().length,
        old.balance.occupiedCount,
      );
      expect(scanSharedPatternGroupsV2(state.board.cells).foundMatch, false);
      expect(
        () => startSharedPatternCelestialPractice(challenge),
        throwsArgumentError,
      );
      expect(
        () => startFinalPatternCelestialPractice(old),
        throwsArgumentError,
      );
      expect(
        startFinalPatternCelestialPractice(
          generateFinalPatternPracticeChallenge(
            difficulty: difficulty,
            seed: 42,
          ) as PracticeDynamicFunChallenge,
        ).toJson(),
        state.toJson(),
      );
      CelestialPracticeMove? best;
      for (var row = 0; row < state.board.boardSize; row++) {
        for (var column = 0; column < state.board.boardSize; column++) {
          if (state.board.cells[row][column] != null) continue;
          final result = applyCelestialPracticeMove(
            state,
            Move(
              offerIndex: 0,
              tap: Coordinate(row: row, column: column),
            ),
          );
          expect(result.result, isA<MoveApplied>());
          final applied = result.result as MoveApplied;
          if (best == null ||
              applied.scoreDelta > (best.result as MoveApplied).scoreDelta) {
            best = result;
          }
        }
      }
      expect(best, isNotNull);
      final next = best!.state;
      expect(next.board.blocked, isEmpty);
      expect(next.board.turnsUsed, 1);
      expect(next.queue, hasLength(4));
      expect(scanSharedPatternGroupsV2(next.board.cells).foundMatch, false);
    });
  }
}
