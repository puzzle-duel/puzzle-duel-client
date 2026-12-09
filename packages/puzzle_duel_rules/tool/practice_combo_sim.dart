// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Phase 1B remediation sim — candidates A/B/C/D + setup-aware policy.
///
///   dart run tool/practice_combo_sim.dart \
///     --candidates=A,B,C,D --initial=200 --games=40 \
///     --out=../../docs/engine/evidence
void main(List<String> args) {
  final opts = _Opts.parse(args);
  final outDir = Directory(opts.out)..createSync(recursive: true);
  final report = <String, Object?>{
    'generatedAt': DateTime.now().toUtc().toIso8601String(),
    'seedCohortStart': opts.seedStart,
    'initialSamplesPerDifficulty': opts.initialN,
    'gamesPerDifficultyPerPolicy': opts.gamesN,
    'candidates': <String, Object?>{},
    'notes':
        'A=legacy gen-001.v1; B=fixed practice-combo.v1; '
        'C=adaptive.v1; D=adaptive-dense.v1. '
        'skilledCombo=immediate; setupAware=bounded 1-ply setup without hidden supply.',
  };

  for (final id in opts.candidates) {
    stdout.writeln('=== candidate $id ===');
    (report['candidates'] as Map<String, Object?>)[id] = _runCandidate(
      id: id,
      opts: opts,
    );
  }

  final path = File('${outDir.path}/${opts.outName}');
  path.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
  stdout.writeln('Wrote ${path.path}');
}

Map<String, Object?> _runCandidate({
  required String id,
  required _Opts opts,
}) {
  final byDiff = <String, Object?>{};
  for (final difficulty in DifficultyProfile.values) {
    stdout.writeln('[$id] ${difficulty.wire} initial…');
    final initial = _measureInitial(
      difficulty: difficulty,
      n: opts.initialN,
      seedStart: opts.seedStart,
      id: id,
    );
    stdout.writeln('[$id] ${difficulty.wire} games…');
    final games = <String, Object?>{};
    for (final policy in _Policy.values) {
      games[policy.name] = _measureGames(
        difficulty: difficulty,
        n: opts.gamesN,
        seedStart: opts.seedStart + 1_000_000,
        policy: policy,
        id: id,
      );
    }
    byDiff[difficulty.wire] = {'initial': initial, 'games': games};
  }
  return byDiff;
}

({GameState? state, int? seed}) _generate(String id, DifficultyProfile d, int seed) {
  switch (id) {
    case 'A':
      final r = generateChallenge(ChallengeGenerationConfig.profile(d), seed);
      return (state: r is GeneratedChallenge ? r.state : null, seed: seed);
    case 'B':
      final r = generatePracticeComboChallenge(difficulty: d, seed: seed);
      return (state: r is PracticeComboChallenge ? r.state : null, seed: seed);
    case 'C':
      final r = generatePracticeAdaptiveChallenge(
        difficulty: d,
        seed: seed,
        variant: PracticeAdaptiveVariant.standard,
      );
      return (
        state: r is PracticeAdaptiveChallenge ? r.state : null,
        seed: seed,
      );
    case 'D':
      final r = generatePracticeAdaptiveChallenge(
        difficulty: d,
        seed: seed,
        variant: PracticeAdaptiveVariant.denseSetup,
      );
      return (
        state: r is PracticeAdaptiveChallenge ? r.state : null,
        seed: seed,
      );
    default:
      throw ArgumentError('unknown candidate $id');
  }
}

