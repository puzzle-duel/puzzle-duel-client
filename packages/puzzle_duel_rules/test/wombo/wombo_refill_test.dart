import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  test('refill batch matches authoritative TypeScript and balanced bags', () {
    final a = womboRefillBatch(42, 1);
    expect(a.length, 96);
    expect(
      a.map((p) => p.toJson()),
      womboRefillBatch(42, 1).map((p) => p.toJson()),
    );
    expect(a.take(3).map((p) => p.toJson()), [
      {'shape': 'triangle', 'direction': 'left'},
      {'shape': 'diamond', 'direction': 'down'},
      {'shape': 'circle', 'direction': 'right'},
    ]);
    for (var index = 0; index < a.length; index += 3) {
      expect(a.sublist(index, index + 3).map((p) => p.shape).toSet().length, 3);
    }
  });

  test('exact TypeScript 125-move fixture remains playable beyond 99', () {
    final data = jsonDecode(
      File('test/wombo/long-refill-vector.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    var current = startRefillWomboCelestialPlay(data['seed'] as int);
    final start = startFinalPatternWomboCelestialPlay(
      data['seed'] as int,
      extendedBonus: true,
    );
    expect(
      current.play.board.cells
          .map((row) => row.map((p) => p?.toJson()).toList())
          .toList(),
      start.play.board.cells
          .map((row) => row.map((p) => p?.toJson()).toList())
          .toList(),
    );
    expect(
      current.play.board.futurePieces.map((p) => p.toJson()),
      start.play.board.futurePieces.map((p) => p.toJson()),
    );
    final moves = data['moves'] as List<dynamic>;
    for (var index = 0; index < moves.length; index++) {
      final m = moves[index] as Map<String, dynamic>;
      final tap = m['tap'] as Map<String, dynamic>;
      final result = applyWomboCelestialMove(
        current,
        Move(
          offerIndex: m['offerIndex'] as int,
          tap: Coordinate(row: tap['row'] as int, column: tap['column'] as int),
        ),
      );
      expect(
        result.result,
        isA<WomboPlayMoveApplied>(),
        reason: 'move ${index + 1}',
      );
      current = result.state;
      expect(
        current.play.board.offers.every((offer) => offer.isSelectable),
        isTrue,
      );
      expect(current.play.board.futurePieces.length, lessThanOrEqualTo(96));
      if (index == 95) expect(current.play.board.futurePieces.length, 0);
      if (index == 96) expect(current.play.board.futurePieces.length, 95);
      if (index == 98) expect(current.play.board.status, GameStatus.inProgress);
    }
    expect(current.play.board.turnsUsed, 125);
    expect(current.play.board.moveLimit, 206);
    expect(current.play.movesRemaining, 81);
    expect(current.play.board.score, 795030);
    expect(current.play.board.status, GameStatus.inProgress);
    expect(current.play.board.futurePieces.length, 67);
  });
}
