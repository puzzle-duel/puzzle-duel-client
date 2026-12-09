/// Deterministic Gameplay 2.0 Studio scenarios (PZD-64 physical UAT).
///
/// Engine-verified single-placement boards only. Presentation must not invent
/// waves/scores. Labeled separately from COE-generated challenges. Not for
/// ranked/practice sync.
library;

import 'match.dart';
import 'resolution.dart';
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
  bool get isCascade => wire.startsWith('cascade_');
  bool get isSpecial => wire.startsWith('special_');
}

/// Authoritative expected outcome for a Studio deterministic scenario.
final class Gameplay2UatExpectation {
  const Gameplay2UatExpectation({
    required this.offerIndex,
    required this.tapRow,
    required this.tapCol,
    required this.landingRow,
    required this.landingCol,
    required this.expectedWaves,
    required this.expectedScore,
    required this.expectedBonus,
    required this.clearedPerWave,
    required this.movedPerWave,
    required this.activationKindsPerWave,
  });

  final int offerIndex;
  final int tapRow;
  final int tapCol;
  final int landingRow;
  final int landingCol;
  final int expectedWaves;
  final int expectedScore;
  final int expectedBonus;
  final List<List<(int row, int col)>> clearedPerWave;
  final List<List<((int, int) from, (int, int) to)>> movedPerWave;
  final List<List<V4PieceKind>> activationKindsPerWave;
}

V4Piece _n(V4Shape s, V4Direction d) => V4Piece.normal(shape: s, direction: d);

List<List<V4Piece?>> _empty(int n) =>
    List.generate(n, (_) => List<V4Piece?>.filled(n, null));

List<List<V4Piece?>> _grid(List<List<String?>> rows) => [
  for (final row in rows)
    [
      for (final cell in row)
        cell == null
            ? null
            : _n(
                V4Shape.values.firstWhere((e) => e.wire == cell.split('/')[0]),
                V4Direction.values.firstWhere(
                  (e) => e.wire == cell.split('/')[1],
                ),
              ),
    ],
];

