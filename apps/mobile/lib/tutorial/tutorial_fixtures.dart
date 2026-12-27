import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// One guided tutorial move on the shared continuous board.
final class TutorialMove {
  const TutorialMove({
    required this.offerIndex,
    required this.tap,
    required this.expectedWaves,
    required this.expectedCombo,
    required this.expectedCumulative,
    required this.expectedScore,
  });

  final int offerIndex;
  final Coordinate tap;
  final int expectedWaves;
  final int expectedCombo;
  final List<int> expectedCumulative;
  final int expectedScore;
}

/// Engine-validated continuous tutorial. Presentation never invents waves or score.
final class TutorialFixture {
  const TutorialFixture({
    required this.id,
    required this.state,
    required this.queueSeed,
    required this.moves,
  });

  final String id;
  final GameState state;
  final int queueSeed;
  final List<TutorialMove> moves;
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

/// Single deterministic start. Three legal celestial moves continue from the
/// previous engine result: match, BRAVO, then purple-diamond İNANILMAZ.
final TutorialFixture kTutorialFixture = TutorialFixture(
  id: 'tutorial-continuous-final-pattern-v2',
  queueSeed: 1669,
  state: _board(
    cells: [
      [
        _p(Shape.triangle, Direction.right),
        _p(Shape.diamond, Direction.down),
        _p(Shape.circle, Direction.left),
        _p(Shape.triangle, Direction.up),
        _p(Shape.diamond, Direction.left),
      ],
      [
        null,
        _p(Shape.triangle, Direction.up),
        _p(Shape.triangle, Direction.down),
        _p(Shape.circle, Direction.up),
        _p(Shape.diamond, Direction.down),
      ],
      [
        null,
        null,
        _p(Shape.circle, Direction.up),
        _p(Shape.circle, Direction.up),
        null,
      ],
      [
        _p(Shape.diamond, Direction.left),
        _p(Shape.diamond, Direction.left),
        null,
        null,
        _p(Shape.diamond, Direction.left),
      ],
      [
        _p(Shape.circle, Direction.down),
        _p(Shape.circle, Direction.down),
        null,
        _p(Shape.triangle, Direction.right),
        null,
      ],
    ],
    offers: [
      _p(Shape.circle, Direction.down),
      _p(Shape.circle, Direction.up),
      _p(Shape.diamond, Direction.up),
    ],
  ),
  moves: [
    TutorialMove(
      offerIndex: 0,
      tap: Coordinate(row: 3, column: 2),
      expectedWaves: 1,
      expectedCombo: 1,
      expectedCumulative: [1],
      expectedScore: 300,
    ),
    TutorialMove(
      offerIndex: 1,
      tap: Coordinate(row: 0, column: 0),
      expectedWaves: 2,
      expectedCombo: 2,
      expectedCumulative: [1, 2],
      expectedScore: 1300,
    ),
    TutorialMove(
      offerIndex: 0,
      tap: Coordinate(row: 2, column: 0),
      expectedWaves: 5,
      expectedCombo: 5,
      expectedCumulative: [1, 2, 3, 4, 5],
      expectedScore: 6300,
    ),
  ],
);
