import 'dart:typed_data';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

String _bits(double d) {
  final b = ByteData(8)..setFloat64(0, d);
  return b.getUint32(0).toRadixString(16).padLeft(8, '0') +
      b.getUint32(4).toRadixString(16).padLeft(8, '0');
}

TournamentDynamicFunState _generate(DifficultyProfile d, int seed) {
  final g = generateTournamentDynamicFunChallenge(
    difficulty: d,
    subgameSeed: seed,
  );
  return (g as TournamentDynamicFunChallenge).state;
}

List<Move> _legalMoves(GameState s) => [
  for (var o = 0; o < 3; o++)
    if (s.offers[o] is OfferLive)
      for (var r = 0; r < s.boardSize; r++)
        for (var c = 0; c < s.boardSize; c++)
          if (s.cells[r][c] == null &&
              !s.blocked.contains(Coordinate(row: r, column: c)))
            Move(
              offerIndex: o,
              tap: Coordinate(row: r, column: c),
            ),
];

/// Deterministic legal play-through; returns accepted moves and final state.
(List<Move>, TournamentDynamicFunState) _play(
  TournamentDynamicFunState start,
  int limit,
) {
  var state = start;
  final moves = <Move>[];
  for (
    var i = 0;
    i < limit && state.board.status == GameStatus.inProgress;
    i++
  ) {
    final legal = _legalMoves(state.board);
    final m = legal[(i * 11) % legal.length];
    final out = applyTournamentDynamicFunMove(state, m);
    expect(out.result, isA<MoveApplied>());
    moves.add(m);
    state = out.state;
  }
  return (moves, state);
}

