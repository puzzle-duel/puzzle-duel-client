import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/accessible_board.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_combo_flow.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'Wombo screen renders an 8x8 board and three offers from the new resolver',
    (tester) async {
      final directory = Directory.systemTemp.createTempSync('pzd79-wombo');
      addTearDown(() {
        if (directory.existsSync()) directory.deleteSync(recursive: true);
      });
      final controller = TournamentController(
        config: const UatConfig(
          baseUrl: 'http://127.0.0.1',
          bearer: 'Bearer test',
          playerLabel: 'wombo',
        ),
        stateDirectory: directory,
        identity: PracticeIdentityStore(directory),
        api: UatApi(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test'),
        haptics: const SilentTournamentHaptics(),
      );
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: TournamentLocale(
            locale: const Locale('tr'),
            child: WomboComboFlow(
              controller: controller,
              seed: 42,
              profile: WomboPlayableCandidate.uatProfile,
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('wombo-board')), findsOneWidget);
      expect(find.byType(CelestialPlayBoard), findsOneWidget);
      expect(find.byType(AccessibleBoard), findsOneWidget);
      expect(find.byKey(const Key('level-board-frame')), findsOneWidget);
      expect(find.byKey(const Key('offer-tray-frame')), findsOneWidget);
      expect(find.byKey(const ValueKey('celestial-queue-0')), findsOneWidget);
      expect(find.byKey(const Key('board-cell-0-0')), findsOneWidget);
      expect(find.byKey(const Key('board-cell-7-7')), findsOneWidget);
      expect(find.byKey(const Key('offer-slot-0')), findsOneWidget);
      expect(find.byKey(const Key('offer-slot-2')), findsOneWidget);

      final celestial = startSharedPatternWomboCelestialPlay(42);
      final play = celestial.play;
      int? row;
      int? column;
      outer:
      for (var r = 0; r < 8; r++) {
        for (var c = 0; c < 8; c++) {
          final piece = play.board.offers[0].pieceOrNull;
          if (piece != null &&
              canPlaceAt(
                boardSize: 8,
                cells: play.board.cells,
                blocked: play.board.blocked,
                piece: piece,
                tap: Coordinate(row: r, column: c),
              )) {
            row = r;
            column = c;
            break outer;
          }
        }
      }
      expect(row, isNotNull);
      await tester.tap(find.byKey(const Key('offer-slot-0')));
      await tester.pump();
      await tester.tap(find.byKey(Key('board-cell-$row-$column')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('wombo-budget')), findsOneWidget);
    },
  );

  testWidgets('Wombo renders the actual multi-wave board snapshots', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd79-wombo-wave');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'wombo',
      ),
      stateDirectory: directory,
      identity: PracticeIdentityStore(directory),
      api: UatApi(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test'),
      haptics: const SilentTournamentHaptics(),
    );
    addTearDown(controller.dispose);

    final profile = WomboPlayableCandidate.profileById('chain-4-42')!;
    int? selectedSeed;
    Move? selectedMove;
    WomboPlayMoveApplied? selectedResult;
    outer:
    for (var seed = 0; seed < 20; seed++) {
      final celestial = startSharedPatternWomboCelestialPlay(seed, profile: profile);
      for (var offer = 0; offer < 3; offer++) {
        for (var row = 0; row < 8; row++) {
          for (var column = 0; column < 8; column++) {
            final move = Move(
              offerIndex: offer,
              tap: Coordinate(row: row, column: column),
            );
            final result = applyWomboCelestialMove(celestial, move).result;
            if (result is WomboPlayMoveApplied &&
                result.core.waveCount >= 2) {
              selectedSeed = seed;
              selectedMove = move;
              selectedResult = result;
              break outer;
            }
          }
        }
      }
    }
    expect(selectedResult, isNotNull);
    final move = selectedMove!;
    final result = selectedResult!;

    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: WomboComboFlow(
            controller: controller,
            seed: selectedSeed,
            profile: profile,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(Key('offer-slot-${move.offerIndex}')));
    await tester.pump();
    await tester.tap(
      find.byKey(Key('board-cell-${move.tap.row}-${move.tap.column}')),
    );
    await tester.pump();

    final session = tester.widget<AccessibleBoard>(
      find.byType(AccessibleBoard),
    ).session;
    expect(session.isWombo, isTrue);
    expect(session.generatorVersionId, kWomboSharedGeneratorId);
    expect(session.womboPlay!.board.config.rulesetId, kWomboSharedRulesetId);
    expect(session.applyMoveCallCount, 0);
    expect(session.womboMoves, [move]);
    expect(session.womboPlay!.board.cells, result.play.board.cells);
    expect(session.womboPlay!.board.score, result.play.board.score);
    expect(session.view.celestialQueue, hasLength(4));
    final script = session.view.activeScript!;
    expect(script.womboMove!.core.waveCount, result.core.waveCount);
    expect(script.celestialFlow!.flowSteps, isNotEmpty);
    expect(script.waves.length, result.core.waveCount);
    for (var i = 0; i < script.waves.length; i++) {
      expect(script.waves[i].cleared, result.core.waves[i].clearedCells);
      expect(script.waves[i].moved, result.core.waves[i].movedPieces);
      expect(script.waves[i].scoreDelta, result.core.waves[i].scoreDelta);
    }
    expect(
      buildScoreFlights(script: script).fold<int>(0, (sum, f) => sum + f.points),
      result.core.scoreDelta,
    );
    // Finish the shared animation with a bounded pump loop (ghost animation
    // repeats while playing, so pumpAndSettle is intentionally not used).
    for (var i = 0; i < 1000 && session.view.isResolving; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(session.view.isResolving, isFalse);
    expect(session.view.canonicalState!.cells, result.play.board.cells);
    expect(session.view.canonicalState!.score, result.play.board.score);
  });

  testWidgets('Wombo real eight-wave move ignites score digits', (
    tester,
  ) async {
    final directory = Directory.systemTemp.createTempSync('pzd79-wombo-fire');
    addTearDown(() {
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'wombo',
      ),
      stateDirectory: directory,
      identity: PracticeIdentityStore(directory),
      api: UatApi(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test'),
      haptics: const SilentTournamentHaptics(),
    );
    addTearDown(controller.dispose);
    final profile = WomboPlayableCandidate.profileById('chain-4-42')!;
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: WomboComboFlow(
            controller: controller,
            seed: 42,
            profile: profile,
          ),
        ),
      ),
    );
    await tester.pump();
    final session = tester.widget<AccessibleBoard>(
      find.byType(AccessibleBoard),
    ).session;
    await tester.tap(find.byKey(const Key('wombo-pattern-help')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Patlama şekilleri'), findsOneWidget);
    await tester.tap(find.text('Kapat'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final flame = find.byKey(const Key('hud-score-flame'));
    Future<void> tapMove(int row, int column) async {
      await tester.tap(find.byKey(const Key('offer-slot-0')));
      await tester.pump();
      await tester.tap(find.byKey(Key('board-cell-$row-$column')));
      await tester.pump();
    }

    await tapMove(3, 4);
    expect(session.view.activeScript!.waves.length, 5);
    var sawIron = false;
    var sawSparks = false;
    for (var i = 0; i < 1000 && session.view.isResolving; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      expect(flame, findsNothing);
      sawIron |= find.byKey(const Key('hud-score-heat-4')).evaluate().isNotEmpty;
      sawSparks |= find.byKey(const Key('hud-score-heat-5')).evaluate().isNotEmpty;
    }
    expect(sawIron, isTrue);
    expect(sawSparks, isTrue);
    expect(session.view.isResolving, isFalse);
    await tapMove(5, 6);
    expect(session.view.activeScript!.waves.length, 8);
    expect(flame, findsNothing);
    for (var i = 0; i < 1000 && flame.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(flame, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(const Key('wombo-score')), findsOneWidget);
    expect(session.womboPlay!.board.score, 20900);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('Wombo credits bonus only with its corresponding score wave', () {
    final session = GameSession();
    addTearDown(session.dispose);
    session.startWomboPresentation(startSharedPatternWomboCelestialPlay(42));
    session.attachScoreFlightHost();
    final startLimit = session.view.canonicalState!.moveLimit;
    session.selectOffer(0);
    expect(session.submitTap(Coordinate(row: 3, column: 4)), isTrue);
    expect(session.view.activeScript!.waves.length, 5);
    expect(session.view.canonicalState!.moveLimit, startLimit + 2);
    expect(session.view.presentationMoveLimit, startLimit);
    expect(session.view.presentationMovesRemaining, startLimit - 1);
    final initialPulse = session.view.bonusMovePulse;
    for (var wave = 1; wave <= 5; wave++) {
      session.releaseScoreWave(wave);
      final flights = session.view.scoreFlights
          .where((flight) => flight.multiplier == wave).toList();
      expect(flights, isNotEmpty);
      for (final flight in flights) {
        session.creditScoreFlight(flight.id, flight.epoch);
        session.creditScoreFlight(flight.id, flight.epoch);
      }
      final earned = wave < 4 ? 0 : wave - 3;
      expect(session.view.presentationMovesRemaining, startLimit - 1 + earned);
      expect(session.view.bonusMovePulse, initialPulse + earned);
    }
    expect(session.view.presentationScore, session.view.score);
    expect(session.view.presentationMovesRemaining, session.view.movesRemaining);
    session.reconcileScorePresentation();
    expect(session.view.bonusMovePulse, initialPulse + 2);
  });

  test('Wombo session cannot fall back to legacy applyMove', () {
    final session = GameSession();
    addTearDown(session.dispose);
    final celestial = startSharedPatternWomboCelestialPlay(42);
    session.applyMoveOverride = (_, _) => throw StateError('legacy engine');
    session.startWomboPresentation(celestial);
    expect(session.view.celestialQueue, hasLength(4));
    Move? legal;
    outer:
    for (var offer = 0; offer < 3; offer++) {
      for (var row = 0; row < 8; row++) {
        for (var column = 0; column < 8; column++) {
          final move = Move(
            offerIndex: offer,
            tap: Coordinate(row: row, column: column),
          );
          if (applyWomboCelestialMove(celestial, move).result is WomboPlayMoveApplied) {
            legal = move;
            break outer;
          }
        }
      }
    }
    expect(legal, isNotNull);
    final move = legal!;
    final expected = applyWomboCelestialMove(celestial, move).result
        as WomboPlayMoveApplied;
    session.selectOffer(move.offerIndex);
    expect(session.submitTap(move.tap), isTrue);
    expect(session.applyMoveCallCount, 0);
    expect(session.womboPlay!.board.score, expected.play.board.score);
    expect(session.view.movesRemaining, expected.play.movesRemaining);
    expect(session.submitTap(move.tap), isFalse);
    expect(session.womboMoves.length, 1);
    final token = session.view.activeScript!;
    session.completeResolution(
      generation: token.generation,
      resolutionId: token.resolutionId,
    );
    expect(session.view.phase, GameScreenPhase.playing);
    session.returnToMenu();
    expect(session.isWombo, isFalse);
  });
}
