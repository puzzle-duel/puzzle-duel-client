import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Engine-validated tutorial boards. Presentation never invents waves or score.
final class TutorialFixture {
  const TutorialFixture({
    required this.id,
    required this.state,
    required this.queueSeed,
    required this.offerIndex,
    required this.tap,
    required this.expectedWaves,
    required this.expectedCombo,
    required this.expectedCumulative,
  });

  final String id;
  final GameState state;
  final int queueSeed;
  final int offerIndex;
  final Coordinate tap;
  final int expectedWaves;
  final int expectedCombo;
  final List<int> expectedCumulative;
}

Piece _p(Shape shape, Direction direction) =>
    Piece(shape: shape, direction: direction);

GameState _board({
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
        _p(Shape.values[i % 3], Direction.values[i % 4]).toJson(),
    ],
    'turnsUsed': 0,
    'score': 0,
    'status': 'in_progress',
  });
}

/// First match: two green circles, place the third. Up from row 0 lands in place.
final TutorialFixture kTutorialMove1 = TutorialFixture(
  id: 'tutorial-move-1-first-match',
  queueSeed: 0,
  offerIndex: 0,
  tap: Coordinate(row: 0, column: 2),
  expectedWaves: 1,
  expectedCombo: 1,
  expectedCumulative: const [1],
  state: _board(
    cells: [
      [
        _p(Shape.circle, Direction.left),
        _p(Shape.circle, Direction.left),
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
      _p(Shape.circle, Direction.up),
      _p(Shape.diamond, Direction.down),
      _p(Shape.triangle, Direction.left),
    ],
  ),
);

/// Canonical two-wave cascade (gameplay fixture 10), lifted to core-001.v2.
final TutorialFixture kTutorialMove2 = TutorialFixture(
  id: 'tutorial-move-2-first-combo',
  queueSeed: 0,
  offerIndex: 0,
  tap: Coordinate(row: 0, column: 2),
  expectedWaves: 2,
  expectedCombo: 2,
  expectedCumulative: const [1, 2],
  state: _board(
    cells: [
      [
        _p(Shape.circle, Direction.left),
        _p(Shape.circle, Direction.left),
        null,
        null,
        null,
      ],
      [null, null, null, null, null],
      [null, null, null, null, null],
      [null, null, null, null, null],
      [
        _p(Shape.diamond, Direction.down),
        _p(Shape.diamond, Direction.down),
        null,
        _p(Shape.diamond, Direction.left),
        null,
      ],
    ],
    offers: [
      _p(Shape.circle, Direction.up),
      _p(Shape.diamond, Direction.down),
      _p(Shape.triangle, Direction.left),
    ],
  ),
);

/// Deterministic 5-wave finale found by production `applyMove` search.
final TutorialFixture kTutorialMove3 = TutorialFixture(
  id: 'tutorial-move-3-five-wave',
  queueSeed: 2,
  offerIndex: 1,
  tap: Coordinate(row: 1, column: 2),
  expectedWaves: 5,
  expectedCombo: 5,
  expectedCumulative: const [1, 2, 3, 4, 5],
  state: _board(
    cells: [
      [
        _p(Shape.circle, Direction.right),
        _p(Shape.diamond, Direction.right),
        null,
        _p(Shape.diamond, Direction.down),
        _p(Shape.diamond, Direction.left),
      ],
      [
        _p(Shape.circle, Direction.up),
        _p(Shape.circle, Direction.right),
        null,
        null,
        null,
      ],
      [
        _p(Shape.diamond, Direction.up),
        _p(Shape.diamond, Direction.up),
        null,
        _p(Shape.triangle, Direction.up),
        _p(Shape.circle, Direction.up),
      ],
      [
        _p(Shape.triangle, Direction.left),
        _p(Shape.triangle, Direction.down),
        _p(Shape.circle, Direction.up),
        _p(Shape.triangle, Direction.left),
        _p(Shape.circle, Direction.up),
      ],
      [
        _p(Shape.circle, Direction.right),
        null,
        _p(Shape.circle, Direction.right),
        _p(Shape.circle, Direction.right),
        null,
      ],
    ],
    offers: [
      _p(Shape.triangle, Direction.down),
      _p(Shape.diamond, Direction.down),
      _p(Shape.triangle, Direction.left),
    ],
  ),
);

final List<TutorialFixture> kTutorialFixtures = [
  kTutorialMove1,
  kTutorialMove2,
  kTutorialMove3,
];