void main() {
  group('PZD-64 1C identities and balance', () {
    test('ranked identities are new and never redefine core-001.v3/v4', () {
      expect(kTournamentDynamicFunRulesV1, 'core-001.v3.dynamic-fun.v1');
      expect(
        kTournamentDynamicFunGeneratorV1,
        'gen-001.tournament.dynamic-fun.v1',
      );
      expect(
        kTournamentDynamicFunBalanceV1,
        'tournament.dynamic-fun.balance.v1',
      );
      expect(kDfdCanonicalMathV1, 'dfd-math.v1');
      expect(kTournamentDynamicFunRulesV1, isNot(RulesVersion.core001V3.id));
    });

    test('owner-specified E/M/H profiles; E1 E2 E3 M1 M2 H1 = 139 moves', () {
      const e = TournamentDynamicFunBalance.easy;
      const m = TournamentDynamicFunBalance.medium;
      const h = TournamentDynamicFunBalance.hard;
      expect(
        [e.boardSize, e.moveLimit, e.occupiedCount, e.obstacleCount],
        [5, 25, 10, 1],
      );
      expect(
        [m.boardSize, m.moveLimit, m.occupiedCount, m.obstacleCount],
        [6, 22, 15, 2],
      );
      expect(
        [h.boardSize, h.moveLimit, h.occupiedCount, h.obstacleCount],
        [7, 20, 22, 4],
      );
      for (final b in [e, m, h]) {
        expect([b.offerSlots, b.specials, b.bonusMoves], [3, 0, 0]);
      }
      expect(3 * e.moveLimit + 2 * m.moveLimit + h.moveLimit, 139);
    });
  });

  group('PZD-64 1C canonical math (dfd-math.v1)', () {
    test('fdlibm anchors are bit-exact', () {
      expect(_bits(fdlibmLog(2)), '3fe62e42fefa39ef');
      expect(_bits(fdlibmLog(3)), '3ff193ea7aad030a');
      expect(_bits(fdlibmExp(2.5 * -1.0)), '3fb50385c094f425');
      expect(_bits(kDfdLn2), '3fe62e42fefa39ef');
    });
  });

  group('PZD-64 1C cross-language goldens (backend fixture parity)', () {
    const goldens = {
      (DifficultyProfile.easy, 17):
          '0a46875167413480d91e678f0890822953fdeb2b0de7e14dc071a4063e2e8b59',
      (DifficultyProfile.easy, 2654435778):
          'f068ab9accc7f666396d15c716a8424b63320055756331e797f8d0647937c6c8',
      (DifficultyProfile.medium, 40520):
          '41c5d7b3ade14cb2472be1241eee9570203ae300a95816268301b6b372a898a9',
      (DifficultyProfile.medium, 2654476281):
          'af2768248087e210432a5952f066803c3adba72cad34f8454be54f6e133ad4f5',
      (DifficultyProfile.hard, 81023):
          '29dc64df3857a9bb93d24d40a8e8492007cef36cbbc6cc29e549f2d59cf14a6f',
      (DifficultyProfile.hard, 2654516784):
          '38a0ddc1ba72bff48af15db7ca28e678ddcf579fb190cdf86ba0c87fc6ec2507',
    };
    for (final entry in goldens.entries) {
      test('${entry.key.$1.wire} seed ${entry.key.$2}', () {
        final s = _generate(entry.key.$1, entry.key.$2);
        expect(tournamentDynamicFunStateHash(s), entry.value);
      });
    }
  });

  group('PZD-64 1C fairness and transition order', () {
    test(
      'same seed + same ordered moves => identical offers, pool, board, hash',
      () {
        final a = _play(_generate(DifficultyProfile.medium, 9001), 22);
        final b = _play(_generate(DifficultyProfile.medium, 9001), 22);
        expect(a.$1, b.$1);
        expect(
          tournamentDynamicFunStateHash(a.$2),
          tournamentDynamicFunStateHash(b.$2),
        );
        expect(a.$2.toJson(), b.$2.toJson());
      },
    );

    test('rejected move never consumes the pool or changes state', () {
      final s = _generate(DifficultyProfile.easy, 4242);
      final occupied = <Coordinate>[
        for (var r = 0; r < s.board.boardSize; r++)
          for (var c = 0; c < s.board.boardSize; c++)
            if (s.board.cells[r][c] != null) Coordinate(row: r, column: c),
      ];
      final out = applyTournamentDynamicFunMove(
        s,
        Move(offerIndex: 0, tap: occupied.first),
      );
      expect(out.result, isA<MoveRejected>());
      expect(identical(out.state, s), isTrue);
      expect(out.replenished, isNull);
    });

    test('only the consumed slot changes; unselected offers are kept', () {
      var state = _generate(DifficultyProfile.hard, 77);
      for (
        var i = 0;
        i < 10 && state.board.status == GameStatus.inProgress;
        i++
      ) {
        final legal = _legalMoves(state.board);
        final m = legal[(i * 5) % legal.length];
        final out = applyTournamentDynamicFunMove(state, m);
        final applied = out.result as MoveApplied;
        for (var o = 0; o < 3; o++) {
          if (o == m.offerIndex) continue;
          expect(applied.finalState.offers[o], state.board.offers[o]);
        }
        expect(
          out.state.generatedCount,
          state.generatedCount + (out.replenished == null ? 0 : 1),
        );
        state = out.state;
      }
    });

    test('full replay from the pinned envelope reproduces the live hash', () {
      final start = _generate(DifficultyProfile.easy, 123456);
      final (moves, end) = _play(start, 25);
      final replay = replayTournamentDynamicFun(
        initialState: start.toJson(),
        moves: moves,
      );
      expect(replay.stateHash, tournamentDynamicFunStateHash(end));
    });

    test('post-terminal replay fails closed', () {
      final start = _generate(DifficultyProfile.easy, 5);
      final (moves, end) = _play(start, 99);
      expect(end.board.status, GameStatus.ended);
      expect(
        () => replayTournamentDynamicFun(
          initialState: start.toJson(),
          moves: [...moves, moves.last],
        ),
        throwsA(isA<TournamentDynamicFunFormatException>()),
      );
    });
  });

  group('PZD-64 1C envelope parse fails closed on forgery', () {
    late Map<String, Object?> json;
    setUp(() => json = _generate(DifficultyProfile.medium, 31337).toJson());

    String codeOf(Map<String, Object?> forged) {
      try {
        parseTournamentDynamicFunState(forged, initial: true);
      } on TournamentDynamicFunFormatException catch (e) {
        return e.code;
      }
      return 'accepted';
    }

    Map<String, Object?> withSupply(String key, Object? value) => {
      ...json,
      'supply': {...(json['supply'] as Map<String, Object?>), key: value},
    };

    test('round-trips the legitimate envelope', () {
      expect(codeOf(json), 'accepted');
    });
    test('wrong identities', () {
      expect(codeOf({...json, 'contract': 'core-001.v3'}), 'contract_mismatch');
      expect(codeOf({...json, 'mathVersion': 'dfd-math.v0'}), 'math_mismatch');
      expect(codeOf({...json, 'extra': 1}), 'unknown_envelope_field');
    });
    test('forged seed and supply', () {
      expect(codeOf({...json, 'subgameSeed': -1}), 'invalid_seed');
      expect(codeOf(withSupply('cycleIndex', 65)), 'invalid_cycle');
      final pool = List<Object?>.from(
        (json['supply'] as Map<String, Object?>)['remainingPool'] as List,
      );
      expect(
        codeOf(withSupply('remainingPool', pool.reversed.toList())),
        isNot('accepted'),
      );
      expect(
        codeOf(withSupply('recentShapes', const <Object?>[])),
        isNot('accepted'),
      );
    });
    test('hash covers the adaptive supply', () {
      final s = parseTournamentDynamicFunState(json, initial: true);
      final (_, moved) = _play(s, 1);
      expect(
        tournamentDynamicFunStateHash(moved),
        isNot(tournamentDynamicFunStateHash(s)),
      );
    });
  });
}