Map<String, Object?> _measureInitial({
  required DifficultyProfile difficulty,
  required int n,
  required int seedStart,
  required String id,
}) {
  var generated = 0;
  var failed = 0;
  final genLat = <int>[];
  var withLegal = 0;
  var legalSum = 0;
  var withClear = 0;
  var c2 = 0, c3 = 0, c4 = 0, c5 = 0;
  var w2 = 0, w3 = 0;

  for (var i = 0; i < n; i++) {
    final seed = seedStart + i;
    final sw = Stopwatch()..start();
    final gen = _generate(id, difficulty, seed);
    sw.stop();
    genLat.add(sw.elapsedMicroseconds);
    final state = gen.state;
    if (state == null) {
      failed++;
      continue;
    }
    generated++;
    final probe = _probe(state, id, seed);
    legalSum += probe.legal;
    if (probe.legal > 0) withLegal++;
    if (probe.maxCombo >= 1) withClear++;
    if (probe.maxCombo >= 2) c2++;
    if (probe.maxCombo >= 3) c3++;
    if (probe.maxCombo >= 4) c4++;
    if (probe.maxCombo >= 5) c5++;
    if (probe.maxCascade >= 2) w2++;
    if (probe.maxCascade >= 3) w3++;
  }

  return {
    'sampleCount': n,
    'generated': generated,
    'generationFailures': failed,
    'pctWithLegalMove': _pct(withLegal, generated),
    'avgLegalMoves': generated == 0 ? 0 : legalSum / generated,
    'pctWithClearMove': _pct(withClear, generated),
    'pctCombo2plus_group': _pct(c2, generated),
    'pctCombo3plus_group': _pct(c3, generated),
    'pctCombo4plus_group': _pct(c4, generated),
    'pctCombo5plus_group': _pct(c5, generated),
    'pctCascade2plus_wave': _pct(w2, generated),
    'pctCascade3plus_wave': _pct(w3, generated),
    'generationLatencyUs': _latency(genLat),
  };
}

