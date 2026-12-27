import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

String _digest(Object? value) => sha256HexOfUtf8(canonicalJsonV3(value));

String _stateDigest(WomboCelestialState state) {
  final play = state.play;
  final queue = <List<Object?>>[];
  for (final row in state.queue) {
    queue.add([for (final piece in row) piece?.toJson()]);
  }
  return _digest({
    'board': play.board.toJson(),
    'generatorId': play.board.config.generatorId,
    'seed': play.seed,
    'profileId': play.profile.id,
    'bonusMovesGranted': play.bonusMovesGranted,
    'bestWaveCount': play.bestWaveCount,
    'queue': queue,
    'nextRowIndex': state.nextRowIndex,
  });
}

String _traceDigest(WomboCelestialMove result, WomboPlayMoveApplied applied) {
  final rows = <Map<String, Object?>>[];
  for (final step in result.flowSteps) {
    final board = <List<Object?>>[];
    final queue = <List<Object?>>[];
    for (final row in step.after.board) {
      board.add([for (final cell in row) cell.toJson()]);
    }
    for (final row in step.after.queue) {
      queue.add([for (final cell in row) cell.toJson()]);
    }
    rows.add({
      'entered': [for (final cell in step.entered) cell.toJson()],
      'exited': [for (final cell in step.exited) cell.toJson()],
      'board': board,
      'queue': queue,
      'nextRowIndex': step.after.nextRowIndex,
    });
  }
  return _digest({
    'landing': applied.core.landing.toJson(),
    'turnsUsed': applied.core.turnsUsed,
    'scoreDelta': applied.core.scoreDelta,
    'bonusMovesAwarded': applied.bonusMovesAwarded,
    'preFlowWaves': result.beforeFlow!.waves.length,
    'waves': [for (final wave in applied.core.waves) wave.toJson()],
    'rows': rows,
  });
}

void main() {
  final file = File('test/goldens/pzd79-final-wombo-celestial.json');
  final fixture = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  for (final item in fixture['cases'] as List) {
    final c = item as Map<String, dynamic>;
    final seed = c['seed'] as int;
    test('final Wombo seed $seed generator and full trace parity', () {
      var state = startFinalPatternWomboCelestialPlay(seed);
      expect(state.play.board.config.rulesetId, kWomboFinalRulesetId);
      expect(state.play.board.blocked, isEmpty);
      expect(_stateDigest(state), c['initialDigest'], reason: 'initial');
      for (final item in c['moves'] as List) {
        final expected = item as Map<String, dynamic>;
        final rawMove = expected['move'] as Map<String, dynamic>;
        final move = Move(
          offerIndex: rawMove['offerIndex'] as int,
          tap: parseCoordinate(rawMove['tap']),
        );
        final result = applyWomboCelestialMove(state, move);
        expect(result.result, isA<WomboPlayMoveApplied>());
        final applied = result.result as WomboPlayMoveApplied;
        final turn = applied.core.turnsUsed;
        expect(applied.core.scoreDelta, expected['scoreDelta']);
        expect(applied.core.waveCount, expected['waves']);
        expect(result.flowSteps.length, expected['rows']);
        expect(applied.bonusMovesAwarded, expected['bonus']);
        expect(
          _traceDigest(result, applied),
          expected['traceDigest'],
          reason: 'trace turn $turn',
        );
        expect(
          _stateDigest(result.state),
          expected['stateDigest'],
          reason: 'state turn $turn',
        );
        state = result.state;
        expect(state.play.board.blocked, isEmpty);
        expect(
          scanSharedPatternGroupsV2(state.play.board.cells).foundMatch,
          false,
        );
      }
      expect(state.play.board.status.wire, c['status']);
      expect(state.play.board.score, c['finalScore']);
      expect(state.play.board.moveLimit, c['finalLimit']);
      expect(state.play.bonusMovesGranted, c['totalBonus']);
      expect(state.queue, hasLength(4));
    });
  }
}
