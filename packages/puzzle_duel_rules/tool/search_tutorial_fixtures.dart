import 'dart:io';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

const circle = Shape.circle;
const diamond = Shape.diamond;
const triangle = Shape.triangle;

Piece p(Shape s, Direction d) => Piece(shape: s, direction: d);

GameState board({
  required List<List<Piece?>> cells,
  required List<Piece> offers,
  int size = 5,
  int moveLimit = 8,
  List<List<int>> blocked = const [],
}) {
  return parseInitialGameState({
    'rulesVersion': 'core-001.v2',
    'boardSize': size,
    'moveLimit': moveLimit,
    'blocked': blocked,
    'cells': [
      for (final row in cells) [for (final piece in row) piece?.toJson()],
    ],
    'offers': [for (final o in offers) o.toJson()],
    'futurePieces': [
      for (var i = 0; i < moveLimit - 1; i++)
        p(Shape.values[i % 3], Direction.values[i % 4]).toJson(),
    ],
    'turnsUsed': 0,
    'score': 0,
    'status': 'in_progress',
  });
}

void dump(GameState state) {
  for (var r = 0; r < state.boardSize; r++) {
    stdout.writeln(
      [
        for (var c = 0; c < state.boardSize; c++)
          state.cells[r][c] == null
              ? '....'
              : '${state.cells[r][c]!.shape.wire[0]}${state.cells[r][c]!.direction.wire[0]}',
      ].join(' '),
    );
  }
}

void report(String label, GameState state, Move move, MoveApplied applied) {
  stdout.writeln('=== $label ===');
  dump(state);
  stdout.writeln(
    'offer=${state.offers[move.offerIndex].pieceOrNull!.shape.wire}/'
    '${state.offers[move.offerIndex].pieceOrNull!.direction.wire} '
    'tap=${move.tap.row},${move.tap.column} '
    'waves=${applied.waves.length} combo=${applied.comboCount} '
    'cum=${applied.cumulativeComboByWave} score=${applied.scoreDelta}',
  );
  for (final w in applied.waves) {
    stdout.writeln(
      '  W${w.wave} groups=${w.matchGroupCount} clear=${w.cleared.length} '
      'moved=${w.moved.length} d=${w.scoreDelta}',
    );
  }
}

