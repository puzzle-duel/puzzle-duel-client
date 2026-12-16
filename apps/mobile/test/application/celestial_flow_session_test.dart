import 'package:flame/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/puzzle_board_game.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  test('ranked row plan preflight covers full budgets and shared parity digests', () {
    const fixtures = [
      (5, 15, 964, 'e09124859cec17b1ea3bc848e81033728554a8ea5e4c704ebfb52e57a82cda2d'),
      (6, 18, 1156, '74a9d55bdf04d9447f71592ab56abf2d1ab38d3203c60ae649ce21e8f08bb909'),
      (7, 21, 1348, 'af64cca4eea890b7b2409b1fd8c709535829d78684f8e21d025c7b9af42086c0'),
    ];
    for (final (size, moves, capacity, digest) in fixtures) {
      final plan = CelestialRankedRowPlan.generate(
        seed: 42,
        boardSize: size,
        moveLimit: moves,
      );
      expect(plan.rows, hasLength(capacity));
      expect(plan.digest, digest);
      expect(plan.previewAt(0), plan.rows.take(4).toList());
      expect(plan.previewAt(64), plan.rows.skip(64).take(4).toList());
      expect(plan.previewAt(capacity - 4), plan.rows.skip(capacity - 4).toList());
      expect(() => plan.previewAt(capacity - 3), throwsRangeError);
      expect(() => plan.rows[0][0] = null, throwsUnsupportedError);
      expect(() => plan.rowAt(capacity), throwsRangeError);
    }
  });

  test('fresh seeds vary actual starting layouts and exact replay stays stable', () {
    final session = GameSession();
    addTearDown(session.dispose);
    for (final profile in DifficultyProfile.values) {
      final fingerprints = <String>{};
      for (final seed in [42, 8392741, 2875649821]) {
        expect(session.startRound(
          profile: profile,
          seed: seed,
          practiceComboFriendly: true,
          practiceDynamicFun: true,
          practiceCelestialFlow: true,
        ), isTrue);
        final board = session.view.canonicalState!;
        final queue = session.view.celestialQueue!;
        final fingerprint = celestialPracticeInitialBoardFingerprint(board);
        expect(fingerprints.add(fingerprint), isTrue);
        expect(session.startRound(
          profile: profile,
          seed: seed,
          practiceComboFriendly: true,
          practiceDynamicFun: true,
          practiceCelestialFlow: true,
        ), isTrue);
        expect(session.view.canonicalState, board);
        expect(session.view.celestialQueue, queue);
      }
    }
  });


  test('candidate difficulty labels and real move budgets match all sizes', () {
    final session = GameSession();
    addTearDown(session.dispose);
    const expected = [
      (DifficultyProfile.easy, DifficultyProfile.hard, 7, 21),
      (DifficultyProfile.medium, DifficultyProfile.medium, 6, 18),
      (DifficultyProfile.hard, DifficultyProfile.easy, 5, 15),
    ];
    for (final (display, profile, size, limit) in expected) {
      expect(celestialPracticeBoardProfile(display), profile);
      expect(celestialPracticeDisplayDifficulty(profile), display);
      expect(celestialPracticeMoveLimit(profile), limit);
      expect(
        session.startRound(
          profile: profile,
          seed: 42,
          practiceComboFriendly: true,
          practiceDynamicFun: true,
          practiceCelestialFlow: true,
        ),
        isTrue,
      );
      final board = session.view.canonicalState!;
      expect(board.boardSize, size);
      expect(board.moveLimit, limit);
      expect(session.view.movesRemaining, limit);
      expect(board.futurePieces, hasLength(limit - 1));
      expect(board.offers, hasLength(3));
      expect(session.generatorVersionId, kCelestialPracticeGenerator);
      expect(
        session.startRound(
          profile: profile,
          seed: 42,
          practiceComboFriendly: true,
          practiceDynamicFun: true,
        ),
        isTrue,
      );
      final legacy = session.view.canonicalState!;
      expect(legacy.moveLimit, PracticeComboBalanceProfile.of(profile).moveLimit);
      expect(legacy.cells, board.cells);
      expect(legacy.offers, board.offers);
    }
  });

  test('candidate opt-in is isolated from normal and authoritative rounds', () {
    final session = GameSession();
    addTearDown(session.dispose);
    expect(
      session.startRound(
        profile: DifficultyProfile.easy,
        seed: 42,
        practiceComboFriendly: true,
        practiceDynamicFun: true,
        practiceCelestialFlow: true,
      ),
      isTrue,
    );
    expect(session.generatorVersionId, kCelestialPracticeGenerator);
    expect(session.view.celestialQueue, hasLength(kCelestialQueueDepth));
    session.returnToMenu();
    expect(session.view.celestialQueue, isNull);
    expect(
      session.startRound(
        profile: DifficultyProfile.easy,
        seed: 42,
        practiceComboFriendly: true,
        practiceDynamicFun: true,
      ),
      isTrue,
    );
    expect(session.generatorVersionId, kPracticeDynamicFunGeneratorV1);
    expect(session.view.celestialQueue, isNull);
    session.onAuthoritativeTap = (_, _) async {};
    expect(
      session.startRound(
        profile: DifficultyProfile.easy,
        seed: 42,
        practiceComboFriendly: true,
        practiceDynamicFun: true,
        practiceCelestialFlow: true,
      ),
      isTrue,
    );
    expect(session.view.celestialQueue, isNull);
  });

  test('earned flow keeps input locked and stale progress cannot mutate state', () {
    final session = GameSession();
    addTearDown(session.dispose);
    Move? earnedMove;
    for (var seed = 0; seed < 12 && earnedMove == null; seed++) {
      expect(
        session.startRound(
          profile: DifficultyProfile.easy,
          seed: seed,
          practiceComboFriendly: true,
          practiceDynamicFun: true,
          practiceCelestialFlow: true,
        ),
        isTrue,
      );
      final board = session.view.canonicalState!;
      for (var o = 0; o < 3 && earnedMove == null; o++) {
        for (var r = 0; r < board.boardSize && earnedMove == null; r++) {
          for (var c = 0; c < board.boardSize && earnedMove == null; c++) {
            final move = Move(
              offerIndex: o,
              tap: Coordinate(row: r, column: c),
            );
            final result = applyMove(board, move);
            if (result is MoveApplied && result.comboCount > 0) {
              earnedMove = move;
            }
          }
        }
      }
    }
    expect(earnedMove, isNotNull);
    final move = earnedMove!;
    final preQueue = session.view.celestialQueue!;
    session.selectOffer(move.offerIndex);
    expect(session.submitTap(move.tap), isTrue);
    final script = session.view.activeScript!;
    final flow = script.celestialFlow!;
    final canonical = session.view.canonicalState!;
    expect(flow.flowSteps, hasLength(script.applied.comboCount));
    expect(session.view.celestialQueue, preQueue);
    expect(session.view.acceptsInput, isFalse);
    expect(session.submitTap(move.tap), isFalse);
    session.showCelestialFlowProgress(
      generation: script.generation - 1,
      resolutionId: script.resolutionId,
      completed: 1,
    );
    expect(session.view.celestialQueue, preQueue);
    session.showCelestialFlowProgress(
      generation: script.generation,
      resolutionId: script.resolutionId,
      completed: 1,
    );
    expect(session.view.celestialQueue, [
      for (final row in flow.flowSteps.first.after.queue)
        [for (final cell in row) cell.piece],
    ]);
    expect(session.view.canonicalState, canonical);
    expect(session.view.acceptsInput, isFalse);
    session.skipResolution(
      generation: script.generation,
      resolutionId: script.resolutionId,
    );
    expect(session.view.activeScript, isNull);
    expect(session.view.celestialQueue, (flow as CelestialPracticeMove).state.queue);
    expect(session.view.canonicalState, canonical);
    session.returnToMenu();
    session.showCelestialFlowProgress(
      generation: script.generation,
      resolutionId: script.resolutionId,
      completed: 1,
    );
    expect(session.view.celestialQueue, isNull);
  });
  testWidgets('recursive row matches play in FIFO order with scored clear cues', (
    tester,
  ) async {
    // Use the same explicit three-group geometry as the engine fixture.
    const circle = Piece(shape: Shape.circle, direction: Direction.right);
    Piece p(Shape shape, Direction direction) =>
        Piece(shape: shape, direction: direction);
    final cells = List.generate(7, (_) => List<Piece?>.filled(7, null));
    cells[1][1] = circle;
    cells[1][2] = circle;
    cells[3][0] = p(Shape.diamond, Direction.right);
    cells[3][2] = p(Shape.diamond, Direction.up);
    cells[3][4] = p(Shape.diamond, Direction.left);
    cells[5][0] = p(Shape.triangle, Direction.right);
    cells[5][2] = p(Shape.triangle, Direction.up);
    cells[5][4] = p(Shape.triangle, Direction.left);
    final board = parseInitialGameState({
      'rulesVersion': 'core-001.v2',
      'boardSize': 7,
      'moveLimit': 20,
      'blocked': [[2, 2], [4, 2]],
      'cells': [
        for (final row in cells) [for (final piece in row) piece?.toJson()],
      ],
      'offers': [circle.toJson(), circle.toJson(), circle.toJson()],
      'futurePieces': [for (var i = 0; i < 19; i++) circle.toJson()],
      'turnsUsed': 0,
      'score': 0,
      'status': 'in_progress',
    });
    final move = Move(offerIndex: 0, tap: Coordinate(row: 1, column: 0));
    final initial = applyMove(board, move) as MoveApplied;
    expect(initial.comboCount, 3);
    CelestialPracticeMove? recursive;
    for (var seed = 0; seed < 64; seed++) {
      final state = startCelestialPractice(
        PracticeDynamicFunChallenge(
          seed: seed,
          profile: DifficultyProfile.hard,
          balance: PracticeComboBalanceProfile.of(DifficultyProfile.hard),
          state: board,
          supply: PracticeDynamicFunSupply(
            sessionSeed: seed,
            cycleIndex: 0,
            remainingPool: buildDynamicFunPermutationPool(
              sessionSeed: seed,
              cycleIndex: 0,
            ),
            recentShapes: const [],
            generatedCount: 0,
          ),
          generatorVersion: kPracticeDynamicFunGeneratorV1,
          balanceLabel: kPracticeDynamicFunBalanceV1,
          candidateAttempts: 1,
          selectedScore: 0,
          candidateIndex: 0,
        ),
      );
      final outcome = applyCelestialPracticeMove(state, move);
      if (outcome.result is MoveApplied && outcome.seamWaves.isNotEmpty) {
        recursive = outcome;
        break;
      }
    }
    expect(recursive, isNotNull);
    final outcome = recursive!;
    final applied = outcome.result as MoveApplied;
    expect(applied.comboCount, greaterThan(3));
    expect(outcome.flowSteps, hasLength(applied.comboCount));
    expect(applied.scoreDelta, greaterThan(initial.scoreDelta));
    expect(applied.turnsUsed, 1);
    var pending = initial.comboCount;
    for (var row = 1; row <= outcome.flowSteps.length; row++) {
      expect(pending, greaterThan(0));
      pending--;
      for (final seam in outcome.seamWaves.where((w) => w.rowNumber == row)) {
        pending += seam.reward.matchGroupCount;
      }
    }
    expect(pending, 0);
    expect(applied.finalState.hasOrthogonalRun, isFalse);

    final events = <String>[];
    var finished = false;
    final game = PuzzleBoardGame(
      onResolutionComplete: ({required generation, required resolutionId}) {
        finished = true;
      },
      onFlowProgress: (_, _, row) => events.add('row:$row'),
      onAnimationStep: (step, {clearCells = const []}) {
        if (step.kind == AnimationStepKind.clearWave) {
          events.add('clear:${step.wave}');
        } else if (step.kind == AnimationStepKind.settle) {
          events.add('settle');
        }
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.square(
            dimension: 280,
            child: GameWidget(game: game),
          ),
        ),
      ),
    );
    await tester.pump();
    game.playScript(
      AnimationScript(
        generation: 1,
        resolutionId: 1,
        preState: board,
        applied: applied,
        placedPiece: circle,
        celestialFlow: outcome,
      ),
      reducedMotion: false,
    );
    for (var frame = 0; frame < 2000 && !finished; frame++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(finished, isTrue);
    expect(events, [
      for (final wave in initial.waves) 'clear:${wave.wave}',
      for (var row = 1; row <= outcome.flowSteps.length; row++) ...[
        'row:$row',
        for (final seam in outcome.seamWaves.where((w) => w.rowNumber == row))
          'clear:${seam.reward.wave}',
      ],
      'settle',
    ]);
    game.disposeGame();
    await tester.pumpWidget(const SizedBox.shrink());
  });

}