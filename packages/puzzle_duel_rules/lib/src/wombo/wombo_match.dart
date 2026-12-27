part of '../../puzzle_duel_rules.dart';

/// One orthogonal connected component. [groupId] is the smallest row-major cell.
final class WomboMatchGroup {
  WomboMatchGroup({
    required this.groupId,
    required List<Coordinate> cells,
    required this.shape,
  }) : cells = List<Coordinate>.unmodifiable(cells),
       groupSize = cells.length;

  final String groupId;
  final List<Coordinate> cells;
  final Shape shape;
  final int groupSize;
}

final class WomboGroupScan {
  WomboGroupScan({
    required List<WomboMatchGroup> groups,
    required List<Coordinate> clearedCells,
  }) : groups = List<WomboMatchGroup>.unmodifiable(groups),
       clearedCells = List<Coordinate>.unmodifiable(clearedCells);

  final List<WomboMatchGroup> groups;
  final List<Coordinate> clearedCells;

  bool get foundGroup => groups.isNotEmpty;
}

const _womboNeighborDeltas = <(int, int)>[
  (-1, 0), // up
  (0, 1), // right
  (1, 0), // down
  (0, -1), // left
];

/// Four-way flood fill. Shape is the identity. Direction and render color are ignored.
/// Diagonal neighbors are never visited.
WomboGroupScan scanWomboGroups(
  List<List<Piece?>> cells, {
  WomboRulesetConfig config = WomboRulesetConfig.phase1,
}) {
  final size = cells.length;
  if (size != config.boardSize ||
      config.diagonalAdjacency ||
      !config.orthogonalAdjacency) {
    throw ArgumentError(
      'Wombo scan requires the configured orthogonal 8x8 board',
    );
  }
  for (final row in cells) {
    if (row.length != size) {
      throw ArgumentError('Wombo scan requires a square board');
    }
  }

  if (config.usesSharedPatterns) {
    final scan = config.usesFinalPatterns
        ? scanSharedPatternGroupsV2(cells)
        : scanSharedPatternGroups(cells);
    return WomboGroupScan(
      groups: [
        for (final group in scan.groups)
          WomboMatchGroup(
            groupId: '${group.first.row},${group.first.column}',
            cells: group,
            shape: cells[group.first.row][group.first.column]!.shape,
          ),
      ],
      clearedCells: scan.cleared,
    );
  }

  final seen = List<bool>.filled(size * size, false);
  final groups = <WomboMatchGroup>[];

  for (var row = 0; row < size; row++) {
    for (var column = 0; column < size; column++) {
      final index = row * size + column;
      if (seen[index]) continue;
      final piece = cells[row][column];
      if (piece == null) {
        seen[index] = true;
        continue;
      }
      final component = <Coordinate>[];
      final stack = <Coordinate>[Coordinate._(row, column)];
      seen[index] = true;
      while (stack.isNotEmpty) {
        final current = stack.removeLast();
        component.add(current);
        for (final delta in _womboNeighborDeltas) {
          final nextRow = current.row + delta.$1;
          final nextColumn = current.column + delta.$2;
          if (nextRow < 0 ||
              nextColumn < 0 ||
              nextRow >= size ||
              nextColumn >= size) {
            continue;
          }
          final nextIndex = nextRow * size + nextColumn;
          if (seen[nextIndex]) continue;
          final next = cells[nextRow][nextColumn];
          if (next == null || next.shape != piece.shape) continue;
          seen[nextIndex] = true;
          stack.add(Coordinate._(nextRow, nextColumn));
        }
      }
      final straightTriple =
          config.straightTriples &&
          component.length == 3 &&
          (component.every((cell) => cell.row == component.first.row) ||
              component.every((cell) => cell.column == component.first.column));
      if (component.length < config.minGroupSize && !straightTriple) continue;
      component.sort((left, right) {
        final byRow = left.row.compareTo(right.row);
        return byRow != 0 ? byRow : left.column.compareTo(right.column);
      });
      final origin = component.first;
      groups.add(
        WomboMatchGroup(
          groupId: '${origin.row},${origin.column}',
          cells: component,
          shape: piece.shape,
        ),
      );
    }
  }

  groups.sort((left, right) => left.groupId.compareTo(right.groupId));
  final cleared = <Coordinate>[for (final group in groups) ...group.cells]
    ..sort((left, right) {
      final byRow = left.row.compareTo(right.row);
      return byRow != 0 ? byRow : left.column.compareTo(right.column);
    });
  final unique = <String>{};
  for (final cell in cleared) {
    if (!unique.add('${cell.row},${cell.column}')) {
      throw StateError('Wombo group scan double-counted a cell');
    }
  }
  return WomboGroupScan(groups: groups, clearedCells: cleared);
}