bool sequentialCombo(MoveApplied applied, int want) {
  if (applied.waves.length != want) return false;
  if (applied.comboCount != want) return false;
  if (applied.cumulativeComboByWave.length != want) return false;
  for (var i = 0; i < want; i++) {
    if (applied.cumulativeComboByWave[i] != i + 1) return false;
    if (applied.waves[i].matchGroupCount != 1) return false;
  }
  return true;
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

CelestialPracticeState pinCelestial(GameState state, int seed) {
  return startPinnedCelestialPractice(
    board: state,
    supply: supplyFor(seed),
    queueSeed: seed,
  );
}

void main() {
  // Move 1: first match — two green circles, place the third.
  final move1 = board(
    cells: [
      [
        p(circle, Direction.left),
        p(circle, Direction.left),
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
      p(circle, Direction.up),
      p(diamond, Direction.down),
      p(triangle, Direction.left),
    ],
  );
  // Up from row 0 is out of bounds, so the piece lands on the tapped cell.
  final m1 = Move(offerIndex: 0, tap: Coordinate(row: 0, column: 2));
  final a1 = applyMove(move1, m1) as MoveApplied;
  report('MOVE1', move1, m1, a1);

  // Move 2: canonical two-wave cascade from fixture 10, lifted to v2.
  final move2 = board(
    cells: [
      [
        p(circle, Direction.left),
        p(circle, Direction.left),
        null,
        null,
        null,
      ],
      [null, null, null, null, null],
      [null, null, null, null, null],
      [null, null, null, null, null],
      [
        p(diamond, Direction.down),
        p(diamond, Direction.down),
        null,
        p(diamond, Direction.left),
        null,
      ],
    ],
    offers: [
      p(circle, Direction.up),
      p(diamond, Direction.down),
      p(triangle, Direction.left),
    ],
  );
  final m2 = Move(offerIndex: 0, tap: Coordinate(row: 0, column: 2));
  final a2 = applyMove(move2, m2) as MoveApplied;
  report('MOVE2', move2, m2, a2);

  stdout.writeln('Searching 5-wave sequential combo fixtures...');
  final pool = <Piece>[
    for (final s in Shape.values)
      for (final d in Direction.values) p(s, d),
  ];
  var x = 20261223;
  int next() {
    x = (x * 1103515245 + 12345) & 0x7fffffff;
    return x;
  }

  var best = 0;
  GameState? foundState;
  Move? foundMove;
  MoveApplied? foundApplied;
  for (var attempts = 0; attempts < 250000; attempts++) {
    final size = 5;
    final cells = List.generate(size, (_) => List<Piece?>.filled(size, null));
    final occTarget = 14 + (next() % 6);
    var placed = 0;
    var guard = 0;
    while (placed < occTarget && guard < 900) {
      guard++;
      final r = next() % size;
      final c = next() % size;
      if (cells[r][c] != null) continue;
      cells[r][c] = pool[next() % pool.length];
      try {
        board(
          cells: cells,
          offers: [
            p(circle, Direction.up),
            p(diamond, Direction.down),
            p(triangle, Direction.left),
          ],
        );
      } on ValidationFailure {
        cells[r][c] = null;
        continue;
      }
      placed++;
    }
    if (placed < 13) continue;
    GameState? state;
    try {
      state = board(
        cells: cells,
        offers: [
          pool[next() % pool.length],
          p(diamond, Direction.down),
          p(triangle, Direction.left),
        ],
      );
    } on ValidationFailure {
      continue;
    }
    for (var oi = 0; oi < 3; oi++) {
      for (var r = 0; r < size; r++) {
        for (var c = 0; c < size; c++) {
          if (state.cells[r][c] != null) continue;
          final move = Move(offerIndex: oi, tap: Coordinate(row: r, column: c));
          final result = applyMove(state, move);
          if (result is! MoveApplied) continue;
          if (result.waves.length > best) {
            best = result.waves.length;
            stdout.writeln(
              'best waves=$best combo=${result.comboCount} '
              'cum=${result.cumulativeComboByWave} attempts=$attempts',
            );
          }
          if (sequentialCombo(result, 5)) {
            foundState = state;
            foundMove = move;
            foundApplied = result;
            break;
          }
        }
        if (foundState != null) break;
      }
      if (foundState != null) break;
    }
    if (foundState != null) break;
    if (attempts > 0 && attempts % 25000 == 0) {
      stdout.writeln('progress $attempts best=$best');
    }
  }

  if (foundState == null || foundMove == null || foundApplied == null) {
    stdout.writeln('NOT FOUND sequential 5-wave; best=$best');
    exit(1);
  }
  report('MOVE3', foundState, foundMove, foundApplied);
  stdout.writeln(foundState.toJson());
  stdout.writeln(
    'MOVE3_MOVE offer=${foundMove.offerIndex} tap=${foundMove.tap.row},${foundMove.tap.column}',
  );

  stdout.writeln('Celestial wrap search (no seam, matching combo)...');
  for (final entry in [
    ('MOVE1', move1, m1, 1),
    ('MOVE2', move2, m2, 2),
    ('MOVE3', foundState, foundMove, 5),
  ]) {
    var ok = false;
    for (var seed = 0; seed < 4096; seed++) {
      try {
        final pinned = pinCelestial(entry.$2, seed);
        final outcome = applyCelestialPracticeMove(pinned, entry.$3);
        if (outcome.result is! MoveApplied) continue;
        final applied = outcome.result as MoveApplied;
        if (outcome.seamWaves.isEmpty &&
            outcome.flowSteps.length == entry.$4 &&
            applied.comboCount == entry.$4 &&
            (entry.$4 == 1 || sequentialCombo(applied, entry.$4) ||
                (entry.$4 == 1 && applied.waves.length == 1))) {
          stdout.writeln(
            '${entry.$1} celestial seed=$seed flow=${outcome.flowSteps.length} '
            'combo=${applied.comboCount} waves=${applied.waves.length} '
            'cum=${applied.cumulativeComboByWave} seam=${outcome.seamWaves.length}',
          );
          ok = true;
          break;
        }
      } catch (e) {
        stdout.writeln('${entry.$1} seed=$seed error=$e');
      }
    }
    if (!ok) {
      stdout.writeln('${entry.$1} celestial wrap NOT FOUND');
      exit(2);
    }
  }
}
