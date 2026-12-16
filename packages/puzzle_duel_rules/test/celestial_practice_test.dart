import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

const circleRight = Piece(shape: Shape.circle, direction: Direction.right);
const diamondRight = Piece(shape: Shape.diamond, direction: Direction.right);
const diamondUp = Piece(shape: Shape.diamond, direction: Direction.up);
const diamondLeft = Piece(shape: Shape.diamond, direction: Direction.left);
const triangleRight = Piece(shape: Shape.triangle, direction: Direction.right);
const triangleUp = Piece(shape: Shape.triangle, direction: Direction.up);
const triangleLeft = Piece(shape: Shape.triangle, direction: Direction.left);

PracticeDynamicFunChallenge fixture(int seed) {
  final cells = List.generate(7, (_) => List<Piece?>.filled(7, null));
  // First player clear at row 1. Directional shift then creates two disjoint
  // groups at rows 3 and 5: right -> col 1, blocked up -> col 2, left -> col 3.
  cells[1][1] = circleRight;
  cells[1][2] = circleRight;
  cells[3][0] = diamondRight;
  cells[3][2] = diamondUp;
  cells[3][4] = diamondLeft;
  cells[5][0] = triangleRight;
  cells[5][2] = triangleUp;
  cells[5][4] = triangleLeft;
  final board = parseInitialGameState({
    'rulesVersion': 'core-001.v2',
    'boardSize': 7,
    'moveLimit': 20,
    'blocked': [
      [2, 2],
      [4, 2],
    ],
    'cells': [
      for (final row in cells) [for (final piece in row) piece?.toJson()],
    ],
    'offers': [circleRight.toJson(), diamondUp.toJson(), triangleLeft.toJson()],
    'futurePieces': [for (var i = 0; i < 19; i++) circleRight.toJson()],
    'turnsUsed': 0,
    'score': 0,
    'status': 'in_progress',
  });
  return PracticeDynamicFunChallenge(
    seed: seed,
    profile: DifficultyProfile.hard,
    balance: PracticeComboBalanceProfile.of(DifficultyProfile.hard),
    state: board,
    supply: PracticeDynamicFunSupply(
      sessionSeed: seed,
      cycleIndex: 0,
      remainingPool: buildDynamicFunPermutationPool(
        sessionSeed: seed,
        cycleIndex: 0,
      ),
      recentShapes: const [],
      generatedCount: 0,
    ),
    generatorVersion: kPracticeDynamicFunGeneratorV1,
    balanceLabel: kPracticeDynamicFunBalanceV1,
    candidateAttempts: 1,
    selectedScore: 0,
    candidateIndex: 0,
  );
}

