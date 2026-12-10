// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// PZD-64 Phase 1C Dart reference dump for Dart↔TypeScript ranked parity.
///
/// One JSON object per line on stdout. The backend parity runner executes the
/// identical sequence in TypeScript and compares every line.
///
///   dart run tool/tournament_dfd_parity_dump.dart math
///   dart run tool/tournament_dfd_parity_dump.dart initial <easy|medium|hard> <start> <count> [--full]
///   dart run tool/tournament_dfd_parity_dump.dart games <easy|medium|hard> <random|greedy> <start> <count>
void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('mode required');
    exit(64);
  }
  final out = stdout;
  switch (args[0]) {
    case 'math':
      _math(out);
    case 'initial':
      _initial(
        out,
        _difficulty(args[1]),
        int.parse(args[2]),
        int.parse(args[3]),
        full: args.contains('--full'),
      );
    case 'games':
      _games(
        out,
        _difficulty(args[1]),
        args[2],
        int.parse(args[3]),
        int.parse(args[4]),
      );
    default:
      stderr.writeln('unknown mode ${args[0]}');
      exit(64);
  }
}

DifficultyProfile _difficulty(String wire) =>
    DifficultyProfile.values.firstWhere((d) => d.wire == wire);

String _hex(double d) {
  final b = ByteData(8)..setFloat64(0, d);
  return b.getUint32(0).toRadixString(16).padLeft(8, '0') +
      b.getUint32(4).toRadixString(16).padLeft(8, '0');
}

/// Subgame seed used by the parity cohort (independent of any player).
int parityInitialSeed(int index, DifficultyProfile d) =>
    (index * 2654435761 + d.index * 40503 + 17) & 0xFFFFFFFF;

int parityGameSeed(int index, DifficultyProfile d) =>
    (index * 2246822519 + d.index * 3266489917 + 101) & 0xFFFFFFFF;

void _math(IOSink out) {
  for (final beta in const [2500, 1800, 1200, 1875, 1350, 900]) {
    final b = beta / 1000;
    for (var d = -1000; d <= 0; d++) {
      out.writeln(
        jsonEncode({
          'k': 'exp',
          'b': beta,
          'd': d,
          'v': _hex(fdlibmExp(b * (d / 1000))),
        }),
      );
    }
  }
  for (var n = 1; n <= 12; n++) {
    out.writeln(
      jsonEncode({'k': 'logn', 'n': n, 'v': _hex(fdlibmLog(n.toDouble()))}),
    );
  }
  for (final total in const [
    12,
    100,
    997,
    1000,
    1001,
    1003,
    1012,
    1100,
    4096,
  ]) {
    for (var w = 1; w <= total; w++) {
      out.writeln(
        jsonEncode({
          'k': 'logp',
          'w': w,
          't': total,
          'v': _hex(fdlibmLog(w / total)),
        }),
      );
    }
  }
  final rng = Pcg32()..seed32(0x10C0FFEE);
  for (var i = 0; i < 20000; i++) {
    final hi = rng.nextU32();
    final lo = rng.nextU32();
    final data = ByteData(8)
      ..setUint32(0, hi & 0x7FEFFFFF)
      ..setUint32(4, lo);
    final x = data.getFloat64(0);
    if (!x.isFinite || x <= 0) continue;
    out.writeln(
      jsonEncode({'k': 'logr', 'x': _hex(x), 'v': _hex(fdlibmLog(x))}),
    );
    final e = -745 + (rng.nextU32() % 1455000) / 1000.0;
    out.writeln(
      jsonEncode({'k': 'expr', 'x': _hex(e), 'v': _hex(fdlibmExp(e))}),
    );
  }
}

void _initial(
  IOSink out,
  DifficultyProfile d,
  int start,
  int count, {
  required bool full,
}) {
  for (var i = start; i < start + count; i++) {
    final seed = parityInitialSeed(i, d);
    final gen = generateTournamentDynamicFunChallenge(
      difficulty: d,
      subgameSeed: seed,
    );
    if (gen is! TournamentDynamicFunChallenge) {
      out.writeln(
        jsonEncode({
          'i': i,
          'seed': seed,
          'error': (gen as TournamentDynamicFunGenerationFailure).code.name,
        }),
      );
      continue;
    }
    out.writeln(
      jsonEncode({
        'i': i,
        'seed': seed,
        'candidate': gen.candidateIndex,
        'score': gen.selectedScore,
        'hash': tournamentDynamicFunStateHash(gen.state),
        if (full) 'state': gen.state.toJson(),
      }),
    );
  }
}

