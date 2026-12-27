import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

Piece p(Shape shape, Direction direction) =>
    Piece(shape: shape, direction: direction);

GameState startBoard({bool sharedPattern = false}) {
  final changedStone = sharedPattern
      ? p(Shape.circle, Direction.up)
      : p(Shape.diamond, Direction.down);
  return parseInitialGameState({
    'rulesVersion': 'core-001.v2',
    'boardSize': 5,
    'moveLimit': 8,
    'blocked': const <List<int>>[],
    'cells': [
      [
        p(Shape.triangle, Direction.right).toJson(),
        p(Shape.diamond, Direction.down).toJson(),
        p(Shape.circle, Direction.left).toJson(),
        p(Shape.triangle, Direction.up).toJson(),
        p(Shape.circle, Direction.right).toJson(),
      ],
      [
        null,
        p(Shape.triangle, Direction.up).toJson(),
        p(Shape.triangle, Direction.down).toJson(),
        p(Shape.circle, Direction.up).toJson(),
        changedStone.toJson(),
      ],
      [
        null,
        null,
        p(Shape.circle, Direction.up).toJson(),
        p(Shape.circle, Direction.up).toJson(),
        null,
      ],
      [
        p(Shape.diamond, Direction.left).toJson(),
        p(Shape.diamond, Direction.left).toJson(),
        null,
        null,
        p(Shape.diamond, Direction.left).toJson(),
      ],
      [
        p(Shape.circle, Direction.down).toJson(),
        p(Shape.circle, Direction.down).toJson(),
        null,
        p(Shape.triangle, Direction.right).toJson(),
        null,
      ],
    ],
    'offers': [
      p(Shape.circle, Direction.down).toJson(),
      p(Shape.circle, Direction.up).toJson(),
      p(Shape.diamond, Direction.up).toJson(),
    ],
    'futurePieces': [
      for (var i = 0; i < 7; i++)
        p(Shape.values[i % 3], Direction.values[i % 4]).toJson(),
    ],
    'turnsUsed': 0,
    'score': 0,
    'status': 'in_progress',
  });
}

PracticeDynamicFunSupply supplyFor(int seed) => PracticeDynamicFunSupply(
  sessionSeed: seed,
  cycleIndex: 0,
  remainingPool: buildDynamicFunPermutationPool(
    sessionSeed: seed,
    cycleIndex: 0,
  ),
  recentShapes: const [],
  generatedCount: 0,
);

void expectSequential(MoveApplied applied, List<int> cumulative) {
  expect(applied.waves.length, cumulative.length);
  expect(applied.comboCount, cumulative.last);
  expect(applied.cumulativeComboByWave, cumulative);
  for (final wave in applied.waves) {
    expect(wave.matchGroupCount, 1);
  }
}

void main() {
  const seed = 7;
  final moves = [
    Move(offerIndex: 0, tap: Coordinate(row: 4, column: 2)),
    Move(offerIndex: 1, tap: Coordinate(row: 3, column: 1)),
    Move(offerIndex: 1, tap: Coordinate(row: 0, column: 2)),
  ];

  test('continuous tutorial chain is three legal celestial moves', () {
    var state = startPinnedCelestialPractice(
      board: startBoard(),
      supply: supplyFor(seed),
      queueSeed: seed,
    );
    final expected = [
      [1],
      [1, 2],
      [1, 2, 3, 4, 5],
    ];
    final scores = [300, 1200, 5700];
    for (var i = 0; i < moves.length; i++) {
      final beforeScore = state.board.score;
      final beforeTurns = state.board.turnsUsed;
      final beforeQueue = state.nextRowIndex;
      final outcome = applyCelestialPracticeMove(state, moves[i]);
      expect(outcome.result, isA<MoveApplied>());
      final applied = outcome.result as MoveApplied;
      expectSequential(applied, expected[i]);
      expect(applied.finalState.score, scores[i]);
      expect(applied.finalState.score, greaterThan(beforeScore));
      expect(applied.finalState.turnsUsed, beforeTurns + 1);
      expect(outcome.state.nextRowIndex, greaterThan(beforeQueue));
      if (i == 2) {
        expect(
          state.board.offers[moves[i].offerIndex].pieceOrNull?.shape,
          Shape.diamond,
        );
      }
      state = outcome.state;
    }
    expect(state.board.turnsUsed, 3);
    expect(state.board.score, 5700);
  });

  test('shared tutorial keeps three moves and five-wave finale', () {
    var state = startSharedPatternPinnedCelestialPractice(
      board: startBoard(sharedPattern: true),
      supply: supplyFor(seed),
      queueSeed: seed,
    );
    expect(state.rulesId, kSharedPatternCelestialPracticeRules);
    expect(scanSharedPatternGroups(state.board.cells).foundMatch, isFalse);
    final sharedMoves = [
      moves[0],
      moves[1],
      Move(offerIndex: 2, tap: Coordinate(row: 0, column: 2)),
    ];
    final scores = [300, 1200, 6100];
    final cumulative = [
      [1],
      [1, 2],
      [1, 2, 3, 4, 5],
    ];
    for (var i = 0; i < sharedMoves.length; i++) {
      final before = state;
      if (i == 2) {
        expect(
          state.board.offers[sharedMoves[i].offerIndex].pieceOrNull?.shape,
          Shape.diamond,
        );
      }
      final outcome = applyCelestialPracticeMove(state, sharedMoves[i]);
      expect(outcome.result, isA<MoveApplied>());
      final applied = outcome.result as MoveApplied;
      expectSequential(applied, cumulative[i]);
      expect(applied.finalState.score, scores[i]);
      expect(applied.finalState.turnsUsed, i + 1);
      expect(outcome.state.nextRowIndex, greaterThan(before.nextRowIndex));
      expect(outcome.state.rulesId, kSharedPatternCelestialPracticeRules);
      expect(
        scanSharedPatternGroups(outcome.state.board.cells).foundMatch,
        isFalse,
      );
      state = outcome.state;
    }
  });
}