V4GameState _base({
  required List<List<V4Piece?>> cells,
  required List<V4OfferSlot> offers,
  int boardSize = 5,
  int baseMoveLimit = 25,
  int bonusCap = 8,
}) {
  assert(
    findMatchesV4(cells).isEmpty,
    'UAT board must have no initial matches',
  );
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
V4GameState? buildGameplay2UatScenario(Gameplay2UatScenarioId id) {
  switch (id) {
    case Gameplay2UatScenarioId.generated:
      return null;
    case Gameplay2UatScenarioId.specialWild:
      final cells = _empty(5);
      cells[2][1] = _n(V4Shape.circle, V4Direction.right);
      cells[2][3] = _n(V4Shape.circle, V4Direction.left);
      return _base(
        cells: cells,
        offers: [
          // Direction into occupied neighbor so landing stays at tap (2,2).
          V4OfferLive(V4Piece.wild(direction: V4Direction.left)),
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
      cells[4][2] = _n(V4Shape.circle, V4Direction.up);
      return _base(
        cells: cells,
        offers: [
          // Up into occupied (1,2) so landing stays at (2,2).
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
        cells: cells,
        offers: [
          V4OfferLive(
            V4Piece.multiplier(
              shape: V4Shape.circle,
              direction: V4Direction.left,
            ),
          ),
          V4OfferLive(_n(V4Shape.diamond, V4Direction.down)),
          V4OfferLive(_n(V4Shape.triangle, V4Direction.left)),
        ],
      );
    case Gameplay2UatScenarioId.cascade2:
      return _base(
        cells: _grid([
          ['circle/left', 'circle/left', null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
          ['diamond/down', 'diamond/down', null, 'diamond/left', null],
        ]),
        offers: [
          V4OfferLive(_n(V4Shape.circle, V4Direction.up)),
          V4OfferLive(_n(V4Shape.diamond, V4Direction.up)),
          V4OfferLive(_n(V4Shape.triangle, V4Direction.left)),
        ],
      );
    case Gameplay2UatScenarioId.cascade3:
      return _base(
        cells: _grid([
          [
            'triangle/down',
            null,
            'triangle/left',
            'diamond/right',
            'diamond/down',
          ],
          [null, 'circle/down', null, 'triangle/left', 'triangle/down'],
          [
            'diamond/up',
            'diamond/up',
            'triangle/left',
            'triangle/up',
            'circle/left',
          ],
          [null, 'triangle/left', null, null, null],
          [
            'circle/right',
            'circle/down',
            null,
            'circle/left',
            'triangle/right',
          ],
        ]),
        offers: [
          V4OfferLive(_n(V4Shape.triangle, V4Direction.up)),
          V4OfferLive(_n(V4Shape.diamond, V4Direction.up)),
          V4OfferLive(_n(V4Shape.triangle, V4Direction.left)),
        ],
      );
    case Gameplay2UatScenarioId.cascade4:
      return _base(
        cells: _grid([
          [null, 'circle/left', 'triangle/right', 'diamond/up', 'circle/down'],
          [
            'circle/right',
            'triangle/down',
            'triangle/up',
            'circle/left',
            'circle/down',
          ],
          ['triangle/up', null, null, 'triangle/left', null],
          [null, 'diamond/left', 'triangle/right', 'circle/up', null],
          ['circle/up', null, 'circle/left', null, 'circle/up'],
        ]),
        offers: [
          V4OfferLive(_n(V4Shape.circle, V4Direction.up)),
          V4OfferLive(_n(V4Shape.diamond, V4Direction.up)),
          V4OfferLive(_n(V4Shape.triangle, V4Direction.left)),
        ],
      );
    case Gameplay2UatScenarioId.cascade5:
      // Engine-searched extension of cascade4: fills (0,0)+(3,0) → genuine 5 waves.
      return _base(
        cells: _grid([
          [
            'diamond/down',
            'circle/left',
            'triangle/right',
            'diamond/up',
            'circle/down',
          ],
          [
            'circle/right',
            'triangle/down',
            'triangle/up',
            'circle/left',
            'circle/down',
          ],
          ['triangle/up', null, null, 'triangle/left', null],
          ['diamond/down', 'diamond/left', 'triangle/right', 'circle/up', null],
          ['circle/up', null, 'circle/left', null, 'circle/up'],
        ]),
        offers: [
          V4OfferLive(_n(V4Shape.circle, V4Direction.up)),
          V4OfferLive(_n(V4Shape.diamond, V4Direction.up)),
          V4OfferLive(_n(V4Shape.triangle, V4Direction.left)),
        ],
      );
  }
}

/// Suggested first tap for scenario demos (offer 0). Accounts for directional landing.
({int row, int col})? suggestedTapFor(Gameplay2UatScenarioId id) {
  final exp = expectationFor(id);
  if (exp == null) return null;
  return (row: exp.tapRow, col: exp.tapCol);
}

Gameplay2UatExpectation? expectationFor(Gameplay2UatScenarioId id) {
  return switch (id) {
    Gameplay2UatScenarioId.generated => null,
    Gameplay2UatScenarioId.specialWild => const Gameplay2UatExpectation(
      offerIndex: 0,
      tapRow: 2,
      tapCol: 2,
      landingRow: 2,
      landingCol: 2,
      expectedWaves: 1,
      expectedScore: 300,
      expectedBonus: 0,
      clearedPerWave: [
        [(2, 1), (2, 2), (2, 3)],
      ],
      movedPerWave: [[]],
      // Engine does not emit wild activation; presentation detects wild clear.
      activationKindsPerWave: [[]],
    ),
    Gameplay2UatScenarioId.specialBomb => const Gameplay2UatExpectation(
      offerIndex: 0,
      tapRow: 1,
      tapCol: 0,
      landingRow: 1,
      landingCol: 0,
      expectedWaves: 1,
      expectedScore: 400,
      expectedBonus: 0,
      clearedPerWave: [
        [(1, 0), (1, 1), (1, 2), (2, 0)],
      ],
      movedPerWave: [
        [((2, 2), (1, 2))],
      ],
      activationKindsPerWave: [
        [V4PieceKind.bomb],
      ],
    ),
    Gameplay2UatScenarioId.specialLightning => const Gameplay2UatExpectation(
      offerIndex: 0,
      tapRow: 2,
      tapCol: 2,
      landingRow: 2,
      landingCol: 2,
      expectedWaves: 1,
      expectedScore: 400,
      expectedBonus: 0,
      clearedPerWave: [
        [(0, 2), (1, 2), (2, 2), (4, 2)],
      ],
      movedPerWave: [
        [((3, 1), (3, 2))],
      ],
      activationKindsPerWave: [
        [V4PieceKind.lightning],
      ],
    ),
    Gameplay2UatScenarioId.specialMultiplier => const Gameplay2UatExpectation(
      offerIndex: 0,
      tapRow: 2,
      tapCol: 2,
      landingRow: 2,
      landingCol: 2,
      expectedWaves: 1,
      expectedScore: 600,
      expectedBonus: 0,
      clearedPerWave: [
        [(2, 1), (2, 2), (2, 3)],
      ],
      movedPerWave: [[]],
      activationKindsPerWave: [
        [V4PieceKind.multiplier],
      ],
    ),
    Gameplay2UatScenarioId.cascade2 => const Gameplay2UatExpectation(
      offerIndex: 0,
      tapRow: 0,
      tapCol: 2,
      landingRow: 0,
      landingCol: 2,
      expectedWaves: 2,
      expectedScore: 900,
      expectedBonus: 0,
      clearedPerWave: [
        [(0, 0), (0, 1), (0, 2)],
        [(4, 0), (4, 1), (4, 2)],
      ],
      movedPerWave: [
        [((4, 3), (4, 2))],
        [],
      ],
      activationKindsPerWave: [[], []],
    ),
    Gameplay2UatScenarioId.cascade3 => const Gameplay2UatExpectation(
      offerIndex: 0,
      tapRow: 0,
      tapCol: 1,
      landingRow: 0,
      landingCol: 1,
      expectedWaves: 3,
      expectedScore: 1800,
      expectedBonus: 1,
      clearedPerWave: [
        [(0, 0), (0, 1), (0, 2)],
        [(4, 0), (4, 1), (4, 2)],
        [(1, 2), (1, 3), (1, 4)],
      ],
      movedPerWave: [
        [
          ((1, 3), (1, 2)),
          ((2, 0), (1, 0)),
          ((3, 1), (3, 0)),
          ((4, 3), (4, 2)),
        ],
        [((1, 0), (0, 0)), ((2, 3), (1, 3))],
        [((0, 4), (1, 4)), ((2, 4), (2, 3))],
      ],
      activationKindsPerWave: [[], [], []],
    ),
    Gameplay2UatScenarioId.cascade4 => const Gameplay2UatExpectation(
      offerIndex: 0,
      tapRow: 4,
      tapCol: 1,
      landingRow: 4,
      landingCol: 1,
      expectedWaves: 4,
      expectedScore: 3600,
      expectedBonus: 2,
      clearedPerWave: [
        [(4, 0), (4, 1), (4, 2)],
        [(0, 2), (1, 2), (2, 0), (2, 1), (2, 2), (3, 2)],
        [(1, 4), (2, 4), (3, 4)],
        [(1, 1), (1, 2), (1, 3)],
      ],
      movedPerWave: [
        [
          ((0, 1), (0, 0)),
          ((1, 1), (2, 1)),
          ((1, 4), (2, 4)),
          ((2, 3), (2, 2)),
          ((3, 1), (3, 0)),
          ((4, 4), (3, 4)),
        ],
        [
          ((0, 4), (1, 4)),
          ((1, 0), (1, 1)),
          ((1, 3), (1, 2)),
          ((3, 3), (2, 3)),
        ],
        [((2, 3), (1, 3))],
        [],
      ],
      activationKindsPerWave: [[], [], [], []],
    ),
    Gameplay2UatScenarioId.cascade5 => const Gameplay2UatExpectation(
      offerIndex: 0,
      tapRow: 4,
      tapCol: 1,
      landingRow: 4,
      landingCol: 1,
      expectedWaves: 5,
      expectedScore: 5100,
      expectedBonus: 3,
      clearedPerWave: [
        [(4, 0), (4, 1), (4, 2)],
        [(0, 2), (1, 2), (2, 0), (2, 1), (2, 2), (3, 2)],
        [(1, 4), (2, 4), (3, 4)],
        [(1, 1), (1, 2), (1, 3)],
        [(2, 0), (3, 0), (4, 0)],
      ],
      movedPerWave: [
        [
          ((1, 1), (2, 1)),
          ((1, 4), (2, 4)),
          ((2, 3), (2, 2)),
          ((3, 0), (4, 0)),
          ((4, 4), (3, 4)),
        ],
        [
          ((0, 4), (1, 4)),
          ((1, 0), (1, 1)),
          ((1, 3), (1, 2)),
          ((3, 1), (3, 0)),
          ((3, 3), (2, 3)),
        ],
        [((0, 0), (1, 0)), ((2, 3), (1, 3))],
        [((0, 1), (0, 0)), ((1, 0), (2, 0))],
        [],
      ],
      activationKindsPerWave: [[], [], [], [], []],
    ),
  };
}

/// Applies the scenario's verified demo move. Returns null if scenario has none.
V4MoveApplied? applyGameplay2UatDemoMove(Gameplay2UatScenarioId id) {
  final state = buildGameplay2UatScenario(id);
  final exp = expectationFor(id);
  if (state == null || exp == null) return null;
  final result = applyMoveV4(
    state,
    V4Move(offerIndex: exp.offerIndex, row: exp.tapRow, col: exp.tapCol),
  );
  return result is V4MoveApplied ? result : null;
}
