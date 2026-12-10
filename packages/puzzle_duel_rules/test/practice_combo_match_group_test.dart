import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  group('scanMatchGroups', () {
    test('single horizontal match is one group', () {
      final cells = _empty(5);
      cells[0][0] = _c;
      cells[0][1] = _c;
      cells[0][2] = _c;
      final scan = scanMatchGroups(cells);
      expect(scan.matchGroupCount, 1);
      expect(scan.cleared.length, 3);
    });

    test('two disjoint groups count independently even when adjacent', () {
      final cells = _empty(6);
      cells[0][0] = _c;
      cells[0][1] = _c;
      cells[0][2] = _c;
      cells[0][3] = _d;
      cells[0][4] = _d;
      cells[0][5] = _d;
      final scan = scanMatchGroups(cells);
      expect(scan.matchGroupCount, 2);
      expect(scan.cleared.length, 6);
    });

    test('overlapping cross runs merge into one group', () {
      final cells = _empty(5);
      cells[1][0] = _c;
      cells[1][1] = _c;
      cells[1][2] = _c;
      cells[0][1] = _c;
      cells[2][1] = _c;
      final scan = scanMatchGroups(cells);
      expect(scan.matchGroupCount, 1);
      expect(scan.cleared.length, 5);
    });

    test('adjacent independent vertical groups are not merged by touch', () {
      final cells = _empty(5);
      cells[0][0] = _c;
      cells[1][0] = _c;
      cells[2][0] = _c;
      cells[0][1] = _d;
      cells[1][1] = _d;
      cells[2][1] = _d;
      final scan = scanMatchGroups(cells);
      expect(scan.matchGroupCount, 2);
      expect(scan.cleared.length, 6);
    });
  });

  group('MoveApplied comboCount', () {
    test('single match wave yields comboCount 1 and cascadeDepth 1', () {
      final state = _board(
        size: 5,
        moveLimit: 5,
        cells: [
          [null, null, null, null, null],
          [null, _c, _c, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
        ],
        offers: [_rightCircle, _upDiamond, _leftTriangle],
      );
      final applied = applyMove(
        state,
        Move(offerIndex: 0, tap: Coordinate(row: 1, column: 0)),
      ) as MoveApplied;
      expect(applied.cascadeDepth, 1);
      expect(applied.waves.single.matchGroupCount, 1);
      expect(applied.comboCount, 1);
      expect(applied.cumulativeComboByWave, [1]);
      expect(applied.scoreDelta, 300);
    });

    test('clearMatches exposes independent group count for a wave board', () {
      // Mid-cascade boards may contain multiple disjoint groups. Initial
      // states forbid unresolved matches, so this asserts the scan contract
      // that resolution copies into WaveResult.matchGroupCount.
      final cells = _empty(6);
      cells[0][0] = _c;
      cells[0][1] = _c;
      cells[0][2] = _c;
      cells[2][3] = _d;
      cells[2][4] = _d;
      cells[2][5] = _d;
      final cleared = clearMatches(cells);
      expect(cleared.matchGroupCount, 2);
      expect(cleared.uniqueClearedCount, 6);
    });

    test('comboCount equals sum of per-wave matchGroupCount', () {
      // Search a small seed window on the Practice generator for a multi-wave
      // clear and assert reward accumulation identity.
      MoveApplied? sample;
      for (var seed = 0; seed < 400 && sample == null; seed++) {
        final gen = generatePracticeComboChallenge(
          difficulty: DifficultyProfile.easy,
          seed: seed,
          maxCandidates: 3,
          legalProbeBudget: 60,
        );
        if (gen is! PracticeComboChallenge) continue;
        final state = gen.state;
        for (var o = 0; o < 3 && sample == null; o++) {
          for (var r = 0; r < state.boardSize && sample == null; r++) {
            for (var c = 0; c < state.boardSize; c++) {
              if (state.cells[r][c] != null) continue;
              if (state.blocked.any((b) => b.row == r && b.column == c)) {
                continue;
              }
              final result = applyMove(
                state,
                Move(
                  offerIndex: o,
                  tap: Coordinate(row: r, column: c),
                ),
              );
              if (result is MoveApplied && result.cascadeDepth >= 1) {
                sample = result;
                break;
              }
            }
          }
        }
      }
      expect(sample, isNotNull);
      final applied = sample!;
      expect(
        applied.comboCount,
        applied.waves.fold<int>(0, (a, w) => a + w.matchGroupCount),
      );
      expect(applied.cumulativeComboByWave.length, applied.waves.length);
      expect(applied.cumulativeComboByWave.last, applied.comboCount);
      expect(applied.cascadeDepth, applied.waves.length);
      for (final wave in applied.waves) {
        expect(wave.matchGroupCount, greaterThanOrEqualTo(1));
      }
    });

    test('rejected move grants no combo credit', () {
      final state = _board(
        size: 5,
        moveLimit: 5,
        cells: [
          [_c, null, null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
        ],
        offers: [_rightCircle, _upDiamond, _leftTriangle],
      );
      final result = applyMove(
        state,
        Move(offerIndex: 0, tap: Coordinate(row: 0, column: 0)),
      );
      expect(result, isA<MoveRejected>());
    });

    test('no-match move yields empty waves and comboCount 0', () {
      final state = _board(
        size: 5,
        moveLimit: 5,
        cells: [
          [null, null, null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
        ],
        offers: [_rightCircle, _upDiamond, _leftTriangle],
      );
      final applied = applyMove(
        state,
        Move(offerIndex: 0, tap: Coordinate(row: 2, column: 2)),
      ) as MoveApplied;
      expect(applied.waves, isEmpty);
      expect(applied.comboCount, 0);
      expect(applied.cascadeDepth, 0);
      expect(applied.cumulativeComboByWave, isEmpty);
    });

    test('combo resets between accepted moves', () {
      final firstState = _board(
        size: 5,
        moveLimit: 5,
        cells: [
          [null, null, null, null, null],
          [null, _c, _c, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
          [null, null, null, null, null],
        ],
        offers: [_rightCircle, _upDiamond, _leftTriangle],
      );
      final first = applyMove(
        firstState,
        Move(offerIndex: 0, tap: Coordinate(row: 1, column: 0)),
      ) as MoveApplied;
      expect(first.comboCount, 1);
      final second = applyMove(
        first.finalState,
        Move(offerIndex: 0, tap: Coordinate(row: 3, column: 3)),
      ) as MoveApplied;
      expect(second.comboCount, 0);
      expect(second.cascadeDepth, 0);
    });
  });

  group('practice combo generator', () {
    test('same seed yields identical boards', () {
      final a = generatePracticeComboChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 42,
      );
      final b = generatePracticeComboChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 42,
      );
      expect(a, isA<PracticeComboChallenge>());
      expect(b, isA<PracticeComboChallenge>());
      final left = a as PracticeComboChallenge;
      final right = b as PracticeComboChallenge;
      expect(left.state.toJson(), right.state.toJson());
      expect(left.generatorVersion, kPracticeComboGeneratorV1);
      expect(left.balanceLabel, kPracticeComboBalanceV1);
      expect(left.state.moveLimit, 25);
      expect(left.state.offers.length, 3);
      expect(left.state.futurePieces.length, 24);
    });

    test('all difficulties produce valid initial states', () {
      for (final profile in DifficultyProfile.values) {
        final result = generatePracticeComboChallenge(
          difficulty: profile,
          seed: 7,
        );
        expect(result, isA<PracticeComboChallenge>(), reason: profile.wire);
        final challenge = result as PracticeComboChallenge;
        expect(challenge.state.status, GameStatus.inProgress);
        expect(challenge.state.offers.length, 3);
        expect(findMatches(challenge.state.cells), isEmpty);
        expect(challenge.balance.moveLimit, challenge.state.moveLimit);
        expect(
          challenge.state.futurePieces.length,
          challenge.balance.moveLimit - 1,
        );
      }
    });

    test('legacy gen-001.v1 remains unchanged for same seed', () {
      final legacy = generateChallenge(
        ChallengeGenerationConfig.profile(DifficultyProfile.easy),
        99,
      ) as GeneratedChallenge;
      final practice = generatePracticeComboChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 99,
      ) as PracticeComboChallenge;
      expect(legacy.generatorVersion, GeneratorVersion.gen001V1);
      expect(practice.generatorVersion, isNot(legacy.generatorVersion.id));
      expect(legacy.state.moveLimit, 15);
      expect(practice.state.moveLimit, 25);
      expect(legacy.state.toJson(), isNot(equals(practice.state.toJson())));
    });

    test('no specials and exact three offers', () {
      final challenge = generatePracticeComboChallenge(
        difficulty: DifficultyProfile.medium,
        seed: 3,
      ) as PracticeComboChallenge;
      expect(challenge.state.moveLimit, 22);
      expect(challenge.state.offers, hasLength(3));
      for (final offer in challenge.state.offers) {
        expect(offer, isA<OfferLive>());
      }
    });
  });
}

final _c = Piece(shape: Shape.circle, direction: Direction.down);
final _d = Piece(shape: Shape.diamond, direction: Direction.down);
final _rightCircle = Piece(shape: Shape.circle, direction: Direction.right);
final _upDiamond = Piece(shape: Shape.diamond, direction: Direction.up);
final _leftTriangle = Piece(shape: Shape.triangle, direction: Direction.left);

List<List<Piece?>> _empty(int size) => [
  for (var r = 0; r < size; r++)
    [for (var c = 0; c < size; c++) null as Piece?],
];

GameState _board({
  required int size,
  required int moveLimit,
  required List<List<Piece?>> cells,
  required List<Piece> offers,
}) {
  return parseInitialGameState({
    'rulesVersion': 'core-001.v2',
    'boardSize': size,
    'moveLimit': moveLimit,
    'blocked': const <Object?>[],
    'cells': [
      for (final row in cells) [for (final cell in row) cell?.toJson()],
    ],
    'offers': [for (final piece in offers) piece.toJson()],
    'futurePieces': [
      for (var i = 0; i < moveLimit - 1; i++) _leftTriangle.toJson(),
    ],
    'turnsUsed': 0,
    'score': 0,
    'status': 'in_progress',
  });
}