Map<String, Object?> _measureGames({
  required DifficultyProfile difficulty,
  required int n,
  required int seedStart,
  required _Policy policy,
  required String id,
}) {
  var played = 0;
  var failed = 0;
  var emptyLegalWhileInProgress = 0;
  var terminalMoveLimit = 0;
  var terminalBoardFull = 0;
  var terminalUnknownEnded = 0;
  final scores = <int>[];
  final lengths = <int>[];
  final maxCombos = <int>[];
  final droughts = <int>[];
  final gaps = <int>[];
  var gamesWith2 = 0, gamesWith3 = 0, gamesWith4 = 0, gamesWith5 = 0;

  var pos = 0;
  var earlyPos = 0, midPos = 0, latePos = 0;
  var early2 = 0, mid2 = 0, late2 = 0;
  var early3 = 0, mid3 = 0, late3 = 0;
  var visClear = 0, vis2 = 0, vis3 = 0, vis4 = 0, vis5 = 0;
  var wave2 = 0, wave3 = 0;
  final realized = <int, int>{};
  final replLat = <int>[];
  var replFallback = 0;
  var replReject = 0;
  var replN = 0;

  for (var i = 0; i < n; i++) {
    final seed = seedStart + i;
    final gen = _generate(id, difficulty, seed);
    final state0 = gen.state;
    if (state0 == null) {
      failed++;
      continue;
    }
    played++;
    var state = state0;
    final moveRng = Pcg32()..seed32((seed ^ policy.salt) & 0xFFFFFFFF);
    var maxCombo = 0;
    var turnsSinceCombo = 0;
    var maxDrought = 0;
    var saw2 = false, saw3 = false, saw4 = false, saw5 = false;
    final limit = state.moveLimit;

    while (state.status == GameStatus.inProgress) {
      pos++;
      final progress = state.turnsUsed / math.max(1, limit);
      final phase = progress < 1 / 3
          ? 0
          : progress < 2 / 3
              ? 1
              : 2;
      if (phase == 0) earlyPos++;
      if (phase == 1) midPos++;
      if (phase == 2) latePos++;

      final legal = _legalMoves(state, id, seed);
      if (legal.isEmpty) {
        emptyLegalWhileInProgress++;
        break;
      }
      final probe = _probeFromLegal(legal);
      if (probe.maxCombo >= 1) visClear++;
      if (probe.maxCombo >= 2) {
        vis2++;
        if (phase == 0) early2++;
        if (phase == 1) mid2++;
        if (phase == 2) late2++;
      }
      if (probe.maxCombo >= 3) {
        vis3++;
        if (phase == 0) early3++;
        if (phase == 1) mid3++;
        if (phase == 2) late3++;
      }
      if (probe.maxCombo >= 4) vis4++;
      if (probe.maxCombo >= 5) vis5++;
      if (probe.maxCascade >= 2) wave2++;
      if (probe.maxCascade >= 3) wave3++;

      final choice = policy.pick(legal, moveRng, state);
      PracticeAdaptiveReplenishStats? stats;
      final move = Move(
        offerIndex: choice.offerIndex,
        tap: Coordinate(row: choice.row, column: choice.col),
      );
      final MoveResult result;
      if (id == 'C' || id == 'D') {
        result = applyPracticeAdaptiveMove(
          state,
          move,
          sessionSeed: seed,
          variant: id == 'D'
              ? PracticeAdaptiveVariant.denseSetup
              : PracticeAdaptiveVariant.standard,
          onReplenishStats: (s) => stats = s,
        );
      } else {
        result = choice.applied;
      }
      if (result is! MoveApplied) break;
      if (stats != null) {
        replN++;
        replLat.add(stats!.latencyUs);
        if (stats!.fellBackToUniform) replFallback++;
        replReject += stats!.rejectedZeroLegal;
      }

      final applied = result;
      maxCombo = math.max(maxCombo, applied.comboCount);
      realized[applied.comboCount] = (realized[applied.comboCount] ?? 0) + 1;
      if (applied.comboCount >= 2) {
        saw2 = true;
        gaps.add(turnsSinceCombo);
        turnsSinceCombo = 0;
      } else {
        turnsSinceCombo++;
        maxDrought = math.max(maxDrought, turnsSinceCombo);
      }
      if (applied.comboCount >= 3) saw3 = true;
      if (applied.comboCount >= 4) saw4 = true;
      if (applied.comboCount >= 5) saw5 = true;
      state = applied.finalState;
    }

    if (saw2) gamesWith2++;
    if (saw3) gamesWith3++;
    if (saw4) gamesWith4++;
    if (saw5) gamesWith5++;
    scores.add(state.score);
    lengths.add(state.turnsUsed);
    maxCombos.add(maxCombo);
    droughts.add(maxDrought);

    if (state.status == GameStatus.ended) {
      if (state.turnsUsed >= state.moveLimit) {
        terminalMoveLimit++;
      } else if (_emptyPlayableCount(state) == 0) {
        terminalBoardFull++;
      } else {
        terminalUnknownEnded++;
      }
    }
  }

  return {
    'sampleCount': n,
    'played': played,
    'generationFailures': failed,
    'emptyLegalWhileInProgress': emptyLegalWhileInProgress,
    'terminalMoveLimit': terminalMoveLimit,
    'terminalBoardFull': terminalBoardFull,
    'terminalOtherEnded': terminalUnknownEnded,
    'visitedPositions': pos,
    'pctVisitedWithClear': _pct(visClear, pos),
    'pctVisitedCombo2plus_group': _pct(vis2, pos),
    'pctVisitedCombo3plus_group': _pct(vis3, pos),
    'pctVisitedCombo4plus_group': _pct(vis4, pos),
    'pctVisitedCombo5plus_group': _pct(vis5, pos),
    'pctVisitedCascade2plus_wave': _pct(wave2, pos),
    'pctVisitedCascade3plus_wave': _pct(wave3, pos),
    'phase': {
      'early': {
        'positions': earlyPos,
        'pctCombo2plus': _pct(early2, earlyPos),
        'pctCombo3plus': _pct(early3, earlyPos),
      },
      'middle': {
        'positions': midPos,
        'pctCombo2plus': _pct(mid2, midPos),
        'pctCombo3plus': _pct(mid3, midPos),
      },
      'late': {
        'positions': latePos,
        'pctCombo2plus': _pct(late2, latePos),
        'pctCombo3plus': _pct(late3, latePos),
      },
    },
    'pctGamesWithCombo2plus': _pct(gamesWith2, played),
    'pctGamesWithCombo3plus': _pct(gamesWith3, played),
    'pctGamesWithCombo4plus': _pct(gamesWith4, played),
    'pctGamesWithCombo5plus': _pct(gamesWith5, played),
    'score': _dist(scores),
    'gameLengthTurns': _dist(lengths),
    'maxComboPerGame': _dist(maxCombos),
    'maxComboDroughtTurns': _dist(droughts),
    'turnsBetweenCombo2plus': _dist(gaps),
    'realizedComboHistogram': {
      for (final e in realized.entries) '${e.key}': e.value,
    },
    'replenishLatencyUs': _latency(replLat),
    'replenishFallbackRate': _pct(replFallback, math.max(1, replN)),
    'replenishRejectSum': replReject,
  };
}