List<Move> _legalMoves(GameState s) {
  final legal = <Move>[];
  for (var o = 0; o < s.offers.length; o++) {
    if (s.offers[o] is! OfferLive) continue;
    for (var r = 0; r < s.boardSize; r++) {
      for (var c = 0; c < s.boardSize; c++) {
        if (s.cells[r][c] != null) continue;
        if (s.blocked.any((b) => b.row == r && b.column == c)) continue;
        legal.add(
          Move(
            offerIndex: o,
            tap: Coordinate(row: r, column: c),
          ),
        );
      }
    }
  }
  return legal;
}

Move? _illegalProbe(GameState s, Pcg32 rng) {
  final occupied = <Coordinate>[
    for (var r = 0; r < s.boardSize; r++)
      for (var c = 0; c < s.boardSize; c++)
        if (s.cells[r][c] != null) Coordinate(row: r, column: c),
    ...s.blocked,
  ];
  if (occupied.isEmpty) return null;
  final live = [
    for (var o = 0; o < s.offers.length; o++)
      if (s.offers[o] is OfferLive) o,
  ];
  if (live.isEmpty) return null;
  return Move(
    offerIndex: live[rng.randBound(live.length)],
    tap: occupied[rng.randBound(occupied.length)],
  );
}

void _games(
  IOSink out,
  DifficultyProfile d,
  String policy,
  int start,
  int count,
) {
  for (var i = start; i < start + count; i++) {
    final seed = parityGameSeed(i, d);
    final gen = generateTournamentDynamicFunChallenge(
      difficulty: d,
      subgameSeed: seed,
    );
    if (gen is! TournamentDynamicFunChallenge) {
      out.writeln(jsonEncode({'g': i, 'seed': seed, 'error': 'generation'}));
      continue;
    }
    var state = gen.state;
    final initialJson = state.toJson();
    final rng = Pcg32()..seed32((seed ^ 0x5EED) & 0xFFFFFFFF);
    out.writeln(
      jsonEncode({
        'g': i,
        'seed': seed,
        'step': 0,
        'hash': tournamentDynamicFunStateHash(state),
      }),
    );
    final moves = <Move>[];
    var step = 0;
    while (state.board.status == GameStatus.inProgress) {
      final legal = _legalMoves(state.board);
      if (legal.isEmpty) break;
      if (rng.randBound(4) == 0) {
        final bad = _illegalProbe(state.board, rng);
        if (bad != null) {
          final rejected = applyTournamentDynamicFunMove(state, bad);
          final r = rejected.result;
          out.writeln(
            jsonEncode({
              'g': i,
              'step': step,
              'probe': bad.toJson(),
              'rejected': r is MoveRejected
                  ? r.code.wire
                  : (r is MoveUnsafe ? r.reason.wire : 'applied'),
              'unchanged': identical(rejected.state, state),
            }),
          );
        }
      }
      late Move move;
      if (policy == 'greedy') {
        var best = -1;
        move = legal.first;
        for (final m in legal) {
          final r = applyMove(state.board, m);
          if (r is! MoveApplied) continue;
          final value = r.scoreDelta * 10 + r.comboCount;
          if (value > best) {
            best = value;
            move = m;
          }
        }
      } else {
        move = legal[rng.randBound(legal.length)];
      }
      final outcome = applyTournamentDynamicFunMove(state, move);
      if (outcome.result is! MoveApplied) {
        out.writeln(
          jsonEncode({'g': i, 'step': step + 1, 'error': 'not_applied'}),
        );
        break;
      }
      step += 1;
      moves.add(move);
      state = outcome.state;
      out.writeln(
        jsonEncode({
          'g': i,
          'step': step,
          'move': move.toJson(),
          'trace': tournamentDynamicFunMoveTrace(outcome),
          'score': state.board.score,
          'status': state.board.status.wire,
          'terminalReason': state.board.terminalReason?.wire,
          'pool': state.remainingPool.length,
          'cycle': state.cycleIndex,
          'hash': tournamentDynamicFunStateHash(state),
        }),
      );
    }
    final replay = replayTournamentDynamicFun(
      initialState: initialJson,
      moves: moves,
    );
    final resumed = parseTournamentDynamicFunState(
      jsonDecode(jsonEncode(state.toJson())),
    );
    out.writeln(
      jsonEncode({
        'g': i,
        'final': true,
        'moves': moves.length,
        'replayHash': replay.stateHash,
        'resumeHash': tournamentDynamicFunStateHash(resumed),
        'hash': tournamentDynamicFunStateHash(state),
      }),
    );
  }
}
