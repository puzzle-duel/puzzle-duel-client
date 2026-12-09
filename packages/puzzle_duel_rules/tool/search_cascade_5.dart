import 'dart:io';

import 'package:puzzle_duel_rules/core001_v4.dart';

V4Piece n(V4Shape s, V4Direction d) => V4Piece.normal(shape: s, direction: d);

void dumpBoard(List<List<V4Piece?>> cells) {
  for (var r = 0; r < 5; r++) {
    final row = <String>[];
    for (var c = 0; c < 5; c++) {
      final p = cells[r][c];
      row.add(p == null ? 'null' : '${p.shape!.wire}/${p.direction.wire}');
    }
    stdout.writeln(row.join(' | '));
  }
}

bool tryMove(
  List<List<V4Piece?>> cells,
  V4Piece piece,
  int er,
  int ec, {
  required int wantWaves,
}) {
  if (cells[er][ec] != null) return false;
  if (findMatchesV4(cells).isNotEmpty) return false;
  final board = cells.map((row) => List<V4Piece?>.from(row)).toList();
  final state = V4GameState(
    boardSize: 5,
    baseMoveLimit: 25,
    bonusCap: 8,
    bonusGranted: 0,
    blocked: const [],
    cells: board,
    offers: [
      V4OfferLive(piece),
      V4OfferLive(n(V4Shape.diamond, V4Direction.up)),
      V4OfferLive(n(V4Shape.triangle, V4Direction.left)),
    ],
    futurePieces: const [],
    turnsUsed: 0,
    score: 0,
    status: V4GameStatus.inProgress,
  );
  final result = applyMoveV4(state, V4Move(offerIndex: 0, row: er, col: ec));
  if (result is! V4MoveApplied || result.waves.length != wantWaves) {
    return false;
  }
  final occ = occupiedCount(board) + 1;
  stdout.writeln(
    'FOUND$wantWaves occ=$occ score=${result.finalState.score} '
    'bonus=${result.bonusGrantedThisMove}',
  );
  dumpBoard(cells);
  stdout.writeln(
    'OFFER ${piece.shape!.wire}/${piece.direction.wire} @$er,$ec',
  );
  for (final w in result.waves) {
    stdout.writeln(
      'W${w.wave} clear=${w.cleared.map((c) => '(${c.row},${c.column})').join(' ')} '
      'moved=${w.moved.map((m) => '${m.from.row},${m.from.column}->${m.to.row},${m.to.column}').toList()} '
      'd=${w.scoreDelta}',
    );
  }
  return true;
}

List<List<V4Piece?>> baseW4() => [
      [
        null,
        n(V4Shape.circle, V4Direction.left),
        n(V4Shape.triangle, V4Direction.right),
        n(V4Shape.diamond, V4Direction.up),
        n(V4Shape.circle, V4Direction.down),
      ],
      [
        n(V4Shape.circle, V4Direction.right),
        n(V4Shape.triangle, V4Direction.down),
        n(V4Shape.triangle, V4Direction.up),
        n(V4Shape.circle, V4Direction.left),
        n(V4Shape.circle, V4Direction.down),
      ],
      [n(V4Shape.triangle, V4Direction.up), null, null, n(V4Shape.triangle, V4Direction.left), null],
      [
        null,
        n(V4Shape.diamond, V4Direction.left),
        n(V4Shape.triangle, V4Direction.right),
        n(V4Shape.circle, V4Direction.up),
        null,
      ],
      [
        n(V4Shape.circle, V4Direction.up),
        null,
        n(V4Shape.circle, V4Direction.left),
        null,
        n(V4Shape.circle, V4Direction.up),
      ],
    ];

