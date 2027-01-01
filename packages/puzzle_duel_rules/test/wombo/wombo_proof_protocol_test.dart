import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  test('actual backend v6 natural terminal canonical chunk digest parity', () {
    final fixture = jsonDecode(
      File('test/wombo/natural-terminal-digest-vector.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final moves = [
      for (final item in fixture['moves'] as List<dynamic>)
        Move(
          offerIndex: item['offerIndex'] as int,
          tap: Coordinate(
            row: item['tap']['row'] as int,
            column: item['tap']['column'] as int,
          ),
        ),
    ];
    final seed = fixture['seed'] as int;
    var cursor = WomboProofCursor.start(seed);
    expect(cursor.digest, fixture['root']);
    for (final expected in fixture['chunks'] as List<dynamic>) {
      final chunk = WomboProofChunk.fromTerminal(
        completionId: 'wombo-proof-natural',
        seed: seed,
        moves: moves,
        score: fixture['score'] as int,
        bonusMoves: fixture['bonus'] as int,
        cursor: cursor,
      );
      expect(chunk.body['sequence'], expected['sequence']);
      expect(chunk.body['previousDigest'], expected['previousDigest']);
      expect(chunk.body['startTurn'], expected['startTurn']);
      expect(chunk.body['final'], expected['final']);
      expect(chunk.body.containsKey('claimedScore'), expected['final']);
      expect(chunk.body.containsKey('claimedBonusMoves'), expected['final']);
      expect(chunk.next.digest, expected['digest']);
      cursor = WomboProofCursor.parse(chunk.next.toJson());
    }
    expect(cursor.turn, moves.length);
    expect(cursor.sequence, 2);
    expect(
      () => WomboProofChunk.fromTerminal(
        completionId: 'wombo-proof-natural',
        seed: seed,
        moves: moves,
        score: fixture['score'] as int,
        bonusMoves: fixture['bonus'] as int,
        cursor: cursor,
      ),
      throwsFormatException,
    );
  });
}
