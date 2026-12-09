/// Deterministic Gameplay 2.0 Studio scenarios (PZD-64 physical UAT).
///
/// Labeled separately from COE-generated challenges. Engine-authoritative only —
/// presentation must not invent waves/scores. Not for ranked/practice sync.
library;

import 'types.dart';

enum Gameplay2UatScenarioId {
  generated('generated', 'Generated (COE 16/15/18)'),
  specialWild('special_wild', 'Special: Joker'),
  specialBomb('special_bomb', 'Special: Bomb'),
  specialLightning('special_lightning', 'Special: Lightning'),
  specialMultiplier('special_multiplier', 'Special: Multiplier'),
  cascade2('cascade_2', 'Cascade 2 waves'),
  cascade3('cascade_3', 'Cascade 3 waves'),
  cascade4('cascade_4', 'Cascade 4 waves'),
  cascade5('cascade_5', 'Cascade 5+ waves');

  const Gameplay2UatScenarioId(this.wire, this.label);
  final String wire;
  final String label;

  bool get isGenerated => this == Gameplay2UatScenarioId.generated;
}

V4Piece _n(V4Shape s, V4Direction d) =>
    V4Piece.normal(shape: s, direction: d);

List<List<V4Piece?>> _empty(int n) =>
    List.generate(n, (_) => List<V4Piece?>.filled(n, null));

V4GameState _base({
  required int boardSize,
  required List<List<V4Piece?>> cells,
  required List<V4OfferSlot> offers,
  int baseMoveLimit = 25,
  int bonusCap = 8,
}) {
  return V4GameState(
    boardSize: boardSize,
    baseMoveLimit: baseMoveLimit,
    bonusCap: bonusCap,
    bonusGranted: 0,
    blocked: const [],
    cells: cells,
    offers: offers,
    futurePieces: const [],
    turnsUsed: 0,
    score: 0,
    status: V4GameStatus.inProgress,
  );
}

/// Hand-built boards for Studio "deterministic test scenarios".
///
/// Each scenario leaves a single scoring placement at offer 0 that exercises
/// the named special or cascade depth when the indicated cell is tapped.
V4GameState? buildGameplay2UatScenario(Gameplay2UatScenarioId id) {
  switch (id) {
    case Gameplay2UatScenarioId.generated:
      return null;
    case Gameplay2UatScenarioId.specialWild:
      final cells = _empty(5);
      // Two circles with gap — wild completes match and assigns direction.
      cells[2][1] = _n(V4Shape.circle, V4Direction.right);
      cells[2][3] = _n(V4Shape.circle, V4Direction.left);
      return _base(
        boardSize: 5,
        cells: cells,
        offers: [
          V4OfferLive(V4Piece.wild(direction: V4Direction.up)),
          V4OfferLive(_n(V4Shape.diamond, V4Direction.down)),
          V4OfferLive(_n(V4Shape.triangle, V4Direction.left)),
        ],
      );
    case Gameplay2UatScenarioId.specialBomb:
      final cells = _empty(5);
      cells[1][1] = _n(V4Shape.diamond, V4Direction.down);
      cells[1][2] = _n(V4Shape.diamond, V4Direction.down);
      cells[2][0] = _n(V4Shape.circle, V4Direction.right);
      cells[2][2] = _n(V4Shape.triangle, V4Direction.up);
      return _base(
        boardSize: 5,
        cells: cells,
        offers: [
          V4OfferLive(
            V4Piece.bomb(shape: V4Shape.diamond, direction: V4Direction.left),
          ),
          V4OfferLive(_n(V4Shape.circle, V4Direction.up)),
          V4OfferLive(_n(V4Shape.triangle, V4Direction.right)),
        ],
      );
    case Gameplay2UatScenarioId.specialLightning:
      final cells = _empty(5);
      cells[0][2] = _n(V4Shape.triangle, V4Direction.down);
      cells[1][2] = _n(V4Shape.triangle, V4Direction.down);
      cells[3][1] = _n(V4Shape.circle, V4Direction.right);
      return _base(
        boardSize: 5,
        cells: cells,
        offers: [
          V4OfferLive(
            V4Piece.lightning(
              shape: V4Shape.triangle,
              direction: V4Direction.up,
              axis: V4Axis.vertical,
            ),
          ),
          V4OfferLive(_n(V4Shape.circle, V4Direction.left)),
          V4OfferLive(_n(V4Shape.diamond, V4Direction.right)),
        ],
      );
    case Gameplay2UatScenarioId.specialMultiplier:
      final cells = _empty(5);
      cells[2][1] = _n(V4Shape.circle, V4Direction.right);
      cells[2][3] = _n(V4Shape.circle, V4Direction.left);
      return _base(
        boardSize: 5,
        cells: cells,
        offers: [
          V4OfferLive(
            V4Piece.multiplier(
              shape: V4Shape.circle,
              direction: V4Direction.up,
            ),
          ),
          V4OfferLive(_n(V4Shape.diamond, V4Direction.down)),
          V4OfferLive(_n(V4Shape.triangle, V4Direction.left)),
        ],
      );
    case Gameplay2UatScenarioId.cascade2:
      return _cascadeBoard(wavesHint: 2);
    case Gameplay2UatScenarioId.cascade3:
      return _cascadeBoard(wavesHint: 3);
    case Gameplay2UatScenarioId.cascade4:
      return _cascadeBoard(wavesHint: 4);
    case Gameplay2UatScenarioId.cascade5:
      return _cascadeBoard(wavesHint: 5);
  }
}

