import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  final file = File('test/goldens/pzd79_final_ranked_receipts.json');
  final raw = file.readAsStringSync().trim();
  final fixture = jsonDecode(raw) as Map<String, dynamic>;

  test('backend-generated fixture identity is pinned', () {
    expect(
      sha256.convert(utf8.encode(raw)).toString(),
      '7589388c6acaa636d004a599597b1b52a856067e0e696cadc2ef7352f7f705fc',
    );
    expect(fixture['version'], 'pzd79.final.ranked-receipts.v2');
  });

  for (final item in fixture['cases'] as List) {
    final c = item as Map<String, dynamic>;
    final difficulty = c['difficulty'] as String;
    test('final ranked $difficulty complete public replay parity', () {
      final initial = c['initial'] as Map<String, dynamic>;
      var pre = parseCelestialRankedPublicBoard(initial);
      expect(
        () => parseSharedPatternCelestialRankedPublicBoard(initial),
        throwsFormatException,
      );
      final moves = c['moves'] as List;
      expect(moves.length, pre.board.moveLimit);
      expect(pre.board.blocked, isEmpty);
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
        final presentation = parseCelestialRankedPresentation(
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
        expect(presentation.snapshot.board.blocked, isEmpty);
        final matches = scanSharedPatternGroupsV2(
          presentation.snapshot.board.cells,
        );
        expect(matches.foundMatch, isFalse);
        expect(
          () => parseSharedPatternCelestialRankedPresentation(
            receipt,
            pre: pre,
            move: move,
            expectedAfterHash: after,
          ),
          throwsFormatException,
        );
        expect(
          () => parseCelestialRankedPresentation(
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
