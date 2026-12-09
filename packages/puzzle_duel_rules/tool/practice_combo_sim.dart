// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Deterministic Practice combo opportunity / realized-combo simulation.
///
/// Usage:
///   dart run tool/practice_combo_sim.dart \
///     --mode=baseline|candidate|both \
///     --initial=10000 --games=1000 --out=../../docs/engine/evidence
void main(List<String> args) {
  final opts = _Opts.parse(args);
  final outDir = Directory(opts.out);
  outDir.createSync(recursive: true);

  final report = <String, Object?>{
    'generatedAt': DateTime.now().toUtc().toIso8601String(),
    'seedCohortStart': opts.seedStart,
    'initialSamplesPerDifficulty': opts.initialN,
    'gamesPerDifficultyPerPolicy': opts.gamesN,
    'modes': <String, Object?>{},
  };

  if (opts.mode == 'baseline' || opts.mode == 'both') {
    report['modes'] = {
      ...(report['modes'] as Map<String, Object?>),
      'baseline_gen001_v1': _runMode(
        label: 'baseline_gen001_v1',
        opts: opts,
        generate: (difficulty, seed) {
          final result = generateChallenge(
            ChallengeGenerationConfig.profile(difficulty),
            seed,
          );
          if (result is! GeneratedChallenge) return null;
          return result.state;
        },
      ),
    };
  }
  if (opts.mode == 'candidate' || opts.mode == 'both') {
    report['modes'] = {
      ...(report['modes'] as Map<String, Object?>),
      'candidate_practice_combo_v1': _runMode(
        label: 'candidate_practice_combo_v1',
        opts: opts,
        generate: (difficulty, seed) {
          final result = generatePracticeComboChallenge(
            difficulty: difficulty,
            seed: seed,
          );
          if (result is! PracticeComboChallenge) return null;
          return result.state;
        },
      ),
    };
  }

  final jsonPath = File('${outDir.path}/PZD-64-PHASE-1B-SIM.json');
  jsonPath.writeAsStringSync(
    const JsonEncoder.withIndent('  ').convert(report),
  );
  stdout.writeln('Wrote ${jsonPath.path}');
}

Map<String, Object?> _runMode({
  required String label,
  required _Opts opts,
  required GameState? Function(DifficultyProfile, int) generate,
}) {
  final byDifficulty = <String, Object?>{};
  for (final difficulty in DifficultyProfile.values) {
    stdout.writeln('[$label] ${difficulty.wire} initial…');
    final initial = _measureInitial(
      difficulty: difficulty,
      n: opts.initialN,
      seedStart: opts.seedStart,
      generate: generate,
    );
    stdout.writeln('[$label] ${difficulty.wire} games…');
    final games = <String, Object?>{};
    for (final policy in _Policy.values) {
      games[policy.name] = _measureGames(
        difficulty: difficulty,
        n: opts.gamesN,
        seedStart: opts.seedStart + 1_000_000,
        policy: policy,
        generate: generate,
      );
    }
    byDifficulty[difficulty.wire] = {
      'initial': initial,
      'games': games,
    };
  }
  return byDifficulty;
}

Map<String, Object?> _measureInitial({
  required DifficultyProfile difficulty,
  required int n,
  required int seedStart,
  required GameState? Function(DifficultyProfile, int) generate,
}) {
  var generated = 0;
  var failed = 0;
  final genLatencies = <int>[];
  var positions = 0;
  var withLegal = 0;
  var legalMoveSum = 0;
  var withClear = 0;
  var combo2 = 0;
  var combo3 = 0;
  var combo4 = 0;
  var combo5 = 0;
  var waveCombo2 = 0; // legacy wave-depth proxy (cascadeDepth >= 2)
  var waveCombo3 = 0;

  for (var i = 0; i < n; i++) {
    final seed = seedStart + i;
    final sw = Stopwatch()..start();
    final state = generate(difficulty, seed);
    sw.stop();
    genLatencies.add(sw.elapsedMicroseconds);
    if (state == null) {
      failed++;
      continue;
    }
    generated++;
    positions++;
    final probe = _probePosition(state);
    legalMoveSum += probe.legalMoves;
    if (probe.legalMoves > 0) withLegal++;
    if (probe.maxCombo >= 1) withClear++;
    if (probe.maxCombo >= 2) combo2++;
    if (probe.maxCombo >= 3) combo3++;
    if (probe.maxCombo >= 4) combo4++;
    if (probe.maxCombo >= 5) combo5++;
    if (probe.maxCascade >= 2) waveCombo2++;
    if (probe.maxCascade >= 3) waveCombo3++;
  }

  return {
    'sampleCount': n,
    'generated': generated,
    'generationFailures': failed,
    'positions': positions,
    'pctWithLegalMove': _pct(withLegal, positions),
    'avgLegalMoves': positions == 0 ? 0 : legalMoveSum / positions,
    'pctWithClearMove': _pct(withClear, positions),
    'pctCombo2plus_group': _pct(combo2, positions),
    'pctCombo3plus_group': _pct(combo3, positions),
    'pctCombo4plus_group': _pct(combo4, positions),
    'pctCombo5plus_group': _pct(combo5, positions),
    'pctCascade2plus_wave': _pct(waveCombo2, positions),
    'pctCascade3plus_wave': _pct(waveCombo3, positions),
    'generationLatencyUs': _latencyStats(genLatencies),
  };
}

