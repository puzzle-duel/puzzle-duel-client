import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

Piece p(Shape shape, Direction direction) =>
    Piece(shape: shape, direction: direction);

GameState board({
  required List<List<Piece?>> cells,
  required List<Piece> offers,
}) {
  return parseInitialGameState({
    'rulesVersion': 'core-001.v2',
    'boardSize': 5,
    'moveLimit': 8,
    'blocked': const [],
    'cells': [
      for (final row in cells) [for (final piece in row) piece?.toJson()],
    ],
    'offers': [for (final offer in offers) offer.toJson()],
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
  final move1 = board(
    cells: [
      [
        p(Shape.circle, Direction.left),
        p(Shape.circle, Direction.left),
        null,
        null,
        null,
      ],
      [null, null, null, null, null],
      [null, null, null, null, null],
      [null, null, null, null, null],
      [null, null, null, null, null],
    ],
    offers: [
      p(Shape.circle, Direction.up),
      p(Shape.diamond, Direction.down),
      p(Shape.triangle, Direction.left),
    ],
  );
  final move2 = board(
    cells: [
      [
        p(Shape.circle, Direction.left),
        p(Shape.circle, Direction.left),
        null,
        null,
        null,
      ],
      [null, null, null, null, null],
      [null, null, null, null, null],
      [null, null, null, null, null],
      [
        p(Shape.diamond, Direction.down),
        p(Shape.diamond, Direction.down),
        null,
        p(Shape.diamond, Direction.left),
        null,
      ],
    ],
    offers: [
      p(Shape.circle, Direction.up),
      p(Shape.diamond, Direction.down),
      p(Shape.triangle, Direction.left),
    ],
  );
  final move3 = board(
    cells: [
      [
        p(Shape.circle, Direction.right),
        p(Shape.diamond, Direction.right),
        null,
        p(Shape.diamond, Direction.down),
        p(Shape.diamond, Direction.left),
      ],
      [
        p(Shape.circle, Direction.up),
        p(Shape.circle, Direction.right),
        null,
        null,
        null,
      ],
      [
        p(Shape.diamond, Direction.up),
        p(Shape.diamond, Direction.up),
        null,
        p(Shape.triangle, Direction.up),
        p(Shape.circle, Direction.up),
      ],
      [
        p(Shape.triangle, Direction.left),
        p(Shape.triangle, Direction.down),
        p(Shape.circle, Direction.up),
        p(Shape.triangle, Direction.left),
        p(Shape.circle, Direction.up),
      ],
      [
        p(Shape.circle, Direction.right),
        null,
        p(Shape.circle, Direction.right),
        p(Shape.circle, Direction.right),
        null,
      ],
    ],
    offers: [
      p(Shape.triangle, Direction.down),
      p(Shape.diamond, Direction.down),
      p(Shape.triangle, Direction.left),
    ],
  );

  test('tutorial move 1 is a real first match', () {
    final applied = applyMove(
      move1,
      Move(offerIndex: 0, tap: Coordinate(row: 0, column: 2)),
    ) as MoveApplied;
    expectSequential(applied, const [1]);
    expect(applied.scoreDelta, 300);
  });

  test('tutorial move 2 is a real two-wave combo', () {
    final applied = applyMove(
      move2,
      Move(offerIndex: 0, tap: Coordinate(row: 0, column: 2)),
    ) as MoveApplied;
    expectSequential(applied, const [1, 2]);
    expect(applied.waves[1].moved, isEmpty);
    expect(applied.scoreDelta, 900);
  });

  test('tutorial move 3 is a real five-wave combo', () {
    final applied = applyMove(
      move3,
      Move(offerIndex: 1, tap: Coordinate(row: 1, column: 2)),
    ) as MoveApplied;
    expectSequential(applied, const [1, 2, 3, 4, 5]);
    expect(applied.scoreDelta, 4500);
  });

  test('celestial tutorial wraps keep combo and emit one row per combo', () {
    final cases = [
      (move1, Move(offerIndex: 0, tap: Coordinate(row: 0, column: 2)), 0, [1]),
      (
        move2,
        Move(offerIndex: 0, tap: Coordinate(row: 0, column: 2)),
        0,
        [1, 2],
      ),
      (
        move3,
        Move(offerIndex: 1, tap: Coordinate(row: 1, column: 2)),
        2,
        [1, 2, 3, 4, 5],
      ),
    ];
    for (final entry in cases) {
      final pinned = startPinnedCelestialPractice(
        board: entry.$1,
        supply: supplyFor(entry.$3),
        queueSeed: entry.$3,
      );
      final outcome = applyCelestialPracticeMove(pinned, entry.$2);
      expect(outcome.result, isA<MoveApplied>());
      final applied = outcome.result as MoveApplied;
      expect(outcome.seamWaves, isEmpty);
      expect(outcome.flowSteps.length, entry.$4.last);
      expectSequential(applied, entry.$4);
    }
  });
}
