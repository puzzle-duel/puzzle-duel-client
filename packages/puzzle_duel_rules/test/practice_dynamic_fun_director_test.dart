import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  group('generatePracticeDynamicFunChallenge', () {
    test('same seed yields identical initial state and supply', () {
      final a = generatePracticeDynamicFunChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 11,
      ) as PracticeDynamicFunChallenge;
      final b = generatePracticeDynamicFunChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 11,
      ) as PracticeDynamicFunChallenge;
      expect(a.state.toJson(), b.state.toJson());
      expect(a.supply.toJson(), b.supply.toJson());
      expect(a.generatorVersion, kPracticeDynamicFunGeneratorV1);
      expect(a.balanceLabel, kPracticeDynamicFunBalanceV1);
      expect(a.state.moveLimit, 25);
      expect(a.balance.occupiedCount, 10);
      expect(a.balance.obstacleCount, 1);
    });

    test('does not mutate A/B/C/D identities', () {
      const seed = 9;
      final legacy = generateChallenge(
        ChallengeGenerationConfig.profile(DifficultyProfile.medium),
        seed,
      ) as GeneratedChallenge;
      final fixed = generatePracticeComboChallenge(
        difficulty: DifficultyProfile.medium,
        seed: seed,
      ) as PracticeComboChallenge;
      final adaptive = generatePracticeAdaptiveChallenge(
        difficulty: DifficultyProfile.medium,
        seed: seed,
      ) as PracticeAdaptiveChallenge;
      final fun = generatePracticeDynamicFunChallenge(
        difficulty: DifficultyProfile.medium,
        seed: seed,
      ) as PracticeDynamicFunChallenge;
      expect(legacy.generatorVersion.id, 'gen-001.v1');
      expect(fixed.generatorVersion, kPracticeComboGeneratorV1);
      expect(adaptive.generatorVersion, kPracticeAdaptiveGeneratorV1);
      expect(fun.generatorVersion, kPracticeDynamicFunGeneratorV1);
      expect(fun.state.toJson(), isNot(equals(adaptive.state.toJson())));
      expect(fun.state.toJson(), isNot(equals(fixed.state.toJson())));
    });

    test('exact budgets and no specials', () {
      for (final d in DifficultyProfile.values) {
        final c = generatePracticeDynamicFunChallenge(
          difficulty: d,
          seed: 3,
        ) as PracticeDynamicFunChallenge;
        final expected = PracticeComboBalanceProfile.of(d);
        expect(c.state.moveLimit, expected.moveLimit);
        expect(c.state.boardSize, expected.boardSize);
        expect(c.state.futurePieces.length, expected.moveLimit - 1);
        expect(c.state.offers, hasLength(3));
        for (final offer in c.state.offers) {
          expect(offer, isA<OfferLive>());
        }
      }
    });
  });

  group('permutation pool', () {
    test('every complete pool contains all 12 unique pieces', () {
      for (var cycle = 0; cycle < 5; cycle++) {
        final pool = buildDynamicFunPermutationPool(
          sessionSeed: 42,
          cycleIndex: cycle,
        );
        expect(pool, hasLength(12));
        final keys = {
          for (final p in pool) '${p.shape.wire}/${p.direction.wire}',
        };
        expect(keys, hasLength(12));
        for (final shape in Shape.values) {
          expect(pool.where((p) => p.shape == shape), hasLength(4));
        }
        for (final dir in Direction.values) {
          expect(pool.where((p) => p.direction == dir), hasLength(3));
        }
      }
    });

    test('selection respects remaining inventory without reroll', () {
      final challenge = generatePracticeDynamicFunChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 21,
      ) as PracticeDynamicFunChallenge;
      var supply = challenge.supply;
      final before = [...supply.remainingPool];
      expect(before, isNotEmpty);

      final state = challenge.state;
      final dist = computePracticeDynamicFunDistribution(
        settled: state,
        supply: supply,
        fillOfferIndex: 0,
      );
      expect(dist.pieces, before);
      for (final piece in dist.pieces) {
        expect(before.contains(piece), isTrue);
      }
      // Weights only over remaining inventory.
      expect(dist.pieceWeights, hasLength(before.length));
    });
  });

  group('owner color rotation regressions', () {
    test('1 green-dominated recent supply boosts purple when comparable', () {
      final state = _comparableGreenPurpleBoard();
      final pool = [
        Piece(shape: Shape.circle, direction: Direction.up),
        Piece(shape: Shape.circle, direction: Direction.down),
        Piece(shape: Shape.diamond, direction: Direction.up),
        Piece(shape: Shape.diamond, direction: Direction.down),
        Piece(shape: Shape.triangle, direction: Direction.left),
      ];
      final supply = PracticeDynamicFunSupply(
        sessionSeed: 100,
        cycleIndex: 0,
        remainingPool: pool,
        recentShapes: [
          Shape.circle,
          Shape.circle,
          Shape.circle,
          Shape.circle,
          Shape.circle,
          Shape.diamond,
        ],
        generatedCount: 6,
      );
      final dist = computePracticeDynamicFunDistribution(
        settled: state,
        supply: supply,
        fillOfferIndex: 0,
      );
      expect(
        dist.shapeProbability(Shape.diamond),
        greaterThan(dist.shapeProbability(Shape.circle)),
        reason: 'purple should beat green under green fatigue + comparable dens',
      );
    });

    test('2 purple-dominated recent supply boosts yellow when competitive', () {
      final state = _comparablePurpleYellowBoard();
      final pool = [
        Piece(shape: Shape.diamond, direction: Direction.up),
        Piece(shape: Shape.diamond, direction: Direction.down),
        Piece(shape: Shape.triangle, direction: Direction.up),
        Piece(shape: Shape.triangle, direction: Direction.down),
        Piece(shape: Shape.circle, direction: Direction.left),
      ];
      final supply = PracticeDynamicFunSupply(
        sessionSeed: 101,
        cycleIndex: 0,
        remainingPool: pool,
        recentShapes: [
          Shape.diamond,
          Shape.diamond,
          Shape.diamond,
          Shape.diamond,
          Shape.diamond,
          Shape.triangle,
        ],
        generatedCount: 6,
      );
      final dist = computePracticeDynamicFunDistribution(
        settled: state,
        supply: supply,
        fillOfferIndex: 0,
      );
      expect(
        dist.shapeProbability(Shape.triangle),
        greaterThan(dist.shapeProbability(Shape.diamond)),
        reason: 'yellow should beat purple under purple fatigue',
      );
    });

    test('3 setup-only alternative color remains eligible', () {
      final state = _setupOnlyYellowBoard();
      final pool = [
        Piece(shape: Shape.circle, direction: Direction.up),
        Piece(shape: Shape.triangle, direction: Direction.right),
        Piece(shape: Shape.triangle, direction: Direction.left),
      ];
      final supply = PracticeDynamicFunSupply(
        sessionSeed: 102,
        cycleIndex: 0,
        remainingPool: pool,
        recentShapes: [Shape.circle, Shape.circle],
        generatedCount: 2,
      );
      final dist = computePracticeDynamicFunDistribution(
        settled: state,
        supply: supply,
        fillOfferIndex: 0,
      );
      expect(dist.weightForShape(Shape.triangle), greaterThan(0));
      expect(dist.shapeProbability(Shape.triangle), greaterThan(0.05));
    });

    test('4 three comparable colors do not collapse to one', () {
      final state = _threeColorComparableBoard();
      final pool = [
        for (final shape in Shape.values)
          for (final dir in [Direction.up, Direction.down])
            Piece(shape: shape, direction: dir),
      ];
      final supply = PracticeDynamicFunSupply(
        sessionSeed: 103,
        cycleIndex: 0,
        remainingPool: pool,
        recentShapes: const [],
        generatedCount: 0,
      );
      final dist = computePracticeDynamicFunDistribution(
        settled: state,
        supply: supply,
        fillOfferIndex: 0,
      );
      for (final shape in Shape.values) {
        expect(
          dist.shapeProbability(shape),
          lessThan(0.7),
          reason: '${shape.wire} must not monopolize',
        );
        expect(dist.shapeProbability(shape), greaterThan(0.08));
      }
    });
  });

  group('applyPracticeDynamicFunMove contracts', () {
    test('5 limited inventory selection never invents pieces', () {
      final challenge = generatePracticeDynamicFunChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 44,
      ) as PracticeDynamicFunChallenge;
      var state = challenge.state;
      var supply = challenge.supply.copyWith(
        remainingPool: [
          Piece(shape: Shape.circle, direction: Direction.up),
          Piece(shape: Shape.diamond, direction: Direction.left),
        ],
      );
      final allowed = {
        for (final p in supply.remainingPool) '${p.shape.wire}/${p.direction.wire}',
      };
      final legal = _firstLegal(state);
      expect(legal, isNotNull);
      final beforeOffers = [...state.offers];
      final outcome = applyPracticeDynamicFunMove(
        state,
        legal!,
        supply: supply,
      );
      expect(outcome.result, isA<MoveApplied>());
      final applied = outcome.result as MoveApplied;
      final fill = legal.offerIndex;
      final filled = applied.finalState.offers[fill] as OfferLive;
      expect(
        allowed.contains('${filled.piece.shape.wire}/${filled.piece.direction.wire}'),
        isTrue,
      );
      for (var i = 0; i < 3; i++) {
        if (i == fill) continue;
        expect(applied.finalState.offers[i], beforeOffers[i]);
      }
    });

    test('7 only consumed offer changes', () {
      final challenge = generatePracticeDynamicFunChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 21,
      ) as PracticeDynamicFunChallenge;
      final state = challenge.state;
      final legal = _firstLegal(state)!;
      final outcome = applyPracticeDynamicFunMove(
        state,
        legal,
        supply: challenge.supply,
      );
      final applied = outcome.result as MoveApplied;
      for (var i = 0; i < 3; i++) {
        if (i == legal.offerIndex) continue;
        expect(applied.finalState.offers[i], state.offers[i]);
      }
      expect(applied.finalState.offers[legal.offerIndex], isA<OfferLive>());
    });

    test('8 rejected move leaves supply history and pool unchanged', () {
      final challenge = generatePracticeDynamicFunChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 21,
      ) as PracticeDynamicFunChallenge;
      final state = challenge.state;
      final supplyBefore = challenge.supply.toJson();
      // Tap an occupied / blocked cell to force reject/unsafe.
      Coordinate? occupied;
      outer:
      for (var r = 0; r < state.boardSize; r++) {
        for (var c = 0; c < state.boardSize; c++) {
          if (state.cells[r][c] != null) {
            occupied = Coordinate(row: r, column: c);
            break outer;
          }
        }
      }
      expect(occupied, isNotNull);
      final outcome = applyPracticeDynamicFunMove(
        state,
        Move(offerIndex: 0, tap: occupied!),
        supply: challenge.supply,
      );
      expect(outcome.result, isNot(isA<MoveApplied>()));
      expect(outcome.supply.toJson(), supplyBefore);
    });

    test('6/9/10 cross-pool + replay determinism', () {
      PracticeDynamicFunApplyResult play(int seed) {
        final challenge = generatePracticeDynamicFunChallenge(
          difficulty: DifficultyProfile.easy,
          seed: seed,
        ) as PracticeDynamicFunChallenge;
        var state = challenge.state;
        var supply = challenge.supply;
        // Drain most of the first pool to force a cycle transition.
        PracticeDynamicFunApplyResult? last;
        for (var turn = 0; turn < 12; turn++) {
          final move = _firstLegal(state);
          if (move == null) break;
          last = applyPracticeDynamicFunMove(state, move, supply: supply);
          if (last.result is! MoveApplied) break;
          final applied = last.result as MoveApplied;
          state = applied.finalState;
          supply = last.supply;
        }
        expect(last, isNotNull);
        return last!;
      }

      final a = play(77);
      final b = play(77);
      final aApplied = a.result as MoveApplied;
      final bApplied = b.result as MoveApplied;
      expect(aApplied.finalState.toJson(), bApplied.finalState.toJson());
      expect(a.supply.toJson(), b.supply.toJson());
      expect(aApplied.comboCount, bApplied.comboCount);
      expect(aApplied.scoreDelta, bApplied.scoreDelta);
    });

    test('11/12 no specials; combo counting unchanged vs plain applyMove', () {
      final challenge = generatePracticeDynamicFunChallenge(
        difficulty: DifficultyProfile.medium,
        seed: 8,
      ) as PracticeDynamicFunChallenge;
      final state = challenge.state;
      final move = _firstLegal(state)!;
      final plain = applyMove(state, move);
      final fun = applyPracticeDynamicFunMove(
        state,
        move,
        supply: challenge.supply,
      );
      expect(plain, isA<MoveApplied>());
      expect(fun.result, isA<MoveApplied>());
      final p = plain as MoveApplied;
      final f = fun.result as MoveApplied;
      expect(f.comboCount, p.comboCount);
      expect(f.cascadeDepth, p.cascadeDepth);
      expect(f.scoreDelta, p.scoreDelta);
      expect(f.waves.length, p.waves.length);
      for (var i = 0; i < f.waves.length; i++) {
        expect(f.waves[i].matchGroupCount, p.waves[i].matchGroupCount);
      }
    });
  });
}

