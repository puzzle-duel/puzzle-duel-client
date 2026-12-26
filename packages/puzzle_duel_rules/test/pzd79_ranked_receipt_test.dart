import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  final file = File('test/goldens/pzd79_ranked_receipts.json');
  final raw = file.readAsStringSync().trim();
  final fixture = jsonDecode(raw) as Map<String, dynamic>;

  test('backend-generated fixture identity is pinned', () {
    expect(
      sha256.convert(utf8.encode(raw)).toString(),
      'f17caa3d2f37bf1e1ee56b9beb1a458b87a7aea9be5cbacbbb98767c1d1a523d',
    );
    expect(fixture['version'], 'pzd79.synthetic.ranked-receipts.v1');
  });

  for (final item in fixture['cases'] as List) {
    final c = item as Map<String, dynamic>;
    final difficulty = c['difficulty'] as String;
    test('shared ranked $difficulty complete public replay parity', () {
      final initial = c['initial'] as Map<String, dynamic>;
      var pre = parseSharedPatternCelestialRankedPublicBoard(initial);
      expect(
        () => parseCelestialRankedPublicBoard(initial),
        throwsFormatException,
      );
      final moves = c['moves'] as List;
      expect(moves.length, pre.board.moveLimit);
      var waves = 0;
      var rows = 0;
      for (final entry in moves) {
        final moveJson = entry['move'] as Map<String, dynamic>;
        final move = Move(
          offerIndex: moveJson['offerIndex'] as int,
          tap: parseCoordinate(moveJson['tap']),
        );
        final receipt = entry['receipt'] as Map<String, dynamic>;
        final after = receipt['afterHash'] as String;
        final presentation = parseSharedPatternCelestialRankedPresentation(
          receipt,
          pre: pre,
          move: move,
          expectedAfterHash: after,
        );
        expect(presentation.applied.scoreDelta, receipt['scoreDelta']);
        expect(presentation.applied.comboCount, receipt['comboCount']);
        expect(presentation.snapshot.board.turnsUsed, pre.board.turnsUsed + 1);
        expect(
          presentation.snapshot.board.score,
          pre.board.score + presentation.applied.scoreDelta,
        );
        expect(
          presentation.snapshot.cursor,
          pre.cursor + presentation.flowSteps.length,
        );
        expect(presentation.snapshot.preview, hasLength(4));
        final matches = scanSharedPatternGroups(
          presentation.snapshot.board.cells,
        );
        expect(matches.foundMatch, isFalse);
        expect(
          () => parseCelestialRankedPresentation(
            receipt,
            pre: pre,
            move: move,
            expectedAfterHash: after,
          ),
          throwsFormatException,
        );
        expect(
          () => parseSharedPatternCelestialRankedPresentation(
            {...receipt, 'scoreDelta': (receipt['scoreDelta'] as int) + 100},
            pre: pre,
            move: move,
            expectedAfterHash: after,
          ),
          throwsFormatException,
        );
        waves += presentation.applied.waves.length;
        rows += presentation.flowSteps.length;
        pre = presentation.snapshot;
      }
      expect(pre.board.status, GameStatus.ended);
      expect(pre.board.turnsUsed, pre.board.moveLimit);
      expect(waves, greaterThan(0));
      expect(rows, greaterThan(0));
      expect(pre.cursor, rows);
    });
  }
}
