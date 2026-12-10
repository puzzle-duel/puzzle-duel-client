// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Practice candidate E behavior digest (no-regression evidence).
///
/// Plays seeded pseudo-random legal moves through
/// [applyPracticeDynamicFunMove] and hashes every intermediate state and
/// supply. Identical digests before/after a refactor prove Practice E output
/// is unchanged on the cohort.
///
///   dart run tool/practice_dynamic_fun_digest.dart --games=300
void main(List<String> args) {
  var games = 300;
  var seedStart = 0;
  for (final a in args) {
    if (a.startsWith('--games=')) games = int.parse(a.substring(8));
    if (a.startsWith('--seed-start=')) seedStart = int.parse(a.substring(13));
  }
  final sink = BytesBuilder(copy: false);
  var moves = 0;
  for (final difficulty in DifficultyProfile.values) {
    for (var g = 0; g < games; g++) {
      final seed = seedStart + g * 7919 + difficulty.index * 104729;
      final gen = generatePracticeDynamicFunChallenge(
        difficulty: difficulty,
        seed: seed,
      );
      if (gen is! PracticeDynamicFunChallenge) {
        sink.add(utf8.encode('fail:$seed;'));
        continue;
      }
      var state = gen.state;
      var supply = gen.supply;
      sink.add(utf8.encode(jsonEncode(state.toJson())));
      sink.add(utf8.encode(jsonEncode(supply.toJson())));
      final policy = Pcg32()..seed32((seed ^ 0x5EED) & 0xFFFFFFFF);
      while (state.status == GameStatus.inProgress) {
        final legal = <Move>[];
        for (var o = 0; o < state.offers.length; o++) {
          if (state.offers[o] is! OfferLive) continue;
          for (var r = 0; r < state.boardSize; r++) {
            for (var c = 0; c < state.boardSize; c++) {
              if (state.cells[r][c] != null) continue;
              if (state.blocked.any((b) => b.row == r && b.column == c)) {
                continue;
              }
              legal.add(
                Move(
                  offerIndex: o,
                  tap: Coordinate(row: r, column: c),
                ),
              );
            }
          }
        }
        if (legal.isEmpty) break;
        final move = legal[policy.randBound(legal.length)];
        final out = applyPracticeDynamicFunMove(state, move, supply: supply);
        final result = out.result;
        if (result is! MoveApplied) {
          sink.add(utf8.encode('unapplied;'));
          break;
        }
        moves += 1;
        state = result.finalState;
        supply = out.supply;
        sink.add(utf8.encode(jsonEncode(result.toJson())));
        sink.add(utf8.encode('combo:${result.comboCount};'));
        sink.add(utf8.encode(jsonEncode(supply.toJson())));
      }
    }
  }
  print(
    jsonEncode({
      'games': games * DifficultyProfile.values.length,
      'moves': moves,
      'digest': sha256.convert(sink.takeBytes()).toString(),
    }),
  );
}