Move? _firstLegal(GameState state) {
  for (var o = 0; o < 3; o++) {
    if (!state.offers[o].isSelectable) continue;
    for (var r = 0; r < state.boardSize; r++) {
      for (var c = 0; c < state.boardSize; c++) {
        if (state.cells[r][c] != null) continue;
        if (state.blocked.any((b) => b.row == r && b.column == c)) continue;
        final move = Move(offerIndex: o, tap: Coordinate(row: r, column: c));
        if (applyMove(state, move) is MoveApplied) return move;
      }
    }
  }
  return null;
}

final _cUp = Piece(shape: Shape.circle, direction: Direction.up);
final _dUp = Piece(shape: Shape.diamond, direction: Direction.up);
final _tUp = Piece(shape: Shape.triangle, direction: Direction.up);
final _cDown = Piece(shape: Shape.circle, direction: Direction.down);
final _dDown = Piece(shape: Shape.diamond, direction: Direction.down);
final _tDown = Piece(shape: Shape.triangle, direction: Direction.down);

List<List<Piece?>> _empty(int size) => [
      for (var r = 0; r < size; r++)
        [for (var c = 0; c < size; c++) null as Piece?],
    ];

GameState _board({
  required List<List<Piece?>> cells,
  required List<Piece> offers,
  int size = 5,
  int moveLimit = 25,
}) {
  return parseInitialGameState({
    'rulesVersion': 'core-001.v2',
    'boardSize': size,
    'moveLimit': moveLimit,
    'blocked': const <Object?>[],
    'cells': [
      for (final row in cells)
        [for (final cell in row) cell?.toJson()],
    ],
    'offers': [for (final piece in offers) piece.toJson()],
    'futurePieces': [
      for (var i = 0; i < moveLimit - 1; i++) _tUp.toJson(),
    ],
    'turnsUsed': 0,
    'score': 0,
    'status': 'in_progress',
  });
}

