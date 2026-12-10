import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  group('generatePracticeAdaptiveChallenge', () {
    test('same seed yields identical initial state', () {
      final a = generatePracticeAdaptiveChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 11,
        variant: PracticeAdaptiveVariant.standard,
      ) as PracticeAdaptiveChallenge;
      final b = generatePracticeAdaptiveChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 11,
        variant: PracticeAdaptiveVariant.standard,
      ) as PracticeAdaptiveChallenge;
      expect(a.state.toJson(), b.state.toJson());
      expect(a.generatorVersion, kPracticeAdaptiveGeneratorV1);
      expect(a.state.moveLimit, 25);
      expect(a.state.offers, hasLength(3));
    });

    test('dense variant uses distinct identity and occupancy', () {
      final std = generatePracticeAdaptiveChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 5,
        variant: PracticeAdaptiveVariant.standard,
      ) as PracticeAdaptiveChallenge;
      final dense = generatePracticeAdaptiveChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 5,
        variant: PracticeAdaptiveVariant.denseSetup,
      ) as PracticeAdaptiveChallenge;
      expect(dense.generatorVersion, kPracticeAdaptiveDenseGeneratorV1);
      expect(dense.balance.occupiedCount, 12);
      expect(std.balance.occupiedCount, 10);
      expect(std.state.toJson(), isNot(equals(dense.state.toJson())));
    });

    test('does not mutate fixed practice-combo identity', () {
      final fixed = generatePracticeComboChallenge(
        difficulty: DifficultyProfile.medium,
        seed: 9,
      ) as PracticeComboChallenge;
      final adaptive = generatePracticeAdaptiveChallenge(
        difficulty: DifficultyProfile.medium,
        seed: 9,
        variant: PracticeAdaptiveVariant.standard,
      ) as PracticeAdaptiveChallenge;
      expect(fixed.generatorVersion, kPracticeComboGeneratorV1);
      expect(adaptive.generatorVersion, isNot(fixed.generatorVersion));
    });
  });

  group('applyPracticeAdaptiveMove', () {
    test('replaces only the consumed offer and preserves the other two', () {
      final challenge = generatePracticeAdaptiveChallenge(
        difficulty: DifficultyProfile.easy,
        seed: 21,
        variant: PracticeAdaptiveVariant.standard,
      ) as PracticeAdaptiveChallenge;
      final state = challenge.state;
      late MoveApplied applied;
      late int offer;
      Coordinate? tap;
      for (var o = 0; o < 3 && tap == null; o++) {
        for (var r = 0; r < state.boardSize && tap == null; r++) {
          for (var c = 0; c < state.boardSize; c++) {
            if (state.cells[r][c] != null) continue;
            if (state.blocked.any((b) => b.row == r && b.column == c)) continue;
            final result = applyPracticeAdaptiveMove(
              state,
              Move(
                offerIndex: o,
                tap: Coordinate(row: r, column: c),
              ),
              sessionSeed: 21,
            );
            if (result is MoveApplied) {
              applied = result;
              offer = o;
              tap = Coordinate(row: r, column: c);
              break;
            }
          }
        }
      }
      expect(tap, isNotNull);
      for (var i = 0; i < 3; i++) {
        if (i == offer) continue;
        expect(applied.finalState.offers[i], state.offers[i]);
      }
      expect(applied.finalState.offers[offer], isA<OfferLive>());
      expect(
        applied.finalState.futurePieces.length,
        state.futurePieces.length - 1,
      );
    });

    test('same seed and move sequence is deterministic', () {
      MoveApplied play(int seed) {
        var state = (generatePracticeAdaptiveChallenge(
          difficulty: DifficultyProfile.easy,
          seed: seed,
          variant: PracticeAdaptiveVariant.denseSetup,
        ) as PracticeAdaptiveChallenge).state;
        MoveApplied? last;
        for (var turn = 0; turn < 3; turn++) {
          outer:
          for (var o = 0; o < 3; o++) {
            for (var r = 0; r < state.boardSize; r++) {
              for (var c = 0; c < state.boardSize; c++) {
                if (state.cells[r][c] != null) continue;
                if (state.blocked.any((b) => b.row == r && b.column == c)) {
                  continue;
                }
                final result = applyPracticeAdaptiveMove(
                  state,
                  Move(
                    offerIndex: o,
                    tap: Coordinate(row: r, column: c),
                  ),
                  sessionSeed: seed,
                  variant: PracticeAdaptiveVariant.denseSetup,
                );
                if (result is MoveApplied) {
                  last = result;
                  state = result.finalState;
                  break outer;
                }
              }
            }
          }
        }
        expect(last, isNotNull);
        return last!;
      }

      final a = play(77);
      final b = play(77);
      expect(a.finalState.toJson(), b.finalState.toJson());
      expect(a.scoreDelta, b.scoreDelta);
      expect(a.comboCount, b.comboCount);
    });

    test('exact move budget and no specials', () {
      final challenge = generatePracticeAdaptiveChallenge(
        difficulty: DifficultyProfile.hard,
        seed: 3,
        variant: PracticeAdaptiveVariant.denseSetup,
      ) as PracticeAdaptiveChallenge;
      expect(challenge.state.moveLimit, 20);
      expect(challenge.state.futurePieces.length, 19);
      expect(challenge.balance.obstacleCount, 4);
      for (final offer in challenge.state.offers) {
        expect(offer, isA<OfferLive>());
      }
    });

    test('legacy gen-001.v1 applyMove remains deterministic', () {
      final legacy = generateChallenge(
        ChallengeGenerationConfig.profile(DifficultyProfile.easy),
        42,
      ) as GeneratedChallenge;
      late Move move;
      late MoveApplied first;
      var found = false;
      for (var o = 0; o < 3 && !found; o++) {
        for (var r = 0; r < 5 && !found; r++) {
          for (var c = 0; c < 5; c++) {
            if (legacy.state.cells[r][c] != null) continue;
            move = Move(
              offerIndex: o,
              tap: Coordinate(row: r, column: c),
            );
            final result = applyMove(legacy.state, move);
            if (result is MoveApplied) {
              first = result;
              found = true;
              break;
            }
          }
        }
      }
      expect(found, isTrue);
      final second = applyMove(legacy.state, move) as MoveApplied;
      expect(second.finalState.toJson(), first.finalState.toJson());
      expect(second.scoreDelta, first.scoreDelta);
    });
  });
}
