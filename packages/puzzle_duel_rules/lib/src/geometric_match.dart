// Shared geometric match candidate. No mode, RNG, score, or presentation state.

/// A group is an immutable, sorted set of row-major cell indices.
final class GeometricMatch {
  GeometricMatch(Iterable<int> indices)
    : indices = List<int>.unmodifiable(indices.toList()..sort());
  final List<int> indices;
}

/// Finds maximal same-identity orthogonal components that exactly match an
/// approved family, plus maximal straight runs of at least three cells.
/// Overlapping candidates merge; merely touching candidates do not.
/// Empty cells are null. Shape identity (not direction) is supplied by caller.
List<GeometricMatch> scanGeometricMatches<T extends Object>(
  List<List<T?>> board,
) {
  final n = board.length;
  if (n == 0 || board.any((row) => row.length != n)) {
    throw ArgumentError('Expected nonempty square board');
  }
  final seen = <int>{};
  final candidates = <Set<int>>[];
  T? at(int i) => board[i ~/ n][i % n];
  Iterable<int> neighbors(int i) sync* {
    final r = i ~/ n;
    final c = i % n;
    if (r > 0) yield i - n;
    if (c > 0) yield i - 1;
    if (c + 1 < n) yield i + 1;
    if (r + 1 < n) yield i + n;
  }

  for (var i = 0; i < n * n; i++) {
    final shape = at(i);
    if (shape == null || !seen.add(i)) continue;
    final component = <int>{i};
    final pending = <int>[i];
    while (pending.isNotEmpty) {
      final current = pending.removeLast();
      for (final next in neighbors(current)) {
        if (at(next) == shape && seen.add(next)) {
          component.add(next);
          pending.add(next);
        }
      }
    }
    if (_isFamily(component, n, neighbors)) candidates.add(component);
  }

  // Straight runs are valid even inside a non-family component.
  for (var axis = 0; axis < 2; axis++) {
    for (var line = 0; line < n; line++) {
      int index(int offset) =>
          axis == 0 ? line * n + offset : offset * n + line;
      var start = 0;
      while (start < n) {
        final shape = at(index(start));
        if (shape == null) {
          start++;
          continue;
        }
        var end = start + 1;
        while (end < n && at(index(end)) == shape) {
          end++;
        }
        if (end - start >= 3) {
          candidates.add({for (var k = start; k < end; k++) index(k)});
        }
        start = end;
      }
    }
  }

  final merged = <Set<int>>[];
  for (final candidate in candidates) {
    final group = <int>{...candidate};
    for (var i = merged.length - 1; i >= 0; i--) {
      if (merged[i].any(group.contains)) {
        group.addAll(merged.removeAt(i));
      }
    }
    merged.add(group);
  }
  final result = merged.map(GeometricMatch.new).toList()
    ..sort((a, b) => a.indices.first.compareTo(b.indices.first));
  return List<GeometricMatch>.unmodifiable(result);
}

bool _isFamily(Set<int> cells, int n, Iterable<int> Function(int) neighbors) {
  if (cells.length < 4) return false;
  final rows = cells.map((i) => i ~/ n).toList()..sort();
  final cols = cells.map((i) => i % n).toList()..sort();
  final h = rows.last - rows.first + 1;
  final w = cols.last - cols.first + 1;
  // Filled square, not merely a square bounding box.
  if (h == w && h >= 2 && cells.length == h * w) return true;

  final adjacent = {
    for (final i in cells) i: neighbors(i).where(cells.contains).toList(),
  };
  final joints = cells.where((i) => adjacent[i]!.length >= 3).toList();
  if (joints.length == 1) {
    final joint = joints.single;
    // T or plus: all cells on the joint's row/column, exactly 3 or 4 arms.
    // Connectedness guarantees contiguous arms; each arm may be unequal.
    return cells.every((i) => i ~/ n == joint ~/ n || i % n == joint % n);
  }
  if (joints.isNotEmpty) return false;

  // L, S/Z or U: one simple orthogonal path with one or two bends.
  // A cycle (e.g. a ring) or a path with three bends is not a family.
  final endpoints = cells.where((i) => adjacent[i]!.length == 1).toList();
  if (endpoints.length != 2) return false;
  var current = endpoints.first;
  int? previous;
  int? direction;
  var bends = 0;
  var visited = 1;
  while (true) {
    final next = adjacent[current]!.where((i) => i != previous).toList();
    if (next.isEmpty) break;
    if (next.length != 1) return false;
    final step = next.single - current;
    if (direction != null && direction != step) bends++;
    direction = step;
    previous = current;
    current = next.single;
    visited++;
    if (visited > cells.length || bends > 2) return false;
  }
  return visited == cells.length && (bends == 1 || bends == 2);
}