Map<String, Object?> _measureGames({
  required DifficultyProfile difficulty,
  required int n,
  required int seedStart,
  required _Policy policy,
  required GameState? Function(DifficultyProfile, int) generate,
}) {
  var played = 0;
  var failed = 0;
  var prematureNoLegal = 0;
  final scores = <int>[];
  final lengths = <int>[];
  final maxCombos = <int>[];
  final maxCascades = <int>[];
  var positions = 0;
  var withClear = 0;
  var combo2 = 0;
  var combo3 = 0;
  var combo4 = 0;
  var combo5 = 0;
  var wave2 = 0;
  var wave3 = 0;
  final realizedComboHist = <int, int>{};
  final cascadeHist = <int, int>{};
  final groupHist = <int, int>{};

  for (var i = 0; i < n; i++) {
    final seed = seedStart + i;
    final state0 = generate(difficulty, seed);
    if (state0 == null) {
      failed++;
      continue;
    }
    played++;
    var state = state0;
    final moveRng = Pcg32()..seed32((seed ^ policy.salt) & 0xFFFFFFFF);
    var maxCombo = 0;
    var maxCascade = 0;
    while (state.status == GameStatus.inProgress) {
      positions++;
      final legal = _legalMoves(state);
      if (legal.isEmpty) {
        prematureNoLegal++;
        break;
      }
      final probe = _probePosition(state, legal: legal);
      if (probe.maxCombo >= 1) withClear++;
      if (probe.maxCombo >= 2) combo2++;
      if (probe.maxCombo >= 3) combo3++;
      if (probe.maxCombo >= 4) combo4++;
      if (probe.maxCombo >= 5) combo5++;
      if (probe.maxCascade >= 2) wave2++;
      if (probe.maxCascade >= 3) wave3++;

      final choice = policy.pick(legal, moveRng);
      final applied = choice.applied;
      maxCombo = math.max(maxCombo, applied.comboCount);
      maxCascade = math.max(maxCascade, applied.cascadeDepth);
      realizedComboHist[applied.comboCount] =
          (realizedComboHist[applied.comboCount] ?? 0) + 1;
      cascadeHist[applied.cascadeDepth] =
          (cascadeHist[applied.cascadeDepth] ?? 0) + 1;
      for (final wave in applied.waves) {
        groupHist[wave.matchGroupCount] =
            (groupHist[wave.matchGroupCount] ?? 0) + 1;
      }
      state = applied.finalState;
    }
    scores.add(state.score);
    lengths.add(state.turnsUsed);
    maxCombos.add(maxCombo);
    maxCascades.add(maxCascade);
  }

  return {
    'sampleCount': n,
    'played': played,
    'generationFailures': failed,
    'prematureNoLegalMoveTerminals': prematureNoLegal,
    'visitedPositions': positions,
    'pctVisitedWithClear': _pct(withClear, positions),
    'pctVisitedCombo2plus_group': _pct(combo2, positions),
    'pctVisitedCombo3plus_group': _pct(combo3, positions),
    'pctVisitedCombo4plus_group': _pct(combo4, positions),
    'pctVisitedCombo5plus_group': _pct(combo5, positions),
    'pctVisitedCascade2plus_wave': _pct(wave2, positions),
    'pctVisitedCascade3plus_wave': _pct(wave3, positions),
    'score': _dist(scores),
    'gameLengthTurns': _dist(lengths),
    'maxComboPerGame': _dist(maxCombos),
    'maxCascadePerGame': _dist(maxCascades),
    'realizedComboHistogram': {
      for (final e in realizedComboHist.entries) '${e.key}': e.value,
    },
    'cascadeDepthHistogram': {
      for (final e in cascadeHist.entries) '${e.key}': e.value,
    },
    'matchGroupPerWaveHistogram': {
      for (final e in groupHist.entries) '${e.key}': e.value,
    },
  };
}

