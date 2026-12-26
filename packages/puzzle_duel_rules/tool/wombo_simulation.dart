import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main(List<String> args) {
  final seeds = args.isEmpty ? 10000 : int.parse(args.first);
  final only = args.length > 1 ? args[1] : null;
  final report = <String, Object?>{
    'seeds': seeds,
    'candidateInitialMoves': WomboPlayableCandidate.initialMoveCount,
    'note': 'Candidate economy only. Production phase1 config stays unresolved until owner approval. Failed seeds stay in the denominator.',
    'profiles': <Object?>[],
  };

  for (final profile in WomboPlayableCandidate.profiles) {
    if (only != null && profile.id != only) continue;
    final random = _runBot(seeds, profile, greedy: false);
    final greedy = _runBot(seeds, profile, greedy: true);
    (report['profiles'] as List<Object?>).add({
      'profile': profile.id,
      'layout': profile.layout.name,
      'obstacleCount': profile.obstacleCount,
      'occupiedCount': profile.occupiedCount,
      'nearGroupCount': profile.nearGroupCount,
      'random': random,
      'greedy': greedy,
    });
    stdout.writeln('finished ${profile.id}');
  }

  final suffix = only == null ? '' : '.$only';
  final out = File('tool/wombo_simulation_report$suffix.json');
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
  var startingGroups = 0;
  var deadStarts = 0;
  var moves = 0;
  var waves = 0;
  var explodingMoves = 0;
  var scoreSum = 0;
  var bonusSum = 0;
  var opportunitySum = 0;
  var completingSum = 0;
  var groupCount = 0;
  var groupSizeSum = 0;
  var wave4 = 0;
  var wave5 = 0;
  var wave6 = 0;
  final waveHist = <int, int>{};
  final bonusHist = <int, int>{};
  final failReasons = <String, int>{};
  final scores = <int>[];
  final moveCounts = <int>[];

  for (var seed = 0; seed < seeds; seed++) {
    final start = generateWomboChallenge(seed, profile: profile);
    if (start is! WomboGenerated) {
      failed += 1;
      final reason = (start as WomboGenerationFailed).reason;
      failReasons[reason] = (failReasons[reason] ?? 0) + 1;
      continue;
    }
    generated += 1;
    final challenge = start.challenge;
    opportunitySum += challenge.opportunityScore;
    completingSum += challenge.metrics.completingCells;
    if (scanWomboGroups(challenge.state.cells).foundGroup) startingGroups += 1;
    var play = startWomboPlay(seed, profile: profile);
    if (!_hasLegal(play)) deadStarts += 1;
    var guard = 0;
    var gameMoves = 0;
    while (play.board.status == GameStatus.inProgress && guard < 80) {
      guard += 1;
      final move = greedy ? _greedyMove(play) : _randomMove(play, seed, guard);
      if (move == null) break;
      final applied = applyWomboPlayMove(play, move);
      if (applied is! WomboPlayMoveApplied) break;
      play = applied.play;
      moves += 1;
      gameMoves += 1;
      waves += applied.core.waveCount;
      if (applied.core.waveCount > 0) explodingMoves += 1;
      if (applied.core.waveCount >= 4) wave4 += 1;
      if (applied.core.waveCount >= 5) wave5 += 1;
      if (applied.core.waveCount >= 6) wave6 += 1;
      bonusSum += applied.bonusMovesAwarded;
      waveHist[applied.core.waveCount] =
          (waveHist[applied.core.waveCount] ?? 0) + 1;
      bonusHist[applied.bonusMovesAwarded] =
          (bonusHist[applied.bonusMovesAwarded] ?? 0) + 1;
      for (final wave in applied.core.waves) {
        for (final group in wave.matchedGroups) {
          groupCount += 1;
          groupSizeSum += group.groupSize;
        }
      }
    }
    scoreSum += play.board.score;
    scores.add(play.board.score);
    moveCounts.add(gameMoves);
  }

  scores.sort();
  moveCounts.sort();
  return {
    'attempted': seeds,
    'generated': generated,
    'failed': failed,
    'successRate': generated / seeds,
    'failReasons': failReasons,
    'startingGroups': startingGroups,
    'deadStarts': deadStarts,
    'averageOpportunityScore': generated == 0 ? 0 : opportunitySum / generated,
    'averageCompletingCells': generated == 0 ? 0 : completingSum / generated,
    'averageScore': generated == 0 ? 0 : scoreSum / generated,
    'medianScore': scores.isEmpty ? 0 : scores[scores.length ~/ 2],
    'p90Score': scores.isEmpty ? 0 : scores[(scores.length * 9) ~/ 10],
    'averageMoves': generated == 0 ? 0 : moves / generated,
    'medianMoves': moveCounts.isEmpty ? 0 : moveCounts[moveCounts.length ~/ 2],
    'averageWavesPerMove': moves == 0 ? 0 : waves / moves,
    'averageGroupSize': groupCount == 0 ? 0 : groupSizeSum / groupCount,
    'explosionRate': moves == 0 ? 0 : explodingMoves / moves,
    'wave4PlusRate': moves == 0 ? 0 : wave4 / moves,
    'wave5PlusRate': moves == 0 ? 0 : wave5 / moves,
    'wave6PlusRate': moves == 0 ? 0 : wave6 / moves,
    'averageBonusMoves': generated == 0 ? 0 : bonusSum / generated,
    'bonusMoveFrequency': generated == 0 ? 0 : bonusSum / generated,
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

bool _hasLegal(WomboPlayState play) => _legalMoves(play).isNotEmpty;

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