void main() {
  final pool = <V4Piece>[
    for (final s in V4Shape.values)
      for (final d in V4Direction.values)
        n(s, d),
  ];

  // Strategy A: extend verified 4-wave by filling empty cells (need ≥14 pre-place).
  stdout.writeln('strategy A: extend W4');
  final w4 = baseW4();
  final empties = <(int, int)>[
    for (var r = 0; r < 5; r++)
      for (var c = 0; c < 5; c++)
        if (w4[r][c] == null) (r, c),
  ];
  // Fill 1–3 extra cells then try every empty as placement + every offer.
  void recurse(List<List<V4Piece?>> cells, int fillDepth, int startIdx) {
    final occ = occupiedCount(cells);
    if (occ >= 14) {
      final e = <(int, int)>[
        for (var r = 0; r < 5; r++)
          for (var c = 0; c < 5; c++)
            if (cells[r][c] == null) (r, c),
      ];
      for (final piece in pool) {
        for (final (er, ec) in e) {
          if (tryMove(cells, piece, er, ec, wantWaves: 5)) {
            exit(0);
          }
        }
      }
    }
    if (fillDepth <= 0) return;
    for (var i = startIdx; i < empties.length; i++) {
      final (r, c) = empties[i];
      if (cells[r][c] != null) continue;
      for (final piece in pool) {
        cells[r][c] = piece;
        if (findMatchesV4(cells).isEmpty) {
          recurse(cells, fillDepth - 1, i + 1);
        }
        cells[r][c] = null;
      }
    }
  }

  // W4 has 16 occupied? count: row0=4, row1=5, row2=2, row3=3, row4=3 = 17? 
  // Actually empties are: (0,0)(2,1)(2,2)(2,4)(3,0)(3,4)(4,1)(4,3) = 8 empty → 17 occ
  // Wait 25-8=17. So already ≥14. Just try all placements on W4 empties first.
  stdout.writeln('W4 occ=${occupiedCount(w4)} empties=${empties.length}');
  for (final piece in pool) {
    for (final (er, ec) in empties) {
      if (tryMove(w4, piece, er, ec, wantWaves: 5)) exit(0);
    }
  }
  stdout.writeln('W4 alone no 5-wave; filling extras');
  recurse(w4, 2, 0);

  // Strategy B: random dense boards
  stdout.writeln('strategy B: random');
  var x = 424242;
  int next() {
    x = (x * 1103515245 + 12345) & 0x7fffffff;
    return x;
  }

  var best = 0;
  for (var attempts = 0; attempts < 200000; attempts++) {
    final cells = List.generate(5, (_) => List<V4Piece?>.filled(5, null));
    final occTarget = 15 + (next() % 5); // 15..19
    var placed = 0;
    var guard = 0;
    while (placed < occTarget && guard < 800) {
      guard++;
      final r = next() % 5;
      final c = next() % 5;
      if (cells[r][c] != null) continue;
      cells[r][c] = pool[next() % pool.length];
      if (findMatchesV4(cells).isNotEmpty) {
        cells[r][c] = null;
        continue;
      }
      placed++;
    }
    if (placed < 14) continue;
    final e = <(int, int)>[
      for (var r = 0; r < 5; r++)
        for (var c = 0; c < 5; c++)
          if (cells[r][c] == null) (r, c),
    ];
    for (final piece in pool) {
      for (final (er, ec) in e) {
        final board = cells.map((row) => List<V4Piece?>.from(row)).toList();
        final state = V4GameState(
          boardSize: 5,
          baseMoveLimit: 25,
          bonusCap: 8,
          bonusGranted: 0,
          blocked: const [],
          cells: board,
          offers: [
            V4OfferLive(piece),
            V4OfferLive(n(V4Shape.diamond, V4Direction.up)),
            V4OfferLive(n(V4Shape.triangle, V4Direction.left)),
          ],
          futurePieces: const [],
          turnsUsed: 0,
          score: 0,
          status: V4GameStatus.inProgress,
        );
        final result =
            applyMoveV4(state, V4Move(offerIndex: 0, row: er, col: ec));
        if (result is! V4MoveApplied) continue;
        if (result.waves.length > best) {
          best = result.waves.length;
          stdout.writeln('best=$best at attempts=$attempts');
        }
        if (result.waves.length == 5) {
          if (tryMove(cells, piece, er, ec, wantWaves: 5)) exit(0);
        }
      }
    }
    if (attempts > 0 && attempts % 20000 == 0) {
      stdout.writeln('progress $attempts best=$best');
    }
  }
  stdout.writeln('NOT FOUND best=$best');
}
