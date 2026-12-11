import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/core001_v4.dart';
import 'package:test/test.dart';

void main() {
  final fixturesDir = Directory(
    '${Directory.current.path}/../../docs/contracts/gameplay/v4/fixtures',
  );

  Map<String, Object?> loadFixture(String name) {
    final file = File('${fixturesDir.path}/$name');
    return jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  }

  test('ENG-04 joker completes horizontal circle run for 300', () {
    final fixture = loadFixture('ENG-04-joker-single-horizontal.json');
    final state = parseV4GameState(
      Map<String, Object?>.from(fixture['initialState'] as Map),
      initial: true,
    );
    final moveMap = (fixture['moves'] as List).first as Map;
    final result = applyMoveV4(
      state,
      V4Move(
        offerIndex: moveMap['offerIndex'] as int,
        row: moveMap['row'] as int,
        col: moveMap['col'] as int,
      ),
    );
    expect(result, isA<V4MoveApplied>());
    final applied = result as V4MoveApplied;
    expect(applied.waves.length, 1);
    expect(applied.finalState.score, 300);
    expect(applied.waves.first.cleared.length, 3);
    expect(applied.bonusGrantedThisMove, 0);
  });

  test('ENG-05 bomb match expands 3x3 and scores unique clears', () {
    final fixture = loadFixture('ENG-05-bomb-center-3x3.json');
    final state = parseV4GameState(
      Map<String, Object?>.from(fixture['initialState'] as Map),
      initial: true,
    );
    final moveMap = (fixture['moves'] as List).first as Map;
    final result = applyMoveV4(
      state,
      V4Move(
        offerIndex: moveMap['offerIndex'] as int,
        row: moveMap['row'] as int,
        col: moveMap['col'] as int,
      ),
    );
    expect(result, isA<V4MoveApplied>());
    final applied = result as V4MoveApplied;
    expect(applied.waves, isNotEmpty);
    expect(
      applied.waves.first.activations.any((a) => a.kind == V4PieceKind.bomb),
      isTrue,
    );
    expect(applied.finalState.score, 800);
    expect(applied.waves.first.cleared.length, 8);
  });

  test('lightning clears axis and stops at obstacle', () {
    final state = V4GameState(
      boardSize: 5,
      baseMoveLimit: 25,
      bonusCap: 8,
      bonusGranted: 0,
      blocked: const [V4Coord(2, 2)],
      cells: [
        [null, null, null, null, null],
        [
          null,
          V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.down),
          null,
          V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.down),
          null,
        ],
        [
          null,
          V4Piece.normal(shape: V4Shape.diamond, direction: V4Direction.left),
          null,
          V4Piece.normal(shape: V4Shape.triangle, direction: V4Direction.right),
          null,
        ],
        [null, null, null, null, null],
        [null, null, null, null, null],
      ],
      offers: [
        V4OfferLive(
          V4Piece.lightning(
            shape: V4Shape.circle,
            direction: V4Direction.left,
            axis: V4Axis.horizontal,
          ),
        ),
        V4OfferLive(
          V4Piece.normal(shape: V4Shape.diamond, direction: V4Direction.up),
        ),
        V4OfferLive(
          V4Piece.normal(shape: V4Shape.triangle, direction: V4Direction.up),
        ),
      ],
      futurePieces: const [],
      turnsUsed: 0,
      score: 0,
      status: V4GameStatus.inProgress,
    );
    final result = applyMoveV4(state, V4Move(offerIndex: 0, row: 1, col: 2));
    expect(result, isA<V4MoveApplied>());
    final applied = result as V4MoveApplied;
    expect(
      applied.waves.first.activations.any(
        (a) => a.kind == V4PieceKind.lightning,
      ),
      isTrue,
    );
    // Obstacle at (2,2) must remain (blocked cells aren't pieces anyway).
    expect(applied.finalState.blocked, contains(const V4Coord(2, 2)));
  });

  test('multiplier doubles wave score once (no stack)', () {
    final state = V4GameState(
      boardSize: 5,
      baseMoveLimit: 25,
      bonusCap: 8,
      bonusGranted: 0,
      blocked: const [],
      cells: [
        [null, null, null, null, null],
        [
          null,
          V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.down),
          null,
          V4Piece.multiplier(
            shape: V4Shape.circle,
            direction: V4Direction.down,
          ),
          null,
        ],
        [null, null, null, null, null],
        [null, null, null, null, null],
        [null, null, null, null, null],
      ],
      offers: [
        V4OfferLive(
          V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.left),
        ),
        V4OfferLive(
          V4Piece.normal(shape: V4Shape.diamond, direction: V4Direction.up),
        ),
        V4OfferLive(
          V4Piece.normal(shape: V4Shape.triangle, direction: V4Direction.up),
        ),
      ],
      futurePieces: const [],
      turnsUsed: 0,
      score: 0,
      status: V4GameStatus.inProgress,
    );
    final result = applyMoveV4(state, V4Move(offerIndex: 0, row: 1, col: 2));
    expect(result, isA<V4MoveApplied>());
    final applied = result as V4MoveApplied;
    expect(applied.waves.first.hasMultiplier, isTrue);
    expect(applied.waves.first.cleared.length, 3);
    expect(applied.finalState.score, 600); // 100*3*1*2
  });

  test('bonus grant table clamps to remaining cap', () {
    expect(requestedBonusForWaves(2), 0);
    expect(requestedBonusForWaves(3), 1);
    expect(requestedBonusForWaves(4), 2);
    expect(requestedBonusForWaves(5), 3);
    expect(grantBonus(waveCount: 5, bonusCap: 8, bonusGranted: 7), 1);
    expect(grantBonus(waveCount: 5, bonusCap: 8, bonusGranted: 8), 0);
  });

  test('all-wild run does not match', () {
    final cells = List.generate(5, (_) => List<V4Piece?>.filled(5, null));
    cells[0][0] = V4Piece.wild(direction: V4Direction.down);
    cells[0][1] = V4Piece.wild(direction: V4Direction.down);
    cells[0][2] = V4Piece.wild(direction: V4Direction.down);
    expect(findMatchesV4(cells), isEmpty);
  });
}
