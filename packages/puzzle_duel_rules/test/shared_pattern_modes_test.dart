import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

void main() {
  test('Wombo accepts only shared pattern families under its new identity', () {
    final config = WomboPlayableCandidate.sharedRulesetFor(
      WomboPlayableCandidate.uatProfile,
    );
    const piece = Piece(shape: Shape.circle, direction: Direction.up);
    final board = [
      for (var row = 0; row < 8; row++)
        [for (var column = 0; column < 8; column++) null as Piece?],
    ];
    // Staircase with three bends, no line: not one of the approved families.
    for (final (row, column) in [(0, 0), (0, 1), (1, 1), (1, 2), (2, 2)]) {
      board[row][column] = piece;
    }
    expect(scanWomboGroups(board).clearedCells.length, 5);
    expect(scanWomboGroups(board, config: config).foundGroup, false);
    expect(config.rulesetId, kWomboSharedRulesetId);
    expect(config.generatorId, kWomboSharedGeneratorId);
    expect(config.minimumClearSize, 3);
  });

  test('shared Wombo resolves a square and earns a FIFO row', () {
    final profile = WomboPlayableCandidate.uatProfile;
    final config = WomboPlayableCandidate.sharedRulesetFor(profile);
    const piece = Piece(shape: Shape.circle, direction: Direction.up);
    final board = [
      for (var row = 0; row < 8; row++)
        [for (var column = 0; column < 8; column++) null as Piece?],
    ];
    board[1][1] = piece;
    board[1][2] = piece;
    board[2][1] = piece;
    final state = WomboCelestialState(
      play: WomboPlayState(
        seed: 42,
        profile: profile,
        board: WomboCoreState(
          cells: board,
          blocked: const [],
          offers: const [OfferLive(piece), OfferLive(piece), OfferLive(piece)],
          futurePieces: const [piece],
          turnsUsed: 0,
          score: 0,
          status: GameStatus.inProgress,
          moveLimit: 18,
          config: config,
        ),
        bonusMovesGranted: 0,
        bestWaveCount: 0,
      ),
      queue: [
        for (var i = 0; i < 4; i++)
          generateCelestialFlowRow(seed: 42, rowIndex: i, boardSize: 8),
      ],
      nextRowIndex: 4,
    );
    final move = Move(offerIndex: 0, tap: Coordinate(row: 2, column: 2));
    final result = applyWomboCelestialMove(state, move);
    expect(result.result, isA<WomboPlayMoveApplied>());
    expect(result.beforeFlow!.waves.first.scoreDelta, 400);
    expect(result.flowSteps, isNotEmpty);
    expect(result.state.play.board.turnsUsed, 1);
    expect(result.state.queue.length, 4);
    expect(result.state.play.board.config.rulesetId, kWomboSharedRulesetId);
    expect(
      scanSharedPatternGroups(result.state.play.board.cells).foundMatch,
      false,
    );
  });

  test('Practice candidate uses new supply and rules identities', () {
    final challenge = generateSharedPatternPracticeChallenge(
      difficulty: DifficultyProfile.easy,
      seed: 42,
    ) as PracticeDynamicFunChallenge;
    expect(challenge.generatorVersion, kSharedPatternPracticeSupplyGenerator);
    expect(() => startCelestialPractice(challenge), throwsArgumentError);
    final state = startSharedPatternCelestialPractice(challenge);
    expect(state.rulesId, kSharedPatternCelestialPracticeRules);
    expect(state.queue.length, 4);
    expect(scanSharedPatternGroups(state.board.cells).foundMatch, false);
    for (var row = 0; row < state.board.boardSize; row++) {
      for (var column = 0; column < state.board.boardSize; column++) {
        final tap = Coordinate(row: row, column: column);
        if (state.board.blocked.contains(tap) ||
            state.board.cells[row][column] != null) {
          continue;
        }
        final move = Move(offerIndex: 0, tap: tap);
        final outcome = applyCelestialPracticeMove(state, move);
        if (outcome.result is! MoveApplied) continue;
        expect(outcome.state.board.turnsUsed, 1);
        expect(outcome.state.rulesId, kSharedPatternCelestialPracticeRules);
        expect(
          scanSharedPatternGroups(outcome.state.board.cells).foundMatch,
          false,
        );
        expect(
          applyCelestialPracticeMove(state, move).state.toJson(),
          outcome.state.toJson(),
        );
        return;
      }
    }
    fail('No accepted candidate move on generated board');
  });
}