/// Green≈6, purple≈5 with open near-match extensions for both (no initial 3+).
GameState _comparableGreenPurpleBoard() {
  final cells = _empty(5);
  // Green length-2 runs with empty extensions (6 stones).
  cells[0][0] = _cDown;
  cells[0][1] = _cDown; // extend left/right via empty [0][2]
  cells[2][0] = _cUp;
  cells[3][0] = _cUp; // extend via empty [1][0] or [4][0]
  cells[4][3] = _cDown;
  cells[4][4] = _cUp;
  // Purple length-2 runs (5 stones).
  cells[0][3] = _dDown;
  cells[0][4] = _dDown;
  cells[2][2] = _dUp;
  cells[3][2] = _dUp;
  cells[4][1] = _dDown;
  return _board(
    cells: cells,
    offers: [_tUp, _cUp, _dUp],
  );
}

GameState _comparablePurpleYellowBoard() {
  final cells = _empty(5);
  // Purple ≈5
  cells[0][0] = _dDown;
  cells[0][1] = _dDown;
  cells[2][0] = _dUp;
  cells[3][0] = _dUp;
  cells[4][3] = _dDown;
  // Yellow ≈5
  cells[0][3] = _tDown;
  cells[0][4] = _tDown;
  cells[2][2] = _tUp;
  cells[3][2] = _tUp;
  cells[4][1] = _tDown;
  return _board(
    cells: cells,
    offers: [_cUp, _dUp, _tUp],
  );
}

GameState _setupOnlyYellowBoard() {
  final cells = _empty(5);
  // Green has an immediate 2-run ready for clear with circle.
  cells[0][0] = _cDown;
  cells[0][1] = _cDown;
  // Yellow has only a single stone + empty neighbors (setup, not immediate 3).
  cells[3][3] = _tUp;
  return _board(
    cells: cells,
    offers: [_dUp, _cUp, _tDown],
  );
}

GameState _threeColorComparableBoard() {
  final cells = _empty(5);
  cells[0][0] = _cDown;
  cells[0][1] = _cDown;
  cells[1][3] = _dDown;
  cells[1][4] = _dDown;
  cells[3][0] = _tDown;
  cells[3][1] = _tDown;
  cells[4][3] = _cUp;
  cells[2][2] = _dUp;
  cells[4][4] = _tUp;
  return _board(
    cells: cells,
    offers: [_cUp, _dUp, _tUp],
  );
}