/// Compact cascade setups. Exact wave count depends on engine resolution;
/// Studio metrics report actual waves after the first scoring move.
V4GameState _cascadeBoard({required int wavesHint}) {
  final cells = _empty(5);
  // Seed a line that can cascade via directional shifts after clear.
  cells[1][0] = _n(V4Shape.circle, V4Direction.right);
  cells[1][1] = _n(V4Shape.circle, V4Direction.right);
  cells[2][3] = _n(V4Shape.diamond, V4Direction.left);
  cells[2][4] = _n(V4Shape.diamond, V4Direction.left);
  cells[3][2] = _n(V4Shape.triangle, V4Direction.up);
  if (wavesHint >= 3) {
    cells[4][2] = _n(V4Shape.triangle, V4Direction.up);
  }
  if (wavesHint >= 4) {
    cells[0][3] = _n(V4Shape.circle, V4Direction.down);
    cells[3][0] = _n(V4Shape.diamond, V4Direction.right);
  }
  if (wavesHint >= 5) {
    cells[0][0] = _n(V4Shape.triangle, V4Direction.right);
    cells[4][4] = _n(V4Shape.circle, V4Direction.left);
  }
  return _base(
    boardSize: 5,
    cells: cells,
    offers: [
      V4OfferLive(_n(V4Shape.circle, V4Direction.left)),
      V4OfferLive(_n(V4Shape.diamond, V4Direction.up)),
      V4OfferLive(_n(V4Shape.triangle, V4Direction.down)),
    ],
  );
}

/// Suggested first tap for scenario demos (offer 0).
({int row, int col})? suggestedTapFor(Gameplay2UatScenarioId id) {
  return switch (id) {
    Gameplay2UatScenarioId.generated => null,
    Gameplay2UatScenarioId.specialWild => (row: 2, col: 2),
    Gameplay2UatScenarioId.specialBomb => (row: 1, col: 0),
    Gameplay2UatScenarioId.specialLightning => (row: 2, col: 2),
    Gameplay2UatScenarioId.specialMultiplier => (row: 2, col: 2),
    Gameplay2UatScenarioId.cascade2 ||
    Gameplay2UatScenarioId.cascade3 ||
    Gameplay2UatScenarioId.cascade4 ||
    Gameplay2UatScenarioId.cascade5 => (row: 1, col: 2),
  };
}
