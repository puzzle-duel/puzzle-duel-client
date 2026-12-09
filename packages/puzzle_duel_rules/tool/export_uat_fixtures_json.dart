import 'dart:convert';
import 'dart:io';
import 'package:puzzle_duel_rules/core001_v4.dart';

Map<String, dynamic>? pieceJson(V4Piece? p) {
  if (p == null) return null;
  return {
    'kind': p.kind.wire,
    if (p.shape != null) 'shape': p.shape!.wire,
    'direction': p.direction.wire,
    if (p.axis != null) 'axis': p.axis!.wire,
    if (p.factor != null) 'factor': p.factor,
  };
}

void main() {
  final outDir = Directory(
    '${Directory.current.path}/../../docs/contracts/gameplay/v4/fixtures',
  );
  // Also write to backend mirror path via stdout list
  for (final id in Gameplay2UatScenarioId.values) {
    if (id.isGenerated) continue;
    final state = buildGameplay2UatScenario(id)!;
    final exp = expectationFor(id)!;
    final applied = applyGameplay2UatDemoMove(id)!;
    final fixture = {
      'id': 'PZD64-UAT-${id.wire}',
      'rulesVersion': kCore001V4,
      'status': 'accepted',
      'description':
          'PZD-64 physical-UAT remediation: engine-verified ${id.label}',
      'initialState': {
        'rulesVersion': kCore001V4,
        'boardSize': state.boardSize,
        'moveLimit': state.baseMoveLimit,
        'baseMoveLimit': state.baseMoveLimit,
        'bonusCap': state.bonusCap,
        'bonusGranted': state.bonusGranted,
        'blocked': <Object>[],
        'cells': [
          for (final row in state.cells)
            [for (final c in row) pieceJson(c)],
        ],
        'offers': [
          for (final o in state.offers)
            if (o is V4OfferLive)
              {'kind': 'piece', 'piece': pieceJson(o.piece)}
            else
              {'kind': 'spent'},
        ],
        'futurePieces': <Object>[],
        'turnsUsed': 0,
        'score': 0,
        'status': 'in_progress',
        'terminalReason': null,
      },
      'moves': [
        {'offerIndex': exp.offerIndex, 'row': exp.tapRow, 'col': exp.tapCol},
      ],
      'expectations': {
        'outcome': 'applied',
        'finalScore': exp.expectedScore,
        'waveCount': exp.expectedWaves,
        'status': applied.finalState.status.wire,
        'terminalReason': applied.finalState.terminalReason?.wire,
        'bonusGranted': exp.expectedBonus,
        'waveScoreDeltas': [
          for (final w in applied.waves) w.scoreDelta,
        ],
        'landing': {
          'row': exp.landingRow,
          'column': exp.landingCol,
        },
        'clearedPerWave': [
          for (final wave in exp.clearedPerWave)
            [
              for (final c in wave) {'row': c.$1, 'column': c.$2},
            ],
        ],
      },
    };
    final name = 'PZD64-UAT-${id.wire}.json';
    final path = '${outDir.path}/$name';
    File(path).writeAsStringSync(
      const JsonEncoder.withIndent('  ').convert(fixture),
    );
    stdout.writeln('wrote $path');
  }
}
