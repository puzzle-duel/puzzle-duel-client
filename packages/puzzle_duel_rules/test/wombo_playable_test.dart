import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  test('generator is deterministic and starts with no 4+ group', () {
    final first = generateWomboChallenge(42);
    final second = generateWomboChallenge(42);
    expect(first, isA<WomboGenerated>());
    expect(second, isA<WomboGenerated>());
    final a = (first as WomboGenerated).challenge;
    final b = (second as WomboGenerated).challenge;
    expect(a.state.toJson(), b.state.toJson());
    expect(scanWomboGroups(a.state.cells).foundGroup, isFalse);
    expect(a.state.boardSize, 8);
    expect(a.state.offers, hasLength(3));
    expect(a.profile.id, WomboPlayableCandidate.defaultProfile.id);
  });

  test('offer stream is independent of board retries and deterministic', () {
    expect(womboOfferStream(7, count: 12), womboOfferStream(7, count: 12));
    expect(womboOfferStream(7, count: 6), isNot(womboOfferStream(8, count: 6)));
  });

  test('candidate profiles stay configurable and do not lock phase1', () {
    expect(WomboRulesetConfig.phase1.initialMoveCount.isUnresolved, isTrue);
    expect(WomboRulesetConfig.phase1.generatorParameters.isUnresolved, isTrue);
    expect(
      WomboPlayableCandidate.opportunityProfiles.length +
          WomboPlayableCandidate.chainProfiles.length,
      greaterThanOrEqualTo(6),
    );
    for (final profile in WomboPlayableCandidate.profiles) {
      final generated = generateWomboChallenge(11, profile: profile);
      expect(generated, isA<WomboGenerated>());
      final challenge = (generated as WomboGenerated).challenge;
      final state = challenge.state;
      expect(state.blocked, hasLength(profile.obstacleCount));
      final occupied = state.cells
          .expand((row) => row)
          .where((cell) => cell != null)
          .length;
      expect(occupied, profile.occupiedCount);
      expect(scanWomboGroups(state.cells).foundGroup, isFalse);
      if (profile.layout == WomboGeneratorLayout.nearGroups ||
          profile.layout == WomboGeneratorLayout.chainGroups) {
        expect(
          challenge.metrics.completingCells,
          greaterThanOrEqualTo(profile.minCompletingCells),
        );
        expect(
          challenge.metrics.regions,
          greaterThanOrEqualTo(profile.minOpportunityRegions),
        );
        expect(challenge.metrics.completingCells, greaterThanOrEqualTo(2));
      }
      if (profile.layout == WomboGeneratorLayout.chainGroups) {
        final preview = previewWomboChains(challenge.state);
        expect(preview.explodingMoves, greaterThan(0));
      }
    }
  });

  test('opportunity profiles are deterministic and keep several choices', () {
    for (final profile in [
      ...WomboPlayableCandidate.opportunityProfiles,
      ...WomboPlayableCandidate.chainProfiles,
    ]) {
      final first = generateWomboChallenge(21, profile: profile);
      final second = generateWomboChallenge(21, profile: profile);
      expect(first, isA<WomboGenerated>());
      expect(second, isA<WomboGenerated>());
      expect(
        (first as WomboGenerated).challenge.state.toJson(),
        (second as WomboGenerated).challenge.state.toJson(),
      );
      expect(
        first.challenge.metrics.legalEmpties,
        greaterThanOrEqualTo(profile.minLegalEmpties),
      );
    }
  });

  test('v5 extends bonus beyond six waves without changing v4', () {
    final legacy = WomboPlayableCandidate.finalRuleset();
    final extended = WomboPlayableCandidate.finalRuleset(extendedBonus: true);
    expect(extended.rulesetId, kWomboExtendedRulesetId);
    expect(extended.generatorId, legacy.generatorId);
    for (var waves = 0; waves <= 13; waves++) {
      final expected = waves < 4 ? 0 : waves - 3;
      expect(
        WomboPlayableCandidate.bonusMovesForWaves(waves, extended),
        expected,
      );
      expect(
        WomboPlayableCandidate.bonusMovesForWaves(waves, legacy),
        expected > 3 ? 3 : expected,
      );
    }
  });

  test('bonus moves use the candidate thresholds once per player move', () {
    expect(
      WomboPlayableCandidate.bonusMovesForWaves(
        3,
        WomboPlayableCandidate.rulesetFor(
          WomboPlayableCandidate.defaultProfile,
        ),
      ),
      0,
    );
    expect(
      WomboPlayableCandidate.bonusMovesForWaves(
        4,
        WomboPlayableCandidate.rulesetFor(
          WomboPlayableCandidate.defaultProfile,
        ),
      ),
      1,
    );
    expect(
      WomboPlayableCandidate.bonusMovesForWaves(
        5,
        WomboPlayableCandidate.rulesetFor(
          WomboPlayableCandidate.defaultProfile,
        ),
      ),
      2,
    );
    expect(
      WomboPlayableCandidate.bonusMovesForWaves(
        6,
        WomboPlayableCandidate.rulesetFor(
          WomboPlayableCandidate.defaultProfile,
        ),
      ),
      3,
    );
    expect(WomboPlayableCandidate.comboLevel(4), 'Efsane');
    expect(WomboPlayableCandidate.comboLevel(6), 'Durdurulamaz');
  });

  test('replay of the same seed and moves matches a live play', () {
    final play = startWomboPlay(99);
    Move? chosen;
    outer:
    for (var offer = 0; offer < 3; offer++) {
      for (var row = 0; row < 8; row++) {
        for (var column = 0; column < 8; column++) {
          final move = Move(
            offerIndex: offer,
            tap: Coordinate(row: row, column: column),
          );
          final applied = applyWomboPlayMove(play, move);
          if (applied is WomboPlayMoveApplied) {
            chosen = move;
            break outer;
          }
        }
      }
    }
    expect(chosen, isNotNull);
    final live = applyWomboPlayMove(play, chosen!) as WomboPlayMoveApplied;
    final replay = replayWomboMoves(99, [chosen]);
    expect(replay.ok, isTrue);
    expect(replay.play.board.toJson(), live.play.board.toJson());
    expect(replay.play.board.score, live.core.finalState.score);
  });

  test('phase1 resolver still ignores three-runs used by tournament', () {
    final cells = [
      for (var row = 0; row < 8; row++)
        [for (var column = 0; column < 8; column++) null as Piece?],
    ];
    cells[0][0] = const Piece(shape: Shape.circle, direction: Direction.up);
    cells[0][1] = const Piece(shape: Shape.circle, direction: Direction.up);
    cells[0][2] = const Piece(shape: Shape.circle, direction: Direction.up);
    expect(scanWomboGroups(cells).foundGroup, isFalse);
  });
}
