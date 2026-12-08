/// Wild-aware H/V match finder for core-001.v4.
library;

import 'types.dart';

/// Returns unique match cells in row-major order.
///
/// Wilds receive a temporary shape assignment for this snapshot only.
/// All-wild runs never match. Priority: max unique cells, then max non-wild
/// cells in the match set, then lexicographic shape vector for wilds in
/// row-major order (circle < diamond < triangle).
List<V4Coord> findMatchesV4(List<List<V4Piece?>> cells) {
  final size = cells.length;
  if (size == 0) return const [];
  for (final row in cells) {
    if (row.length != size) {
      throw StateError('malformed board');
    }
  }

  final wildCoords = <V4Coord>[];
  for (var r = 0; r < size; r++) {
    for (var c = 0; c < size; c++) {
      final p = cells[r][c];
      if (p != null && p.isWild) wildCoords.add(V4Coord(r, c));
    }
  }

  if (wildCoords.isEmpty) {
    return _matchesWithAssignment(cells, const {});
  }

  // Bound: max 3 wilds per challenge; still search deterministically.
  final shapes = V4Shape.values;
  var bestCells = <V4Coord>[];
  var bestNonWild = -1;
  List<V4Shape>? bestAssign;

  void consider(List<V4Shape> assign) {
    final map = <String, V4Shape>{
      for (var i = 0; i < wildCoords.length; i++)
        wildCoords[i].key: assign[i],
    };
    final matched = _matchesWithAssignment(cells, map);
    if (matched.isEmpty) return;
    final nonWild = matched.where((coord) {
      final p = cells[coord.row][coord.column]!;
      return !p.isWild;
    }).length;
    final take =
        matched.length > bestCells.length ||
        (matched.length == bestCells.length && nonWild > bestNonWild) ||
        (matched.length == bestCells.length &&
            nonWild == bestNonWild &&
            (bestAssign == null || _lexLess(assign, bestAssign!)));
    if (take) {
      bestCells = matched;
      bestNonWild = nonWild;
      bestAssign = List<V4Shape>.from(assign);
    }
  }

  void rec(List<V4Shape> cur) {
    if (cur.length == wildCoords.length) {
      consider(cur);
      return;
    }
    for (final s in shapes) {
      cur.add(s);
      rec(cur);
      cur.removeLast();
    }
  }

  rec([]);
  return List<V4Coord>.unmodifiable(bestCells);
}

bool _lexLess(List<V4Shape> a, List<V4Shape> b) {
  for (var i = 0; i < a.length; i++) {
    final cmp = a[i].lexRank.compareTo(b[i].lexRank);
    if (cmp != 0) return cmp < 0;
  }
  return false;
}

V4Shape? _effectiveShape(
  V4Piece? piece,
  Map<String, V4Shape> wildAssign,
  int row,
  int col,
) {
  if (piece == null) return null;
  if (piece.isWild) return wildAssign['$row,$col'];
  return piece.shape;
}

List<V4Coord> _matchesWithAssignment(
  List<List<V4Piece?>> cells,
  Map<String, V4Shape> wildAssign,
) {
  final size = cells.length;
  final found = <String>{};
  final ordered = <V4Coord>[];

  void add(int row, int col) {
    final key = '$row,$col';
    if (found.add(key)) ordered.add(V4Coord(row, col));
  }

  bool runOk(List<(int, int)> cellsInRun) {
    if (cellsInRun.length < 3) return false;
    var real = 0;
    for (final (r, c) in cellsInRun) {
      final p = cells[r][c]!;
      if (!p.isWild) real++;
    }
    return real >= 1;
  }

  for (var row = 0; row < size; row++) {
    var col = 0;
    while (col < size) {
      final shape = _effectiveShape(cells[row][col], wildAssign, row, col);
      if (shape == null) {
        col++;
        continue;
      }
      var end = col + 1;
      final run = <(int, int)>[(row, col)];
      while (end < size) {
        final next = _effectiveShape(cells[row][end], wildAssign, row, end);
        if (next != shape) break;
        run.add((row, end));
        end++;
      }
      if (runOk(run)) {
        for (final (r, c) in run) {
          add(r, c);
        }
      }
      col = end;
    }
  }

  for (var col = 0; col < size; col++) {
    var row = 0;
    while (row < size) {
      final shape = _effectiveShape(cells[row][col], wildAssign, row, col);
      if (shape == null) {
        row++;
        continue;
      }
      var end = row + 1;
      final run = <(int, int)>[(row, col)];
      while (end < size) {
        final next = _effectiveShape(cells[end][col], wildAssign, end, col);
        if (next != shape) break;
        run.add((end, col));
        end++;
      }
      if (runOk(run)) {
        for (final (r, c) in run) {
          add(r, c);
        }
      }
      row = end;
    }
  }

  ordered.sort((a, b) {
    final byRow = a.row.compareTo(b.row);
    return byRow != 0 ? byRow : a.column.compareTo(b.column);
  });
  return ordered;
}
