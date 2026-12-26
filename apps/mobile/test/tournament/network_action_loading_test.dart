import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/league/adaptive_league_config.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import 'tournament_command_test.dart' show ScriptedUatApi;
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'legacy weekly leaderboard shows loading and ignores ten rapid taps while deferred',
    (tester) async {
      // Exercise the retained historical leaderboard contract only.
      debugAdaptiveLeagueEnabledOverride = false;
      addTearDown(() => debugAdaptiveLeagueEnabledOverride = null);
      final directory = Directory.systemTemp.createTempSync('pzd67-lb-load');
      TutorialStore.forDirectory(directory).markCompleted();
      addTearDown(() {
        if (directory.existsSync()) directory.deleteSync(recursive: true);
      });
      final gate = Completer<void>();
      var weeklyGets = 0;
      var weeksGets = 0;
      final api = ScriptedUatApi((method, path, body) async {
        if (path.endsWith('/session') && method == 'POST') {
          return const UatHttpResult(201, {
            'playerId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(201, {
            'seriesId': 'series-1',
            'status': 'ACTIVE',
            'original': true,
          });
        }
        if (path.endsWith('/board')) {
          return const UatHttpResult(200, {
            'ordinal': 1,
            'ordinalLabel': 'E1',
            'seriesScore': 0,
            'awaitAdvance': false,
            'resultsPublished': false,
            'state': {'turnsUsed': 0, 'moveLimit': 15, 'boardSize': 5},
          });
        }
        if (path.endsWith('/weeks')) {
          weeksGets += 1;
          await gate.future;
          return const UatHttpResult(200, {
            'weeks': ['2026-11-17'],
          });
        }
        if (path.contains('/leaderboards/weekly')) {
          weeklyGets += 1;
          await gate.future;
          return const UatHttpResult(200, {
            'state': 'PROVISIONAL',
            'rows': [
              {'rank': 1, 'score': 10, 'displayName': 'A', 'self': true},
            ],
            'self': {'rank': 1, 'score': 10},
            'period': '2026-11-17',
          });
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });

      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        TournamentUatApp(
          config: const UatConfig(
            baseUrl: 'http://127.0.0.1',
            bearer: 'Bearer test',
            playerLabel: 'pzd67-load',
          ),
          api: api,
          stateDirectory: directory,
          haptics: const SilentTournamentHaptics(),
        ),
      );
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        if (find.byKey(const Key('leaderboard')).evaluate().isNotEmpty) break;
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.drag(
        find.byKey(const Key('home-scroll')),
        const Offset(0, -480),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('leaderboard')));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(weeksGets, 1);
      for (var i = 0; i < 9; i++) {
        await tester.tap(
          find.byKey(const Key('leaderboard')),
          warnIfMissed: false,
        );
      }
      await tester.pump();
      expect(weeksGets, 1);
      gate.complete();
      for (var i = 0; i < 80; i++) {
        if (weeklyGets >= 1 &&
            find.byKey(const Key('board-weekly')).evaluate().isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(weeklyGets, 1);
      expect(find.byKey(const Key('board-weekly')), findsOneWidget);
    },
  );
}
