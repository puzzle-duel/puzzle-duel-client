part of '../puzzle_duel_rules.dart';

/// Immutable geometric match groups, with stable numeric row-major ordering.
/// This candidate is deliberately not selected by historical wire rulesets.
final class SharedPatternScan {
  SharedPatternScan(List<List<Coordinate>> groups)
    : groups = List<List<Coordinate>>.unmodifiable(
        groups.map(List<Coordinate>.unmodifiable),
      ),
      cleared = List<Coordinate>.unmodifiable(
        groups.expand((group) => group).toList()..sort((a, b) {
          final row = a.row.compareTo(b.row);
          return row != 0 ? row : a.column.compareTo(b.column);
        }),
      );

  final List<List<Coordinate>> groups;
  final List<Coordinate> cleared;
  int get matchGroupCount => groups.length;
  bool get foundMatch => cleared.isNotEmpty;
}

SharedPatternScan scanSharedPatternGroups(List<List<Piece?>> cells) {
  _requireMatchBoard(cells);
  final size = cells.length;
  final matches = scanGeometricMatches<Shape>([
    for (final row in cells) [for (final piece in row) piece?.shape],
  ]);
  return SharedPatternScan([
    for (final group in matches)
      [
        for (final index in group.indices)
          Coordinate._(index ~/ size, index % size),
      ],
  ]);
}

/// Clear candidate matches once, leaving movement, scoring, supply and replay
/// to their existing versioned callers. Input cells are never modified.
MatchClearResult clearSharedPatternMatches(List<List<Piece?>> cells) {
  final scan = scanSharedPatternGroups(cells);
  final after = [
    for (final row in cells) [...row],
  ];
  for (final cell in scan.cleared) {
    after[cell.row][cell.column] = null;
  }
  return MatchClearResult(
    before: cells,
    cleared: scan.cleared,
    cells: after,
    matchGroupCount: scan.matchGroupCount,
  );
}

/// Final candidate adapter; dispatch must pin the new identity explicitly.
SharedPatternScan scanSharedPatternGroupsV2(List<List<Piece?>> cells) {
  _requireMatchBoard(cells);
  final size = cells.length;
  final matches = scanGeometricMatchesV2<Shape>([
    for (final row in cells) [for (final piece in row) piece?.shape],
  ]);
  return SharedPatternScan([
    for (final group in matches)
      [
        for (final index in group.indices)
          Coordinate._(index ~/ size, index % size),
      ],
  ]);
}

MatchClearResult clearSharedPatternMatchesV2(List<List<Piece?>> cells) {
  final scan = scanSharedPatternGroupsV2(cells);
  final after = [
    for (final row in cells) [...row],
  ];
  for (final cell in scan.cleared) {
    after[cell.row][cell.column] = null;
  }
  return MatchClearResult(
    before: cells,
    cleared: scan.cleared,
    cells: after,
    matchGroupCount: scan.matchGroupCount,
  );
}
