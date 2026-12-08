/// Special-stone activation closure for one wave (same pre-clear snapshot).
library;

import 'types.dart';

final class V4Activation {
  const V4Activation({
    required this.kind,
    required this.at,
    required this.targets,
  });

  final V4PieceKind kind;
  final V4Coord at;
  final List<V4Coord> targets;
}

final class V4ClosureResult {
  V4ClosureResult({
    required List<V4Coord> cleared,
    required List<V4Activation> activations,
    required this.hasMultiplier,
  }) : cleared = List<V4Coord>.unmodifiable(cleared),
       activations = List<V4Activation>.unmodifiable(activations);

  final List<V4Coord> cleared;
  final List<V4Activation> activations;
  final bool hasMultiplier;
}

/// Expand match cells with bomb/lightning/multiplier activations.
///
/// Geometry uses [snapshot] (pre-clear). Each special activates at most once.
/// Wilds in the clear set do not activate effects.
V4ClosureResult resolveSpecialClosure({
  required List<List<V4Piece?>> snapshot,
  required List<V4Coord> matchCells,
  required List<V4Coord> blocked,
}) {
  final size = snapshot.length;
  final obstacles = blockedKeySet(blocked);
  final clear = <String>{for (final c in matchCells) c.key};
  final activated = <String>{};
  final activations = <V4Activation>[];
  var hasMultiplier = false;

  // Priority queue: row-major among pending activatable cells.
  final pending = <V4Coord>[
    for (final c in matchCells)
      if (_activatable(snapshot[c.row][c.column])) c,
  ]..sort(_rowMajor);

  while (pending.isNotEmpty) {
    pending.sort(_rowMajor);
    final cell = pending.removeAt(0);
    if (activated.contains(cell.key)) continue;
    final piece = snapshot[cell.row][cell.column];
    if (piece == null || !piece.kind.hasActivationEffect) continue;
    activated.add(cell.key);

    final affected = <V4Coord>[];
    switch (piece.kind) {
      case V4PieceKind.bomb:
        affected.addAll(_bombArea(cell, size, snapshot, obstacles, clear));
      case V4PieceKind.lightning:
        affected.addAll(
          _lightningRay(cell, piece.axis!, size, snapshot, obstacles, clear),
        );
      case V4PieceKind.multiplier:
        hasMultiplier = true;
      case V4PieceKind.normal:
      case V4PieceKind.wild:
        break;
    }

    activations.add(
      V4Activation(kind: piece.kind, at: cell, targets: affected),
    );

    for (final t in affected) {
      if (!clear.add(t.key)) continue;
      final tp = snapshot[t.row][t.column];
      if (_activatable(tp) && !activated.contains(t.key)) {
        pending.add(t);
      }
    }
  }

  final cleared = clear.map((k) {
    final parts = k.split(',');
    return V4Coord(int.parse(parts[0]), int.parse(parts[1]));
  }).toList()..sort(_rowMajor);

  return V4ClosureResult(
    cleared: cleared,
    activations: activations,
    hasMultiplier: hasMultiplier,
  );
}

bool _activatable(V4Piece? p) =>
    p != null && p.kind.hasActivationEffect;

int _rowMajor(V4Coord a, V4Coord b) {
  final byRow = a.row.compareTo(b.row);
  return byRow != 0 ? byRow : a.column.compareTo(b.column);
}

List<V4Coord> _bombArea(
  V4Coord center,
  int size,
  List<List<V4Piece?>> snapshot,
  Set<String> obstacles,
  Set<String> clear,
) {
  final out = <V4Coord>[];
  for (var dr = -1; dr <= 1; dr++) {
    for (var dc = -1; dc <= 1; dc++) {
      final r = center.row + dr;
      final c = center.column + dc;
      if (!inBounds(r, c, size)) continue;
      final key = '$r,$c';
      if (obstacles.contains(key)) continue;
      if (snapshot[r][c] == null) continue;
      out.add(V4Coord(r, c));
    }
  }
  out.sort(_rowMajor);
  return out;
}

List<V4Coord> _lightningRay(
  V4Coord origin,
  V4Axis axis,
  int size,
  List<List<V4Piece?>> snapshot,
  Set<String> obstacles,
  Set<String> clear,
) {
  final out = <V4Coord>[];
  void walk(int dr, int dc) {
    var r = origin.row + dr;
    var c = origin.column + dc;
    while (inBounds(r, c, size)) {
      final key = '$r,$c';
      if (obstacles.contains(key)) break;
      if (snapshot[r][c] != null) out.add(V4Coord(r, c));
      r += dr;
      c += dc;
    }
  }

  if (axis == V4Axis.horizontal) {
    walk(0, -1);
    walk(0, 1);
  } else {
    walk(-1, 0);
    walk(1, 0);
  }
  // Origin already in match clear; include occupied origin for completeness
  // only if occupied (it is).
  if (snapshot[origin.row][origin.column] != null) {
    out.add(origin);
  }
  out.sort(_rowMajor);
  return out;
}
