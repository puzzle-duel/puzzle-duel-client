import 'package:puzzle_duel_rules/core001_v4.dart';
import 'package:puzzle_duel_rules/src/core001_v4/uat_scenarios.dart';

String coord((int, int) c) => '(${c.$1},${c.$2})';

void main() {
  var failures = 0;
  for (final id in Gameplay2UatScenarioId.values) {
    if (id.isGenerated) continue;
    final state = buildGameplay2UatScenario(id)!;
    final exp = expectationFor(id)!;
    assert(findMatchesV4(state.cells).isEmpty, '${id.wire} initial match');
    final res = applyMoveV4(
      state,
      V4Move(offerIndex: exp.offerIndex, row: exp.tapRow, col: exp.tapCol),
    );
    if (res is! V4MoveApplied) {
      print('FAIL ${id.wire}: $res');
      failures++;
      continue;
    }
    final problems = <String>[];
    if (res.landing.row != exp.landingRow || res.landing.column != exp.landingCol) {
      problems.add('landing ${res.landing} != (${exp.landingRow},${exp.landingCol})');
    }
    if (res.waves.length != exp.expectedWaves) {
      problems.add('waves ${res.waves.length} != ${exp.expectedWaves}');
    }
    if (res.finalState.score != exp.expectedScore) {
      problems.add('score ${res.finalState.score} != ${exp.expectedScore}');
    }
    if (res.bonusGrantedThisMove != exp.expectedBonus) {
      problems.add('bonus ${res.bonusGrantedThisMove} != ${exp.expectedBonus}');
    }
    for (var i = 0; i < res.waves.length; i++) {
      final w = res.waves[i];
      final gotClear = w.cleared.map((c) => (c.row, c.column)).toList();
      final wantClear = exp.clearedPerWave[i];
      if (gotClear.toString() != wantClear.toString()) {
        problems.add('W${w.wave} clear $gotClear != $wantClear');
      }
      final gotMoved = w.moved
          .map((m) => ((m.from.row, m.from.column), (m.to.row, m.to.column)))
          .toList();
      final wantMoved = exp.movedPerWave[i];
      if (gotMoved.toString() != wantMoved.toString()) {
        problems.add('W${w.wave} moved $gotMoved != $wantMoved');
      }
      final gotActs = w.activations.map((a) => a.kind).toList();
      final wantActs = exp.activationKindsPerWave[i];
      if (gotActs.toString() != wantActs.toString()) {
        problems.add('W${w.wave} acts $gotActs != $wantActs');
      }
    }
    if (problems.isEmpty) {
      print('OK ${id.wire}');
    } else {
      failures++;
      print('FAIL ${id.wire}:');
      for (final p in problems) print('  $p');
    }
  }
  print(failures == 0 ? 'ALL PASS' : 'FAILURES=$failures');
}
