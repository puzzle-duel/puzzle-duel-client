import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/league_leaderboard_view.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import '../tournament/tournament_command_test.dart' show ScriptedUatApi;

void main() {
  testWidgets('league board has standings, today and summit tabs', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('pzd71-league-view');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final requested = <String>[];
    final api = ScriptedUatApi((method, path, body) async {
      requested.add(path);
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'https://staging.puzzle-duel.app',
        bearer: 'Bearer test',
        playerLabel: 'Verified',
      ),
      api: api,
      stateDirectory: dir,
      identity: PracticeIdentityStore(dir),
      haptics: const SilentTournamentHaptics(),
    );
    addTearDown(controller.dispose);
    controller.leagueStandings = {
      'state': 'OPEN',
      'membership': {'leagueId': 'iron', 'division': 0},
      'rows': [
        {'rank': 1, 'score': 10, 'self': true, 'nickname': 'Ada'},
      ],
    };
    controller.leagueToday = {
      'rows': [
        {'displayPosition': 1, 'score': 4, 'self': true, 'onTimeAwarded': true},
      ],
    };
    controller.leagueSummit = {
      'state': 'OPEN',
      'summit': {'leagueId': 'silver', 'division': 0},
      'rows': [
        {
          'rank': 1,
          'score': 99,
          'self': false,
          'nickname': 'Bea',
          'leagueId': 'nothingness',
        },
      ],
    };

    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: LeagueLeaderboardView(controller: controller),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('league-tab-standings')), findsOneWidget);
    expect(find.byKey(const Key('league-tab-today')), findsOneWidget);
    expect(find.byKey(const Key('league-tab-summit')), findsOneWidget);
    expect(find.byKey(const Key('league-self-row')), findsOneWidget);
    expect(find.text('Terfi bölgesi'), findsNothing);

    await tester.tap(find.byKey(const Key('league-tab-today')));
    await tester.pump();
    expect(find.text('Zamanında'), findsOneWidget);

    await tester.tap(find.byKey(const Key('league-tab-summit')));
    await tester.pump();
    expect(find.byKey(const Key('league-summit-tier')), findsOneWidget);
    expect(find.text('Gümüş'), findsOneWidget);
    expect(find.text('Bea'), findsOneWidget);
    expect(find.text('Terfi bölgesi'), findsNothing);
    expect(find.text('Düşüş bölgesi'), findsNothing);
    expect(
      requested.where((path) => path.contains('/v1/tournament/leaderboards/')),
      isEmpty,
    );
  });
}
