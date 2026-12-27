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

/// PZD-79 final candidate v2. The original scanner stays immutable for old
/// replay evidence. Callers must pin the new rules identity before dispatch.
List<GeometricMatch> scanGeometricMatchesV2<T extends Object>(
  List<List<T?>> board,
) {
  final n = board.length;
  final original = scanGeometricMatches(board);
  final hits = original.expand((g) => g.indices).toSet();
  final candidates = original.map((g) => g.indices.toSet()).toList();
  T? at(int i) => board[i ~/ n][i % n];
  const dr = [-1, 0, 1, 0];
  const dc = [0, 1, 0, -1];
  int step(int i, int d) {
    final r = i ~/ n + dr[d];
    final c = i % n + dc[d];
    return r < 0 || r >= n || c < 0 || c >= n ? -1 : r * n + c;
  }

  Iterable<int> neighbors(int i) =>
      [for (var d = 0; d < 4; d++) step(i, d)].where((j) => j >= 0);
  final visited = <int>{};
  for (var i = 0; i < n * n; i++) {
    final shape = at(i);
    if (shape == null || !visited.add(i)) continue;
    final component = <int>{i};
    final queue = <int>[i];
    for (var index = 0; index < queue.length; index++) {
      for (final next in neighbors(queue[index])) {
        if (at(next) == shape && visited.add(next)) {
          component.add(next);
          queue.add(next);
        }
      }
    }
    if (component.length < 4 || _isFamily(component, n, neighbors)) continue;
    int compare(List<int> a, List<int> b) {
      for (var k = 0; k < a.length && k < b.length; k++) {
        if (a[k] != b[k]) return a[k] - b[k];
      }
      return a.length - b.length;
    }

    List<int>? canonical;
    var transforms = <Map<int, int>>[];
    for (var t = 0; t < 8; t++) {
      final points = <(int, int, int)>[];
      for (final p in component) {
        var r = p ~/ n;
        var c = p % n;
        if (t >= 4) c = -c;
        for (var k = 0; k < t % 4; k++) {
          final previousR = r;
          r = c;
          c = -previousR;
        }
        points.add((p, r, c));
      }
      final rows = points.map((x) => x.$2).toList()..sort();
      final cols = points.map((x) => x.$3).toList()..sort();
      final map = {
        for (final x in points)
          x.$1: (x.$2 - rows.first) * n + x.$3 - cols.first,
      };
      final key = map.values.toList()..sort();
      final order = canonical == null ? -1 : compare(key, canonical);
      if (order < 0) {
        canonical = key;
        transforms = [map];
      } else if (order == 0) {
        transforms.add(map);
      }
    }
    List<int> canonicalKey(List<int> cells) {
      final keys = [
        for (final t in transforms) [for (final p in cells) t[p]!]..sort(),
      ]..sort(compare);
      return keys.first;
    }

    while (component.length >= 4) {
      var best = <int>[];
      var bestOverlap = -1;
      var bestFamily = -1;
      List<int>? bestKey;
      void consider(List<int> raw, int family) {
        if (raw.length < 4 || raw.length < best.length) return;
        final sorted = [...raw]..sort();
        final overlap = sorted.where(hits.contains).length;
        if (sorted.length == best.length) {
          if (overlap < bestOverlap) return;
          if (overlap == bestOverlap && family < bestFamily) return;
          if (overlap == bestOverlap && family == bestFamily) {
            final key = canonicalKey(sorted);
            final previousKey = bestKey ??= canonicalKey(best);
            final order = compare(key, previousKey);
            if (order > 0 || (order == 0 && compare(sorted, best) >= 0)) {
              return;
            }
          }
        }
        best = sorted;
        bestOverlap = overlap;
        bestFamily = family;
        bestKey = null;
      }

      List<int> ray(int p, int d) {
        final out = <int>[];
        for (var q = step(p, d); component.contains(q); q = step(q, d)) {
          out.add(q);
        }
        return out;
      }

      final rays = {
        for (final p in component) p: [for (var d = 0; d < 4; d++) ray(p, d)],
      };
      for (final p in component) {
        final arms = rays[p]!;
        final square = <int>[p];
        for (var k = 1; p ~/ n + k < n && p % n + k < n; k++) {
          final edge = [
            for (var t = 0; t <= k; t++) p + k * n + t,
            for (var t = 0; t < k; t++) p + t * n + k,
          ];
          if (!edge.every(component.contains)) break;
          square.addAll(edge);
          consider(square, 4);
        }
        for (var d = 0; d < 4; d++) {
          final other = (d + 1) % 4;
          if (arms[d].isNotEmpty && arms[other].isNotEmpty) {
            consider([p, ...arms[d], ...arms[other]], 2);
          }
        }
        if (arms.where((a) => a.isNotEmpty).length >= 3) {
          consider([p, ...arms.expand((a) => a)], 5);
        }
        for (final d in [1, 2]) {
          final middle = <int>[p];
          for (final q in arms[d]) {
            middle.add(q);
            for (final a in [(d + 1) % 4, (d + 3) % 4]) {
              for (final b in [(d + 1) % 4, (d + 3) % 4]) {
                if (a == b && middle.length == 2) continue;
                final first = arms[a];
                final last = rays[q]![b];
                if (first.isNotEmpty && last.isNotEmpty) {
                  consider([...first, ...middle, ...last], 3);
                }
              }
            }
          }
        }
        for (final h in [1, 3]) {
          for (final v in [0, 2]) {
            for (final first in [h, v]) {
              var q = p;
              var d = first;
              final path = <int>[p];
              while (true) {
                q = step(q, d);
                if (!component.contains(q)) break;
                path.add(q);
                d = d == h ? v : h;
              }
              consider(path, 1);
            }
          }
        }
      }
      if (best.isEmpty) break;
      candidates.add(best.toSet());
      component.removeAll(best);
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
