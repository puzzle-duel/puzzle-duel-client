import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main(List<String> args) {
  final seeds = args.isEmpty ? 10000 : int.parse(args.first);
  final report = <String, Object?>{
    'seeds': seeds,
    'candidateInitialMoves': WomboPlayableCandidate.initialMoveCount,
    'note': 'Candidate economy only. Production phase1 config stays unresolved until owner approval.',
    'profiles': <Object?>[],
  };

  for (final profile in WomboPlayableCandidate.profiles) {
    final random = _runBot(seeds, profile, greedy: false);
    final greedy = _runBot(seeds, profile, greedy: true);
    (report['profiles'] as List<Object?>).add({
      'profile': profile.id,
      'obstacleCount': profile.obstacleCount,
      'occupiedCount': profile.occupiedCount,
      'random': random,
      'greedy': greedy,
    });
  }

  final out = File('tool/wombo_simulation_report.json');
  out.writeAsStringSync(const JsonEncoder.withIndent('  ').convert(report));
  stdout.writeln(out.path);
}

Map<String, Object?> _runBot(
  int seeds,
  WomboGeneratorProfile profile, {
  required bool greedy,
}) {
  var generated = 0;
  var failed = 0;
  var moves = 0;
  var waves = 0;
  var explodingMoves = 0;
  var scoreSum = 0;
  var bonusSum = 0;
  final waveHist = <int, int>{};
  final bonusHist = <int, int>{};
  final scores = <int>[];

  for (var seed = 0; seed < seeds; seed++) {
    final start = generateWomboChallenge(seed, profile: profile);
    if (start is! WomboGenerated) {
      failed += 1;
      continue;
    }
    generated += 1;
    var play = startWomboPlay(seed, profile: profile);
    var guard = 0;
    while (play.board.status == GameStatus.inProgress && guard < 80) {
      guard += 1;
      final move = greedy ? _greedyMove(play) : _randomMove(play, seed, guard);
      if (move == null) break;
      final applied = applyWomboPlayMove(play, move);
      if (applied is! WomboPlayMoveApplied) break;
      play = applied.play;
      moves += 1;
      waves += applied.core.waveCount;
      if (applied.core.waveCount > 0) explodingMoves += 1;
      bonusSum += applied.bonusMovesAwarded;
      waveHist[applied.core.waveCount] =
          (waveHist[applied.core.waveCount] ?? 0) + 1;
      bonusHist[applied.bonusMovesAwarded] =
          (bonusHist[applied.bonusMovesAwarded] ?? 0) + 1;
    }
    scoreSum += play.board.score;
    scores.add(play.board.score);
  }

  scores.sort();
  return {
    'generated': generated,
    'failed': failed,
    'averageScore': generated == 0 ? 0 : scoreSum / generated,
    'medianScore': scores.isEmpty ? 0 : scores[scores.length ~/ 2],
    'p90Score': scores.isEmpty ? 0 : scores[(scores.length * 9) ~/ 10],
    'averageMoves': generated == 0 ? 0 : moves / generated,
    'averageWavesPerMove': moves == 0 ? 0 : waves / moves,
    'explosionRate': moves == 0 ? 0 : explodingMoves / moves,
    'averageBonusMoves': generated == 0 ? 0 : bonusSum / generated,
    'waveHistogram': waveHist.map((key, value) => MapEntry('$key', value)),
    'bonusHistogram': bonusHist.map((key, value) => MapEntry('$key', value)),
  };
}

Move? _randomMove(WomboPlayState play, int seed, int turn) {
  final rng = Random(seed * 1009 + turn);
  final options = _legalMoves(play);
  if (options.isEmpty) return null;
  return options[rng.nextInt(options.length)];
}

Move? _greedyMove(WomboPlayState play) {
  Move? best;
  var bestScore = -1;
  for (final move in _legalMoves(play)) {
    final applied = applyWomboPlayMove(play, move);
    if (applied is! WomboPlayMoveApplied) continue;
    final score = applied.core.scoreDelta * 1000 + applied.core.waveCount;
    if (score > bestScore) {
      bestScore = score;
      best = move;
    }
  }
  return best;
}

List<Move> _legalMoves(WomboPlayState play) {
  final moves = <Move>[];
  for (var offer = 0; offer < 3; offer++) {
    final piece = play.board.offers[offer].pieceOrNull;
    if (piece == null || !play.board.offers[offer].isSelectable) continue;
    for (var row = 0; row < 8; row++) {
      for (var column = 0; column < 8; column++) {
        if (canPlaceAt(
          boardSize: 8,
          cells: play.board.cells,
          blocked: play.board.blocked,
          piece: piece,
          tap: Coordinate(row: row, column: column),
        )) {
          moves.add(
            Move(
              offerIndex: offer,
              tap: Coordinate(row: row, column: column),
            ),
          );
        }
      }
    }
  }
  return moves;
}
