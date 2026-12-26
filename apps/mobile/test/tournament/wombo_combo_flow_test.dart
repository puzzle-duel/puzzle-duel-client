import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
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
}
