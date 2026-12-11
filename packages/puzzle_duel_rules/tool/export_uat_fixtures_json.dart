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

List<List<Map<String, dynamic>?>> cellsJson(List<List<V4Piece?>> cells) => [
  for (final row in cells) [for (final c in row) pieceJson(c)],
];

String cellsHash(List<List<V4Piece?>> cells) {
  final canonical = canonicalJsonV4(cellsJson(cells));
  return sha256HexOfUtf8V4(canonical);
}

void main() {
  final clientRoot = Directory.current.uri.resolve('../../').toFilePath();
  final clientOut = Directory(
    '${clientRoot}docs/contracts/gameplay/v4/fixtures',
  );
  final backendOut = Directory(
    '/Users/gokhanaydin/Desktop/workspace/puzzle-duel-backend/.worktrees/feature-PZD-64-gameplay-2/docs/contracts/gameplay/v4/fixtures',
  );

  for (final id in Gameplay2UatScenarioId.values) {
    if (id.isGenerated) continue;
    final state = buildGameplay2UatScenario(id)!;
    final exp = expectationFor(id)!;
    final applied = applyGameplay2UatDemoMove(id)!;
    assert(findMatchesV4(state.cells).isEmpty);

    final frames = buildGameplay2PresentationFrames(
      applied: applied,
      resolutionId: 1,
      offerIndex: exp.offerIndex,
    );

    Gameplay2BoardFrame? frameOf(Gameplay2FrameKind kind, {int? wave}) {
      for (final f in frames) {
        if (f.kind == kind && f.wave == wave) return f;
      }
      return null;
    }

    final waveTraces = <Map<String, dynamic>>[];
    for (final w in applied.waves) {
      final before = frameOf(Gameplay2FrameKind.waveBeforeClear, wave: w.wave)!;
      final afterClear = frameOf(
        Gameplay2FrameKind.waveAfterClear,
        wave: w.wave,
      )!;
      final afterShift = frameOf(
        Gameplay2FrameKind.waveAfterShift,
        wave: w.wave,
      );
      waveTraces.add({
        'wave': w.wave,
        'scoreDelta': w.scoreDelta,
        'hasMultiplier': w.hasMultiplier,
        'activations': [
          for (final a in w.activations)
            {
              'kind': a.kind.wire,
              'at': {'row': a.at.row, 'column': a.at.column},
              'targets': [
                for (final t in a.targets) {'row': t.row, 'column': t.column},
              ],
            },
        ],
        'cleared': [
          for (final c in w.cleared) {'row': c.row, 'column': c.column},
        ],
        'moved': [
          for (final m in w.moved)
            {
              'from': {'row': m.from.row, 'column': m.from.column},
              'to': {'row': m.to.row, 'column': m.to.column},
              'piece': pieceJson(m.piece),
            },
        ],
        'boardBeforeClear': cellsJson(before.cells),
        'boardBeforeClearHash': cellsHash(before.cells),
        'boardAfterClear': cellsJson(afterClear.cells),
        'boardAfterClearHash': cellsHash(afterClear.cells),
        if (afterShift != null) ...{
          'boardAfterShift': cellsJson(afterShift.cells),
          'boardAfterShiftHash': cellsHash(afterShift.cells),
        },
      });
    }

    final afterPlace = frameOf(Gameplay2FrameKind.afterPlacement)!;
    final fixture = {
      'id': 'PZD64-UAT-${id.wire}',
      'rulesVersion': kCore001V4,
      'status': 'accepted',
      'description':
          'PZD-64 physical-UAT remediation: engine-verified ${id.label} with intermediate boards',
      'initialState': {
        'rulesVersion': kCore001V4,
        'boardSize': state.boardSize,
        'moveLimit': state.baseMoveLimit,
        'baseMoveLimit': state.baseMoveLimit,
        'bonusCap': state.bonusCap,
        'bonusGranted': state.bonusGranted,
        'blocked': <Object>[],
        'cells': cellsJson(state.cells),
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
      'initialBoardHash': cellsHash(state.cells),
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
        'waveScoreDeltas': [for (final w in applied.waves) w.scoreDelta],
        'landing': {'row': exp.landingRow, 'column': exp.landingCol},
        'clearedPerWave': [
          for (final wave in exp.clearedPerWave)
            [
              for (final c in wave) {'row': c.$1, 'column': c.$2},
            ],
        ],
        'movedPerWave': [
          for (final wave in exp.movedPerWave)
            [
              for (final m in wave)
                {
                  'from': {'row': m.$1.$1, 'column': m.$1.$2},
                  'to': {'row': m.$2.$1, 'column': m.$2.$2},
                },
            ],
        ],
        'boardAfterPlacement': cellsJson(afterPlace.cells),
        'boardAfterPlacementHash': cellsHash(afterPlace.cells),
        'waves': waveTraces,
        'finalBoard': cellsJson(applied.finalState.cells),
        'finalBoardHash': cellsHash(applied.finalState.cells),
        'finalStateHashV4': stateHashV4(applied.finalState),
      },
    };

    for (final dir in [clientOut, if (backendOut.existsSync()) backendOut]) {
      dir.createSync(recursive: true);
      final path = '${dir.path}/PZD64-UAT-${id.wire}.json';
      File(
        path,
      ).writeAsStringSync(const JsonEncoder.withIndent('  ').convert(fixture));
      stdout.writeln('wrote $path');
    }
  }
}
