import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:puzzle_duel_rules/src/geometric_match.dart';
import 'package:test/test.dart';

List<List<String?>> board(List<String> rows, {int n = 8}) => [
  for (var y = 0; y < n; y++)
    [
      for (var x = 0; x < n; x++)
        if (y < rows.length && x < rows[y].length && rows[y][x] != '.')
          rows[y][x]
        else
          null,
    ],
];

List<int> cleared(List<List<String?>> b) =>
    scanGeometricMatches(b).expand((g) => g.indices).toList()..sort();

List<int> stones(List<List<String?>> b) => [
  for (var y = 0; y < b.length; y++)
    for (var x = 0; x < b.length; x++)
      if (b[y][x] != null) y * b.length + x,
];

List<List<String?>> rotate(List<List<String?>> b) => [
  for (var y = 0; y < b.length; y++)
    [for (var x = 0; x < b.length; x++) b[b.length - 1 - x][y]],
];

void main() {
  final patterns = <String, List<String>>{
    'horizontal': ['aaa'],
    'vertical': ['a', 'a', 'a'],
    'square': ['aa', 'aa'],
    'expanded square': ['aaa', 'aaa', 'aaa'],
    'L': ['a', 'a', 'aa'],
    'expanded L 4x3': ['a', 'a', 'a', 'aaa'],
    'T': ['aaa', '.a'],
    'asymmetric T': ['aaaaa', '.a', '.a', '.a'],
    'S': ['.aa', 'aa'],
    'Z': ['aa', '.aa'],
    'expanded Z': ['aaa', '..a', '..aaaa'],
    'plus': ['.a', 'aaa', '.a'],
    'expanded plus': ['..a', '..a', 'aaaaa', '..a'],
    'U': ['a.a', 'aaa'],
    'expanded U': ['a....a', 'a....a', 'aaaaaa'],
  };
  for (final entry in patterns.entries) {
    test('${entry.key}: all rotations and reflections', () {
      for (var n = 5; n <= 8; n++) {
        if (entry.value.length > n || entry.value.any((r) => r.length > n)) {
          continue;
        }
        var b = board(entry.value, n: n);
        for (var r = 0; r < 4; r++) {
          for (final variant in [
            b,
            [for (final row in b) row.reversed.toList()],
          ]) {
            expect(cleared(variant), stones(variant));
            expect(scanGeometricMatches(variant), hasLength(1));
          }
          b = rotate(b);
        }
      }
    });
  }

  test('diagonal, corner triple, mixed identity, and empty fail to match', () {
    for (final rows in [
      ['a..', '.a.', '..a'],
      ['aa', 'a.'],
      ['ab', 'ba'],
      ['..'],
    ]) {
      expect(cleared(board(rows)), isEmpty);
    }
  });

  test('irregular staircase is not automatically cleared', () {
    expect(cleared(board(['aa..', '.aa.', '..aa'])), isEmpty);
  });

  test('non-family component preserves only straight-run hits', () {
    expect(cleared(board(['aaa', 'aa.'])), [0, 1, 2]);
  });

  test('filled non-square rectangle clears because of lines', () {
    final b = board(['aaa', 'aaa', 'aaa', 'aaa']);
    expect(cleared(b), stones(b));
    expect(scanGeometricMatches(b), hasLength(1));
  });

  test('diagonally touching matches are independent', () {
    final b = board(['aaa...', '...bbb']);
    expect(scanGeometricMatches(b).map((g) => g.indices), [
      [0, 1, 2],
      [11, 12, 13],
    ]);
  });

  test('overlapping straight runs and family clear each cell once', () {
    final b = board(['.a.', 'aaa', '.a.']);
    expect(cleared(b), stones(b));
    expect(scanGeometricMatches(b), hasLength(1));
  });

  test('invalid geometry rejected', () {
    expect(() => scanGeometricMatches<String>([]), throwsArgumentError);
    expect(
      () => scanGeometricMatches<String>([
        ['a', null],
      ]),
      throwsArgumentError,
    );
  });

  test('exhaustive 4x4 geometry agrees with TypeScript digest', () {
    const n = 4;
    final output = StringBuffer();
    for (var mask = 0; mask < (1 << 16); mask++) {
      final b = [
        for (var y = 0; y < n; y++)
          [
            for (var x = 0; x < n; x++)
              (mask & (1 << (y * n + x))) != 0 ? 'a' : null,
          ],
      ];
      final groups = scanGeometricMatches(b);
      output.writeln(jsonEncode(groups.map((g) => g.indices).toList()));
    }
    expect(
      sha256.convert(utf8.encode(output.toString())).toString(),
      '41ad885a5813e7ba67130ecb5184fc2058e0317206f9c18f539cf8baacd92f37',
    );
  });
}
