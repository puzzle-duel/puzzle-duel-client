import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main(List<String> args) {
  final seeds = args.isEmpty ? 100 : int.parse(args.first);
  final profiles = <Map<String, Object?>>[];
  for (final profile in WomboPlayableCandidate.profiles) {
    final rows = <Map<String, Object?>>[];
    for (var seed = 0; seed < seeds; seed++) {
      final generated = generateWomboChallenge(seed, profile: profile);
      if (generated is! WomboGenerated) {
        rows.add({
          'seed': seed,
          'ok': false,
          'reason': (generated as WomboGenerationFailed).reason,
        });
        continue;
      }
      final challenge = generated.challenge;
      var play = startWomboPlay(seed, profile: profile);
      final moves = <Map<String, Object?>>[];
      final waves = <Map<String, Object?>>[];
      for (
        var turn = 0;
        turn < 6 && play.board.status == GameStatus.inProgress;
        turn++
      ) {
        final move = _greedy(play);
        if (move == null) break;
        final applied = applyWomboPlayMove(play, move);
        if (applied is! WomboPlayMoveApplied) break;
        play = applied.play;
        moves.add({
          'offerIndex': move.offerIndex,
          'tap': {'row': move.tap.row, 'column': move.tap.column},
        });
        waves.add({
          'waveCount': applied.core.waveCount,
          'scoreDelta': applied.core.scoreDelta,
          'bonusMovesAwarded': applied.bonusMovesAwarded,
          'waves': [
            for (final wave in applied.core.waves)
              {
                'waveIndex': wave.waveIndex,
                'clearedCells': [
                  for (final cell in wave.clearedCells)
                    {'row': cell.row, 'column': cell.column},
                ],
                'movedPieces': [
                  for (final piece in wave.movedPieces)
                    {
                      'from': {
                        'row': piece.from.row,
                        'column': piece.from.column,
                      },
                      'to': {'row': piece.to.row, 'column': piece.to.column},
                      'shape': piece.shape.wire,
                      'direction': piece.direction.wire,
                    },
                ],
                'groups': [
                  for (final group in wave.matchedGroups)
                    {
                      'groupId': group.groupId,
                      'groupSize': group.groupSize,
                      'shape': group.shape.wire,
                    },
                ],
              },
          ],
        });
      }
      rows.add({
        'seed': seed,
        'ok': true,
        'opportunityScore': challenge.opportunityScore,
        'blocked': [
          for (final cell in challenge.state.blocked)
            {'row': cell.row, 'column': cell.column},
        ],
        'cells': [
          for (final row in challenge.state.cells)
            [
              for (final cell in row)
                cell == null
                    ? null
                    : {
                        'shape': cell.shape.wire,
                        'direction': cell.direction.wire,
                      },
            ],
        ],
        'offers': [
          for (final offer in challenge.state.offers)
            {
              'shape': offer.pieceOrNull!.shape.wire,
              'direction': offer.pieceOrNull!.direction.wire,
            },
        ],
        'offerStream': [
          for (final piece in womboOfferStream(seed, count: 12))
            {'shape': piece.shape.wire, 'direction': piece.direction.wire},
        ],
        'moves': moves,
        'replay': waves,
        'finalScore': play.board.score,
        'bonusMovesGranted': play.bonusMovesGranted,
      });
    }
    profiles.add({'profile': profile.id, 'seeds': rows});
  }
  stdout.writeln(
    const JsonEncoder.withIndent('  ')
        .convert({'seeds': seeds, 'profiles': profiles}),
  );
}

Move? _greedy(WomboPlayState play) {
  Move? best;
  var bestScore = -1;
  for (var offer = 0; offer < 3; offer++) {
    final piece = play.board.offers[offer].pieceOrNull;
    if (piece == null || !play.board.offers[offer].isSelectable) continue;
    for (var row = 0; row < 8; row++) {
      for (var column = 0; column < 8; column++) {
        final move = Move(
          offerIndex: offer,
          tap: Coordinate(row: row, column: column),
        );
        final applied = applyWomboPlayMove(play, move);
        if (applied is! WomboPlayMoveApplied) continue;
        final score = applied.core.scoreDelta * 1000 + applied.core.waveCount;
        if (score > bestScore) {
          bestScore = score;
          best = move;
        }
      }
    }
  }
  return best;
}