({int legalMoves, int maxCombo, int maxCascade}) _probePosition(
  GameState state, {
  List<_Legal>? legal,
}) {
  final moves = legal ?? _legalMoves(state);
  var maxCombo = 0;
  var maxCascade = 0;
  for (final move in moves) {
    maxCombo = math.max(maxCombo, move.applied.comboCount);
    maxCascade = math.max(maxCascade, move.applied.cascadeDepth);
  }
  return (
    legalMoves: moves.length,
    maxCombo: maxCombo,
    maxCascade: maxCascade,
  );
}

List<_Legal> _legalMoves(GameState state) {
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
          out.add(
            _Legal(
              offerIndex: o,
              row: r,
              col: c,
              applied: result,
            ),
          );
        }
      }
    }
  }
  out.sort((a, b) {
    final byOffer = a.offerIndex.compareTo(b.offerIndex);
    if (byOffer != 0) return byOffer;
    final byRow = a.row.compareTo(b.row);
    if (byRow != 0) return byRow;
    return a.col.compareTo(b.col);
  });
  return out;
}

enum _Policy {
  randomLegal(0x52414E44),
  greedyScore(0x47524545),
  skilledCombo(0x534B494C);

  const _Policy(this.salt);
  final int salt;

  _Legal pick(List<_Legal> legal, Pcg32 rng) {
    switch (this) {
      case _Policy.randomLegal:
        return legal[rng.randBound(legal.length)];
      case _Policy.greedyScore:
        var best = legal.first;
        for (final move in legal.skip(1)) {
          if (move.applied.scoreDelta > best.applied.scoreDelta ||
              (move.applied.scoreDelta == best.applied.scoreDelta &&
                  move._key < best._key)) {
            best = move;
          }
        }
        return best;
      case _Policy.skilledCombo:
        var best = legal.first;
        for (final move in legal.skip(1)) {
          final betterCombo =
              move.applied.comboCount > best.applied.comboCount;
          final equalCombo =
              move.applied.comboCount == best.applied.comboCount;
          final betterScore =
              move.applied.scoreDelta > best.applied.scoreDelta;
          final equalScore =
              move.applied.scoreDelta == best.applied.scoreDelta;
          if (betterCombo ||
              (equalCombo && betterScore) ||
              (equalCombo && equalScore && move._key < best._key)) {
            best = move;
          }
        }
        return best;
    }
  }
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

  int get _key => offerIndex * 1_000_000 + row * 1000 + col;
}

Map<String, Object?> _dist(List<int> values) {
  if (values.isEmpty) {
    return {
      'n': 0,
      'avg': 0,
      'p50': 0,
      'p95': 0,
      'p99': 0,
      'max': 0,
    };
  }
  final sorted = [...values]..sort();
  final sum = sorted.fold<int>(0, (a, b) => a + b);
  return {
    'n': sorted.length,
    'avg': sum / sorted.length,
    'p50': _percentile(sorted, 0.50),
    'p95': _percentile(sorted, 0.95),
    'p99': _percentile(sorted, 0.99),
    'max': sorted.last,
  };
}

Map<String, Object?> _latencyStats(List<int> samples) {
  if (samples.isEmpty) {
    return {'n': 0, 'p50': 0, 'p95': 0, 'p99': 0};
  }
  final sorted = [...samples]..sort();
  return {
    'n': sorted.length,
    'p50': _percentile(sorted, 0.50),
    'p95': _percentile(sorted, 0.95),
    'p99': _percentile(sorted, 0.99),
  };
}

int _percentile(List<int> sorted, double p) {
  if (sorted.isEmpty) return 0;
  final idx = ((sorted.length - 1) * p).round().clamp(0, sorted.length - 1);
  return sorted[idx];
}

double _pct(int num, int den) => den == 0 ? 0 : (100.0 * num / den);

final class _Opts {
  _Opts({
    required this.mode,
    required this.initialN,
    required this.gamesN,
    required this.seedStart,
    required this.out,
  });

  final String mode;
  final int initialN;
  final int gamesN;
  final int seedStart;
  final String out;

  factory _Opts.parse(List<String> args) {
    var mode = 'both';
    var initialN = 200;
    var gamesN = 50;
    var seedStart = 0;
    var out = '../../docs/engine/evidence';
    for (final arg in args) {
      if (arg.startsWith('--mode=')) mode = arg.substring(7);
      if (arg.startsWith('--initial=')) {
        initialN = int.parse(arg.substring(10));
      }
      if (arg.startsWith('--games=')) gamesN = int.parse(arg.substring(8));
      if (arg.startsWith('--seedStart=')) {
        seedStart = int.parse(arg.substring(12));
      }
      if (arg.startsWith('--out=')) out = arg.substring(6);
    }
    return _Opts(
      mode: mode,
      initialN: initialN,
      gamesN: gamesN,
      seedStart: seedStart,
      out: out,
    );
  }
}
