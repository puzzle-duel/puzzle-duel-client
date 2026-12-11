/// Simultaneous one-cell directional shift (legacy rules, v4 descriptors).
library;

import 'types.dart';

final class V4MovedPiece {
  const V4MovedPiece({
    required this.sourceIndex,
    required this.from,
    required this.to,
    required this.piece,
  });

  final int sourceIndex;
  final V4Coord from;
  final V4Coord to;
  final V4Piece piece;
}

final class V4ShiftResult {
  V4ShiftResult({
    required List<List<V4Piece?>> cells,
    required List<V4MovedPiece> moved,
  }) : cells = List<List<V4Piece?>>.unmodifiable([
         for (final row in cells) List<V4Piece?>.unmodifiable(row),
       ]),
       moved = List<V4MovedPiece>.unmodifiable(moved);

  final List<List<V4Piece?>> cells;
  final List<V4MovedPiece> moved;
}

V4ShiftResult applyShiftV4(
  List<List<V4Piece?>> cells, {
  required List<V4Coord> blocked,
}) {
  final size = cells.length;
  final obstacles = blockedKeySet(blocked);
  final before = copyCells(cells);
  final pieces = <({int row, int col, V4Piece piece, int sourceIndex})>[];
  for (var r = 0; r < size; r++) {
    for (var c = 0; c < size; c++) {
      final p = before[r][c];
      if (p == null) continue;
      if (obstacles.contains('$r,$c')) {
        throw StateError('piece on blocked cell');
      }
      pieces.add((row: r, col: c, piece: p, sourceIndex: r * size + c));
    }
  }

  final proposals =
      <
        String,
        List<
          ({int row, int col, V4Piece piece, int sourceIndex, int tr, int tc})
        >
      >{};
  for (final item in pieces) {
    final (dr, dc) = item.piece.direction.delta;
    final tr = item.row + dr;
    final tc = item.col + dc;
    final can =
        inBounds(tr, tc, size) &&
        !obstacles.contains('$tr,$tc') &&
        before[tr][tc] == null;
    final dest = can ? '$tr,$tc' : '${item.row},${item.col}';
    final entry = (
      row: item.row,
      col: item.col,
      piece: item.piece,
      sourceIndex: item.sourceIndex,
      tr: can ? tr : item.row,
      tc: can ? tc : item.col,
    );
    (proposals[dest] ??= []).add(entry);
  }

  final after = List.generate(size, (_) => List<V4Piece?>.filled(size, null));
  final moved = <V4MovedPiece>[];
  for (final entry in proposals.entries) {
    final claimants = entry.value;
    if (claimants.length != 1) {
      // Contested or stay: all remain in place.
      for (final c in claimants) {
        after[c.row][c.col] = c.piece;
      }
      continue;
    }
    final c = claimants.single;
    after[c.tr][c.tc] = c.piece;
    if (c.tr != c.row || c.tc != c.col) {
      moved.add(
        V4MovedPiece(
          sourceIndex: c.sourceIndex,
          from: V4Coord(c.row, c.col),
          to: V4Coord(c.tr, c.tc),
          piece: c.piece,
        ),
      );
    }
  }

  moved.sort((a, b) => a.sourceIndex.compareTo(b.sourceIndex));
  return V4ShiftResult(cells: after, moved: moved);
}
