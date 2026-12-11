/// Isolated Celestial Flow transport prototype (PZD-64 Phase 1D).
/// Not wired into live gameplay or the legacy CORE-001 rules.
part of '../puzzle_duel_rules.dart';

typedef CelestialRowSource<T> = List<T> Function(int rowIndex);

List<T> _freezeRow<T>(List<T> row, int size) {
  if (row.length != size) {
    throw ArgumentError.value(row.length, 'row.length', 'expected $size');
  }
  return List<T>.unmodifiable(row);
}

/// Queue order: nearest row first, furthest row last.
/// T may encode empty, piece or obstacle. Transport never interprets cells.
final class CelestialFlowState<T> {
  CelestialFlowState({
    required List<List<T>> board,
    required List<List<T>> queue,
    required this.nextRowIndex,
  }) : board = List<List<T>>.unmodifiable(
         board.map((row) => _freezeRow(row, board.length)),
       ),
       queue = List<List<T>>.unmodifiable(
         queue.map((row) => _freezeRow(row, board.length)),
       ) {
    if (board.length < 5 || board.length > 7) {
      throw ArgumentError.value(board.length, 'board.length');
    }
    if (queue.isEmpty || nextRowIndex < queue.length) {
      throw ArgumentError('invalid queue or next row index');
    }
  }

  final List<List<T>> board;
  final List<List<T>> queue;
  final int nextRowIndex;
  int get boardSize => board.length;
}

/// One immutable presentation event; no score, move or combo side effects.
final class CelestialFlowStep<T> {
  const CelestialFlowStep({
    required this.entered,
    required this.exited,
    required this.after,
  });

  final List<T> entered;
  final List<T> exited;
  final CelestialFlowState<T> after;
}

final class CelestialFlowResult<T> {
  CelestialFlowResult(this.state, List<CelestialFlowStep<T>> steps)
    : steps = List<CelestialFlowStep<T>>.unmodifiable(steps);

  final CelestialFlowState<T> state;
  final List<CelestialFlowStep<T>> steps;
}

/// Advance exactly once per already-resolved independent match group.
/// The caller supplies a pure row source indexed by nextRowIndex. A failure
/// never changes the input. No matches are resolved by this transport.
CelestialFlowResult<T> advanceCelestialFlow<T>({
  required CelestialFlowState<T> state,
  required int comboCount,
  required CelestialRowSource<T> rowSource,
}) {
  if (comboCount < 0) {
    throw ArgumentError.value(comboCount, 'comboCount');
  }
  var current = state;
  final steps = <CelestialFlowStep<T>>[];
  for (var i = 0; i < comboCount; i++) {
    final entered = current.queue.first;
    final exited = current.board.last;
    final next = CelestialFlowState<T>(
      board: [entered, ...current.board.take(current.boardSize - 1)],
      queue: [...current.queue.skip(1), rowSource(current.nextRowIndex)],
      nextRowIndex: current.nextRowIndex + 1,
    );
    steps.add(CelestialFlowStep(entered: entered, exited: exited, after: next));
    current = next;
  }
  return CelestialFlowResult(current, steps);
}

/// Provisional generator: index-addressed and independent of offer RNG.
/// Only standalone horizontal matches are prevented; seam settlement is
/// deliberately outside this prototype. Density is a candidate, not final.
List<Piece?> generateCelestialFlowRow({
  required int seed,
  required int rowIndex,
  required int boardSize,
}) {
  if (seed < 0 || seed > 0xffffffff || rowIndex < 0) {
    throw ArgumentError('invalid seed or row index');
  }
  if (boardSize < 5 || boardSize > 7) {
    throw ArgumentError.value(boardSize, 'boardSize');
  }
  final digest = sha256.convert(
    utf8.encode('pzd.celestial-flow.row.v1:$seed:$boardSize:$rowIndex'),
  ).bytes;
  final rng = Pcg32()
    ..seed32(
      digest[0] * 16777216 +
          digest[1] * 65536 +
          digest[2] * 256 +
          digest[3],
    );
  final columns = List<int>.generate(boardSize, (i) => i);
  for (var i = columns.length - 1; i > 0; i--) {
    final j = rng.randBound(i + 1);
    final tmp = columns[i];
    columns[i] = columns[j];
    columns[j] = tmp;
  }
  final occupied = columns.take(boardSize - 2 + rng.randBound(2)).toSet();
  final row = List<Piece?>.filled(boardSize, null);
  for (var c = 0; c < boardSize; c++) {
    if (!occupied.contains(c)) continue;
    final shapes = Shape.values.where((shape) {
      return c < 2 ||
          row[c - 1]?.shape != shape ||
          row[c - 2]?.shape != shape;
    }).toList();
    row[c] = Piece(
      shape: shapes[rng.randBound(shapes.length)],
      direction: Direction.values[rng.randBound(Direction.values.length)],
    );
  }
  return List<Piece?>.unmodifiable(row);
}

/// Shared candidate safety bound; this is not a cap on an accepted reward.
const kCelestialMaxRowsPerTurn = 64;
const kCelestialMaxWavesPerTurn = 128;

/// Ranked row-plan identity. This is a pure preflight primitive, not a live
/// ranked contract or a replacement for server-owned manifest provenance.
const kCelestialRankedRowPlanVersion = 'celestial-flow.row-plan.v1';

int celestialRankedRowCapacity(int moveLimit) {
  if (moveLimit < 1 || moveLimit > 25) {
    throw ArgumentError.value(moveLimit, 'moveLimit');
  }
  return moveLimit * kCelestialMaxRowsPerTurn + kCelestialQueueDepth;
}

final class CelestialRankedRowPlan {
  CelestialRankedRowPlan._({
    required this.seed,
    required this.boardSize,
    required this.moveLimit,
    required List<List<Piece?>> rows,
  }) : rows = _freezeCells(rows);

  factory CelestialRankedRowPlan.generate({
    required int seed,
    required int boardSize,
    required int moveLimit,
  }) {
    if (seed < 0 || seed > 0xffffffff || boardSize < 5 || boardSize > 7) {
      throw ArgumentError('invalid row-plan seed or size');
    }
    return CelestialRankedRowPlan._(
      seed: seed,
      boardSize: boardSize,
      moveLimit: moveLimit,
      rows: [
        for (var i = 0; i < celestialRankedRowCapacity(moveLimit); i++)
          generateCelestialFlowRow(
            seed: seed,
            boardSize: boardSize,
            rowIndex: i,
          ),
      ],
    );
  }

  final int seed;
  final int boardSize;
  final int moveLimit;
  final List<List<Piece?>> rows;

  Map<String, Object?> toJson() => {
    'version': kCelestialRankedRowPlanVersion,
    'seed': seed,
    'boardSize': boardSize,
    'moveLimit': moveLimit,
    'rows': [
      for (final row in rows) [for (final piece in row) piece?.toJson()],
    ],
  };

  String get digest => sha256HexOfUtf8(canonicalJsonV3(toJson()));

  /// Cursor is consumed rows, not the generated/replenished row index.
  List<List<Piece?>> previewAt(int cursor) {
    if (cursor < 0 || cursor > rows.length - kCelestialQueueDepth) {
      throw RangeError.value(cursor, 'cursor');
    }
    return List.unmodifiable(
      rows.sublist(cursor, cursor + kCelestialQueueDepth),
    );
  }

  List<Piece?> rowAt(int index) => rows[index];
}