void main() {
  test('three earned groups in two waves transport exactly three rows', () {
    final move = Move(offerIndex: 0, tap: Coordinate(row: 1, column: 0));
    CelestialPracticeState? selected;
    for (var seed = 0; seed < 256; seed++) {
      final trial = startCelestialPractice(fixture(seed));
      final outcome = applyCelestialPracticeMove(trial, move);
      if (outcome.result is MoveApplied && outcome.seamWaves.isEmpty) {
        selected = trial;
        break;
      }
    }
    expect(selected, isNotNull);
    final state = selected!;
    final legacy = applyMove(state.board, move) as MoveApplied;
    expect(legacy.cascadeDepth, 2);
    expect(legacy.comboCount, 3);
    final snapshot = state.toJson();
    final candidate = applyCelestialPracticeMove(state, move);
    expect(candidate.result, isA<MoveApplied>());
    final applied = candidate.result as MoveApplied;
    expect(applied.comboCount, 3);
    expect(applied.scoreDelta, legacy.scoreDelta);
    expect(applied.turnsUsed, 1);
    expect(candidate.flowSteps, hasLength(3));
    expect(candidate.state.nextRowIndex, kCelestialQueueDepth + 3);
    for (var i = 0; i < 3; i++) {
      expect(
        candidate.flowSteps[i].entered.map((cell) => cell.piece).toList(),
        state.queue[i],
      );
    }
    expect(candidate.state.board.blocked, [Coordinate(row: 5, column: 2)]);
    expect(candidate.state.board.hasOrthogonalRun, isFalse);
    expect(candidate.state.board.offers[1], state.board.offers[1]);
    expect(candidate.state.board.offers[2], state.board.offers[2]);
    expect(
      candidate.state.toJson(),
      applyCelestialPracticeMove(state, move).state.toJson(),
    );
    expect(state.toJson(), snapshot);
  });

  test('queued vertical seam earns extra score, combo and FIFO rows', () {
    CelestialPracticeState? candidate;
    for (var seed = 0; seed < 256; seed++) {
      final state = startCelestialPractice(fixture(seed));
      final hasSeam = List.generate(7, (c) => c).any((c) {
        final shape = state.queue[0][c]?.shape;
        return shape != null &&
            state.queue[1][c]?.shape == shape &&
            state.queue[2][c]?.shape == shape;
      });
      final outcome = applyCelestialPracticeMove(
        state,
        Move(offerIndex: 0, tap: Coordinate(row: 1, column: 0)),
      );
      if (hasSeam &&
          outcome.result is MoveApplied &&
          outcome.seamWaves.isNotEmpty) {
        candidate = state;
        break;
      }
    }
    expect(candidate, isNotNull);
    final state = candidate!;
    final move = Move(offerIndex: 0, tap: Coordinate(row: 1, column: 0));
    final legacy = applyMove(state.board, move) as MoveApplied;
    final result = applyCelestialPracticeMove(state, move);
    expect(result.result, isA<MoveApplied>());
    expect(result.seamWaves, isNotEmpty);
    final applied = result.result as MoveApplied;
    final extra = result.seamWaves.fold<int>(
      0,
      (total, seam) => total + seam.reward.matchGroupCount,
    );
    expect(extra, greaterThan(0));
    expect(applied.comboCount, 3 + extra);
    expect(result.flowSteps, hasLength(applied.comboCount));
    expect(
      result.state.nextRowIndex,
      kCelestialQueueDepth + applied.comboCount,
    );
    expect(applied.scoreDelta, greaterThan(legacy.scoreDelta));
    expect(
      applied.scoreDelta,
      applied.waves.fold<int>(0, (sum, w) => sum + w.scoreDelta),
    );
    expect(
      applied.waves.map((w) => w.wave).toList(),
      List.generate(applied.waves.length, (i) => i + 1),
    );
    var pending = legacy.comboCount;
    for (var row = 1; row <= result.flowSteps.length; row++) {
      expect(pending, greaterThan(0));
      pending--;
      for (final seam in result.seamWaves.where((s) => s.rowNumber == row)) {
        expect(
          seam.reward.scoreDelta,
          seam.match.uniqueClearedCount * 100 * seam.reward.wave,
        );
        pending += seam.reward.matchGroupCount;
      }
    }
    expect(pending, 0);
    expect(applied.turnsUsed, 1);
    expect(
      result.state.board.score,
      legacy.finalState.score + applied.scoreDelta - legacy.scoreDelta,
    );
    expect(
      result.state.toJson(),
      applyCelestialPracticeMove(state, move).state.toJson(),
    );
    expect(result.state.board.hasOrthogonalRun, isFalse);
  });

  test('reject is transactional and does not consume queue or offers', () {
    final state = startCelestialPractice(fixture(17));
    final result = applyCelestialPracticeMove(
      state,
      Move(offerIndex: 0, tap: Coordinate(row: 2, column: 2)),
    );
    expect(result.result, isA<MoveRejected>());
    expect(identical(result.state, state), isTrue);
    expect(result.flowSteps, isEmpty);
    expect(result.seamWaves, isEmpty);
  });

  test(
    'no combo matches legacy adaptive supply and leaves queue unchanged',
    () {
      final state = startCelestialPractice(fixture(17));
      final move = Move(offerIndex: 0, tap: Coordinate(row: 0, column: 0));
      final legacy = applyPracticeDynamicFunMove(
        state.board,
        move,
        supply: state.supply,
      );
      final result = applyCelestialPracticeMove(state, move);
      expect(result.result, isA<MoveApplied>());
      expect((result.result as MoveApplied).comboCount, 0);
      expect(result.flowSteps, isEmpty);
      expect(result.state.queue, state.queue);
      expect(result.state.nextRowIndex, state.nextRowIndex);
      expect(result.state.board, (legacy.result as MoveApplied).finalState);
      expect(result.state.supply.toJson(), legacy.supply.toJson());
    },
  );
}