({int legal, int maxCombo, int maxCascade}) _probe(
  GameState state,
  String id,
  int seed,
) {
  return _probeFromLegal(_legalMoves(state, id, seed));
}

({int legal, int maxCombo, int maxCascade}) _probeFromLegal(List<_Legal> moves) {
  var maxCombo = 0;
  var maxCascade = 0;
  for (final m in moves) {
    maxCombo = math.max(maxCombo, m.applied.comboCount);
    maxCascade = math.max(maxCascade, m.applied.cascadeDepth);
  }
  return (legal: moves.length, maxCombo: maxCombo, maxCascade: maxCascade);
}

List<_Legal> _legalMoves(GameState state, String id, int sessionSeed) {
  // Opportunity probes use plain applyMove on visible offers only. Adaptive
  // replenishment runs solely on the committed turn via _applyCommit.
  final out = <_Legal>[];
  for (var o = 0; o < state.offers.length; o++) {
    if (!state.offers[o].isSelectable) continue;
    for (var r = 0; r < state.boardSize; r++) {
      for (var c = 0; c < state.boardSize; c++) {
        if (state.blocked.any((b) => b.row == r && b.column == c)) continue;
        if (state.cells[r][c] != null) continue;
        final result = applyMove(
          state,
          Move(offerIndex: o, tap: Coordinate(row: r, column: c)),
        );
        if (result is MoveApplied) {
          out.add(_Legal(offerIndex: o, row: r, col: c, applied: result));
        }
      }
    }
  }
  out.sort((a, b) {
    final byO = a.offerIndex.compareTo(b.offerIndex);
    if (byO != 0) return byO;
    final byR = a.row.compareTo(b.row);
    if (byR != 0) return byR;
    return a.col.compareTo(b.col);
  });
  return out;
}

int _emptyPlayableCount(GameState state) {
  var n = 0;
  final blocked = {
    for (final b in state.blocked) '${b.row},${b.column}',
  };
  for (var r = 0; r < state.boardSize; r++) {
    for (var c = 0; c < state.boardSize; c++) {
      if (blocked.contains('$r,$c')) continue;
      if (state.cells[r][c] == null) n++;
    }
  }
  return n;
}

enum _Policy {
  randomLegal(0x52414E44),
  greedyScore(0x47524545),
  skilledCombo(0x534B494C),
  setupAware(0x53455455);

  const _Policy(this.salt);
  final int salt;

  _Legal pick(List<_Legal> legal, Pcg32 rng, GameState state) {
    switch (this) {
      case _Policy.randomLegal:
        return legal[rng.randBound(legal.length)];
      case _Policy.greedyScore:
        return _best(legal, (m) => m.applied.scoreDelta);
      case _Policy.skilledCombo:
        return _best(
          legal,
          (m) => m.applied.comboCount * 100000 + m.applied.scoreDelta,
        );
      case _Policy.setupAware:
        return _best(legal, (m) {
          final immediate =
              m.applied.comboCount * 100000 + m.applied.scoreDelta;
          if (m.applied.comboCount >= 2) return immediate + 500000;
          // Prefer moves that leave more length-2 setup without hidden supply.
          final setup = _pairDensity(m.applied.finalState) * 50 +
              _emptyPlayableCount(m.applied.finalState);
          return immediate + setup;
        });
    }
  }

