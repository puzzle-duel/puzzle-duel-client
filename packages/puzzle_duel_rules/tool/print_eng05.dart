import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/core001_v4.dart';

void main() {
  final root = Directory.current.path.contains('packages/puzzle_duel_rules')
      ? '../..'
      : '.';
  final f =
      jsonDecode(
            File(
              '$root/docs/contracts/gameplay/v4/fixtures/ENG-05-bomb-center-3x3.json',
            ).readAsStringSync(),
          )
          as Map;
  final state = parseV4GameState(
    Map<String, Object?>.from(f['initialState'] as Map),
    initial: true,
  );
  final m = (f['moves'] as List).first as Map;
  final r =
      applyMoveV4(
            state,
            V4Move(
              offerIndex: m['offerIndex'] as int,
              row: m['row'] as int,
              col: m['col'] as int,
            ),
          )
          as V4MoveApplied;
  stdout.writeln(
    'score=${r.finalState.score} cleared=${r.waves.first.cleared.length}',
  );
  stdout.writeln('cells=${r.waves.first.cleared}');
}
