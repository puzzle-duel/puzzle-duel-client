import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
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
            child: WomboComboFlow(controller: controller, seed: 42),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const Key('wombo-board')), findsOneWidget);
      expect(find.byKey(const Key('wombo-cell-0-0')), findsOneWidget);
      expect(find.byKey(const Key('wombo-cell-7-7')), findsOneWidget);
      expect(find.byKey(const Key('offer-slot-0')), findsOneWidget);
      expect(find.byKey(const Key('offer-slot-2')), findsOneWidget);

      final play = startWomboPlay(42);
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
      await tester.tap(find.byKey(Key('wombo-cell-$row-$column')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('wombo-hud')), findsOneWidget);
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
      final play = startWomboPlay(seed, profile: profile);
      for (var offer = 0; offer < 3; offer++) {
        for (var row = 0; row < 8; row++) {
          for (var column = 0; column < 8; column++) {
            final move = Move(
              offerIndex: offer,
              tap: Coordinate(row: row, column: column),
            );
            final result = applyWomboPlayMove(play, move);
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
    final first = result.core.waves.first;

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
      find.byKey(Key('wombo-cell-${move.tap.row}-${move.tap.column}')),
    );
    await tester.pump();

    void expectBoard(List<List<Piece?>> cells) {
      for (var row = 0; row < 8; row++) {
        for (var column = 0; column < 8; column++) {
          final glyph = find.descendant(
            of: find.byKey(Key('wombo-cell-$row-$column')),
            matching: find.byType(PieceGlyph),
          );
          final expected = cells[row][column];
          if (expected == null) {
            expect(glyph, findsNothing);
          } else {
            expect(glyph, findsOneWidget);
            final actual = tester.widget<PieceGlyph>(glyph).piece;
            expect(actual.shape, expected.shape);
            expect(actual.direction, expected.direction);
          }
        }
      }
    }

    await tester.pump(const Duration(milliseconds: 220));
    expectBoard(first.boardAfterClear);
    await tester.pump(const Duration(milliseconds: 160));
    expectBoard(first.boardAfterShift);

    for (var wave = 1; wave < result.core.waveCount; wave++) {
      await tester.pump(const Duration(milliseconds: 220));
      await tester.pump(const Duration(milliseconds: 160));
    }
    await tester.pumpAndSettle();
    expectBoard(result.play.board.cells);
  });
}
