import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import 'tournament_command_test.dart' show ScriptedUatApi;
import '../league/verified_league_test_session.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'league standings shows loading and ignores ten rapid taps while deferred',
    (tester) async {
      final directory = Directory.systemTemp.createTempSync('pzd67-lb-load');
      TutorialStore.forDirectory(directory).markCompleted();
      addTearDown(() {
        if (directory.existsSync()) directory.deleteSync(recursive: true);
      });
      final gate = Completer<void>();
      var standingsGets = 0;
      var legacyGets = 0;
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
        if (path.contains('/leaderboards/')) legacyGets += 1;
        if (path == '/v1/tournament/league/standings') {
          standingsGets += 1;
          await gate.future;
          return const UatHttpResult(200, {
            'state': 'OPEN',
            'membership': {'leagueId': 'iron', 'division': 0},
            'rows': [
              {'rank': 1, 'score': 10, 'nickname': 'Ada', 'self': true},
            ],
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
          sessionAuth: verifiedLeagueTestSession(),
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
      expect(find.byKey(const Key('league-loading')), findsOneWidget);
      expect(standingsGets, 1);
      for (var i = 0; i < 9; i++) {
        await tester.tap(
          find.byKey(const Key('leaderboard')),
          warnIfMissed: false,
        );
      }
      await tester.pump();
      expect(standingsGets, 1);
      gate.complete();
      for (var i = 0; i < 80; i++) {
        if (standingsGets >= 1 &&
            find.byKey(const Key('league-self-row')).evaluate().isNotEmpty) {
          break;
        }
        await tester.pump(const Duration(milliseconds: 50));
      }
      expect(standingsGets, 1);
      expect(legacyGets, 0);
      expect(find.byKey(const Key('league-self-row')), findsOneWidget);
    },
  );
}
