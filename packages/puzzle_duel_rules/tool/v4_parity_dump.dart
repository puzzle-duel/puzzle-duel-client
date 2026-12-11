/// Dump canonical v4 parity transcripts for ENG fixtures (stdout JSONL).
library;

import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/core001_v4.dart';

void main(List<String> args) {
  final fixturesDir = Directory(
    args.isNotEmpty
        ? args.first
        : '${Directory.current.path}/../../docs/contracts/gameplay/v4/fixtures',
  );
  if (!fixturesDir.existsSync()) {
    stderr.writeln('fixtures dir missing: ${fixturesDir.path}');
    exit(2);
  }
  final files =
      fixturesDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    final raw = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
    final id = raw['id'] as String? ?? file.uri.pathSegments.last;
    final expectations = Map<String, Object?>.from(
      (raw['expectations'] as Map?) ?? const {},
    );
    final outcome = expectations['outcome'] as String? ?? 'applied';

    try {
      if (outcome == 'table') {
        final requested = <String, int>{};
        for (final entry
            in ((expectations['requestedByWaves'] as Map?) ?? {}).entries) {
          requested['${entry.key}'] = requestedBonusForWaves(
            int.parse('${entry.key}'),
          );
        }
        final grants = <Map<String, Object?>>[];
        for (final example
            in (expectations['grantExamples'] as List? ?? const [])) {
          final m = Map<String, Object?>.from(example as Map);
          grants.add({
            'waveCount': m['waveCount'],
            'bonusCap': m['bonusCap'],
            'bonusGranted': m['bonusGranted'],
            'grant': grantBonus(
              waveCount: m['waveCount'] as int,
              bonusCap: m['bonusCap'] as int,
              bonusGranted: m['bonusGranted'] as int,
            ),
          });
        }
        stdout.writeln(
          jsonEncode({
            'id': id,
            'runtime': 'dart',
            'outcome': 'table',
            'requestedByWaves': requested,
            'grantExamples': grants,
          }),
        );
        continue;
      }

      final initial = Map<String, Object?>.from(raw['initialState'] as Map);
      final state = parseV4GameState(initial, initial: true);

      if (outcome == 'static') {
        stdout.writeln(
          jsonEncode({
            'id': id,
            'runtime': 'dart',
            'outcome': 'static',
            'matchCount': findMatchesV4(state.cells).length,
            'stateHash': stateHashV4(state),
            'score': state.score,
          }),
        );
        continue;
      }

      final moves = (raw['moves'] as List? ?? const []);
      if (moves.isEmpty) {
        stdout.writeln(
          jsonEncode({
            'id': id,
            'runtime': 'dart',
            'outcome': 'error',
            'error': 'missing_moves',
          }),
        );
        continue;
      }
      final moveMap = Map<String, Object?>.from(moves.first as Map);
      final result = applyMoveV4(
        state,
        V4Move(
          offerIndex: moveMap['offerIndex'] as int,
          row: moveMap['row'] as int,
          col: moveMap['col'] as int,
        ),
      );

      if (result is V4MoveRejected) {
        stdout.writeln(
          jsonEncode({
            'id': id,
            'runtime': 'dart',
            'outcome': 'rejected',
            'rejection': result.code.name,
            'stateHash': stateHashV4(result.state),
            'score': result.state.score,
          }),
        );
        continue;
      }
      if (result is V4MoveUnsafe) {
        stdout.writeln(
          jsonEncode({
            'id': id,
            'runtime': 'dart',
            'outcome': 'unsafe',
            'reason': result.reason.name,
            'stateHash': stateHashV4(result.state),
            'score': result.state.score,
          }),
        );
        continue;
      }
      final applied = result as V4MoveApplied;
      stdout.writeln(
        jsonEncode({
          'id': id,
          'runtime': 'dart',
          'outcome': 'applied',
          'score': applied.finalState.score,
          'stateHash': stateHashV4(applied.finalState),
          'waveCount': applied.waves.length,
          'bonusGrantedThisMove': applied.bonusGrantedThisMove,
          'bonusGranted': applied.finalState.bonusGranted,
          'status': applied.finalState.status.wire,
          'terminalReason': applied.finalState.terminalReason?.wire,
          'waves': [
            for (final w in applied.waves)
              {
                'cleared': [
                  for (final c in w.cleared) {'row': c.row, 'column': c.column},
                ],
                'moved': [
                  for (final m in w.moved)
                    {
                      'from': {'row': m.from.row, 'column': m.from.column},
                      'to': {'row': m.to.row, 'column': m.to.column},
                    },
                ],
                'activations': [for (final a in w.activations) a.kind.wire],
                'hasMultiplier': w.hasMultiplier,
                'scoreDelta': w.scoreDelta,
              },
          ],
        }),
      );
    } catch (e) {
      stdout.writeln(
        jsonEncode({
          'id': id,
          'runtime': 'dart',
          'outcome': 'error',
          'error': e.toString(),
        }),
      );
    }
  }
}
