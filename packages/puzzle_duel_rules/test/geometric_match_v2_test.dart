import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:puzzle_duel_rules/src/geometric_match.dart';
import 'package:test/test.dart';

List<List<String?>> board(List<String> rows, {int n = 8}) => [
  for (var r = 0; r < n; r++)
    [
      for (var c = 0; c < n; c++)
        if (r < rows.length && c < rows[r].length && rows[r][c] != '.')
          rows[r][c]
        else
          null,
    ],
];

List<int> clear(List<List<String?>> b) =>
    scanGeometricMatchesV2(b).expand((g) => g.indices).toList()..sort();
List<int> stones(List<List<String?>> b) => [
  for (var r = 0; r < b.length; r++)
    for (var c = 0; c < b.length; c++)
      if (b[r][c] != null) r * b.length + c,
];
List<List<String?>> rotate(List<List<String?>> b) => [
  for (var r = 0; r < b.length; r++)
    [for (var c = 0; c < b.length; c++) b[b.length - 1 - c][r]],
];
List<List<String?>> mirror(List<List<String?>> b) => [
  for (final r in b) r.reversed.toList(),
];

void main() {
  const families = [
    ['aaa'],
    ['a', 'a', 'a'],
    ['aa', 'aa'],
    ['aaa', 'aaa', 'aaa'],
    ['a', 'a', 'aa'],
    ['a', 'a', 'a', 'aaa'],
    ['aaa', '.a'],
    ['aaaaa', '.a', '.a'],
    ['.aa', 'aa'],
    ['aa', '.aa'],
    ['aaa', '..a', '..aaaa'],
    ['.a', 'aaa', '.a'],
    ['..a', '..a', 'aaaaa', '..a'],
    ['a.a', 'aaa'],
    ['a....a', 'a....a', 'aaaaaa'],
    ['.aa', 'aa', 'a'],
    ['aa', '.aa', '..aa'],
    ['aa', '.aa', '..aa', '...a'],
    ['aa', '.aa', '..aa', '...aa', '....aa', '.....aa', '......aa', '.......a'],
  ];
  test('all families, scales, rotations and reflections on 5–8 boards', () {
    for (var n = 5; n <= 8; n++) {
      for (final rows in families) {
        if (rows.length > n || rows.any((r) => r.length > n)) continue;
        var b = board(rows, n: n);
        for (var t = 0; t < 4; t++) {
          for (final v in [b, mirror(b)]) {
            expect(clear(v), stones(v));
          }
          b = rotate(b);
        }
      }
    }
  });
  test('actual UAT screenshot: opposing staircases', () {
    final b = board([
      '........',
      '........',
      '........',
      '........',
      '....ggp.',
      '...ggpp.',
      '...gpp..',
      '........',
    ]);
    expect(scanGeometricMatches(b), isEmpty);
    expect(scanGeometricMatchesV2(b).map((g) => g.indices), [
      [36, 37, 43, 44, 51],
      [38, 45, 46, 52, 53],
    ]);
  });
  test('T, L, U and square with extras choose a genuine pattern', () {
    for (final (rows, count) in [
      (['aaa', '.aa'], 4),
      (['a', 'aa', 'aa'], 4),
      (['a.aa', 'aaa'], 5),
      (['aa', 'aa', '.a'], 4),
    ]) {
      var b = board(rows);
      for (var t = 0; t < 4; t++) {
        for (final v in [b, mirror(b)]) {
          expect(clear(v), hasLength(count));
        }
        b = rotate(b);
      }
    }
    expect(clear(board(['aaa', '.aa'])), [0, 1, 2, 9]);
    expect(clear(board(['a.aa', 'aaa'])), [0, 2, 8, 9, 10]);
  });
  test('negative families and independent straight runs', () {
    for (final rows in [
      ['a..', '.a.', '..a'],
      ['aa', 'a.'],
      ['ab', 'ba'],
      ['..'],
    ]) {
      expect(clear(board(rows)), isEmpty);
    }
    expect(
      scanGeometricMatchesV2(board(['aaa...', '...bbb'])).map((g) => g.indices),
      [
        [0, 1, 2],
        [11, 12, 13],
      ],
    );
    expect(clear(board(['a.a.', 'aaaa'])), [2, 8, 9, 10, 11]);
  });
  test(
    'exhaustive 4x4 final v2 digest, uniqueness and count symmetry',
    () {
      final serialized = StringBuffer();
      for (var mask = 0; mask < 1 << 16; mask++) {
        final b = [
          for (var r = 0; r < 4; r++)
            [
              for (var c = 0; c < 4; c++)
                if (mask & (1 << (r * 4 + c)) != 0) 'a' else null,
            ],
        ];
        final before = jsonEncode(b);
        final gs = scanGeometricMatchesV2(b);
        final hits = gs.expand((g) => g.indices).toList();
        final encoded = jsonEncode(gs.map((g) => g.indices).toList());
        serialized.writeln(encoded);
        expect(hits.toSet(), hasLength(hits.length));
        expect(hits.every((i) => b[i ~/ 4][i % 4] == 'a'), isTrue);
        expect(
          scanGeometricMatches(b).expand((g) => g.indices).every(hits.contains),
          isTrue,
        );
        expect(
          jsonEncode(scanGeometricMatchesV2(b).map((g) => g.indices).toList()),
          encoded,
        );
        expect(jsonEncode(b), before);
        expect(clear(rotate(b)), hasLength(hits.length));
        expect(clear(mirror(b)), hasLength(hits.length));
      }
      expect(
        sha256.convert(utf8.encode(serialized.toString())).toString(),
        '4b5e3f4b445dce0015e3d155dc19032850fe91c9dcf74894bd5ad68935c07270',
      );
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
