import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  test('shared adapter ignores direction, preserves input and legacy scan', () {
    final cells = List.generate(5, (_) => List<Piece?>.filled(5, null));
    cells[1][1] = const Piece(shape: Shape.circle, direction: Direction.up);
    cells[1][2] = const Piece(shape: Shape.circle, direction: Direction.left);
    cells[2][1] = const Piece(shape: Shape.circle, direction: Direction.down);
    cells[2][2] = const Piece(shape: Shape.circle, direction: Direction.right);
    final initial = [
      for (final row in cells) [...row],
    ];
    expect(scanMatchGroups(cells).cleared, isEmpty);
    final scan = scanSharedPatternGroups(cells);
    expect(scan.matchGroupCount, 1);
    expect(scan.cleared.map((c) => c.toJson()), [
      [1, 1],
      [1, 2],
      [2, 1],
      [2, 2],
    ]);
    final result = clearSharedPatternMatches(cells);
    expect(result.uniqueClearedCount, 4);
    expect(result.matchGroupCount, 1);
    expect(result.cells.expand((row) => row).whereType<Piece>(), isEmpty);
    expect(cells, initial);
  });

  test('clear does not promote a leftover pair', () {
    final cells = List.generate(5, (_) => List<Piece?>.filled(5, null));
    // Run across the top with a square joined below by a single bridge.
    for (final (r, c) in [
      (0, 0),
      (0, 1),
      (0, 2),
      (1, 2),
      (2, 2),
      (2, 3),
      (3, 2),
      (3, 3),
    ]) {
      cells[r][c] = const Piece(shape: Shape.circle, direction: Direction.up);
    }
    // Both intersecting runs clear; the remaining two cells form a pair,
    // not a square. No new invalid match is promoted by clear alone.
    final first = clearSharedPatternMatches(cells);
    expect(first.uniqueClearedCount, 6);
    expect(scanSharedPatternGroups(first.cells).foundMatch, isFalse);
  });
}