  _Legal _best(List<_Legal> legal, int Function(_Legal) score) {
    var best = legal.first;
    var bestScore = score(best);
    for (final m in legal.skip(1)) {
      final s = score(m);
      if (s > bestScore || (s == bestScore && m._key < best._key)) {
        best = m;
        bestScore = s;
      }
    }
    return best;
  }
}

int _pairDensity(GameState state) {
  final cells = state.cells;
  final size = state.boardSize;
  var n = 0;
  for (var r = 0; r < size; r++) {
    for (var c = 0; c < size - 1; c++) {
      final a = cells[r][c];
      final b = cells[r][c + 1];
      if (a != null && b != null && a.shape == b.shape) n++;
    }
  }
  for (var c = 0; c < size; c++) {
    for (var r = 0; r < size - 1; r++) {
      final a = cells[r][c];
      final b = cells[r + 1][c];
      if (a != null && b != null && a.shape == b.shape) n++;
    }
  }
  return n;
}

final class _Legal {
  _Legal({
    required this.offerIndex,
    required this.row,
    required this.col,
    required this.applied,
  });
  final int offerIndex;
  final int row;
  final int col;
  final MoveApplied applied;
  int get _key => offerIndex * 1000000 + row * 1000 + col;
}

Map<String, Object?> _dist(List<int> values) {
  if (values.isEmpty) {
    return {'n': 0, 'avg': 0, 'p50': 0, 'p95': 0, 'p99': 0, 'max': 0};
  }
  final sorted = [...values]..sort();
  final sum = sorted.fold<int>(0, (a, b) => a + b);
  return {
    'n': sorted.length,
    'avg': sum / sorted.length,
    'p50': _pctile(sorted, 0.5),
    'p95': _pctile(sorted, 0.95),
    'p99': _pctile(sorted, 0.99),
    'max': sorted.last,
  };
}

Map<String, Object?> _latency(List<int> samples) {
  if (samples.isEmpty) return {'n': 0, 'p50': 0, 'p95': 0, 'p99': 0};
  final sorted = [...samples]..sort();
  return {
    'n': sorted.length,
    'p50': _pctile(sorted, 0.5),
    'p95': _pctile(sorted, 0.95),
    'p99': _pctile(sorted, 0.99),
  };
}

int _pctile(List<int> sorted, double p) {
  if (sorted.isEmpty) return 0;
  final idx = ((sorted.length - 1) * p).round().clamp(0, sorted.length - 1);
  return sorted[idx];
}

double _pct(int num, int den) => den == 0 ? 0 : 100.0 * num / den;

final class _Opts {
  _Opts({
    required this.candidates,
    required this.initialN,
    required this.gamesN,
    required this.seedStart,
    required this.out,
    required this.outName,
  });

  final List<String> candidates;
  final int initialN;
  final int gamesN;
  final int seedStart;
  final String out;
  final String outName;

  factory _Opts.parse(List<String> args) {
    var candidates = ['A', 'B', 'C', 'D'];
    var initialN = 100;
    var gamesN = 25;
    var seedStart = 0;
    var out = '../../docs/engine/evidence';
    var outName = 'PZD-64-PHASE-1B-ADAPTIVE-SIM.json';
    for (final arg in args) {
      if (arg.startsWith('--candidates=')) {
        candidates = arg.substring(13).split(',').map((s) => s.trim()).toList();
      }
      if (arg.startsWith('--initial=')) initialN = int.parse(arg.substring(10));
      if (arg.startsWith('--games=')) gamesN = int.parse(arg.substring(8));
      if (arg.startsWith('--seedStart=')) {
        seedStart = int.parse(arg.substring(12));
      }
      if (arg.startsWith('--out=')) out = arg.substring(6);
      if (arg.startsWith('--outName=')) outName = arg.substring(10);
    }
    return _Opts(
      candidates: candidates,
      initialN: initialN,
      gamesN: gamesN,
      seedStart: seedStart,
      out: out,
      outName: outName,
    );
  }
}
