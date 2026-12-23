import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/league/adaptive_league_config.dart';
import 'package:puzzle_duel_mobile/tournament/guest_auth.dart';
import 'package:puzzle_duel_mobile/tournament/league_leaderboard_view.dart';
import 'package:puzzle_duel_mobile/tournament/league_player_row.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import '../tournament/tournament_command_test.dart' show ScriptedUatApi;

Map<String, Object?> _player({
  required int rank,
  required String nickname,
  required bool self,
  int? score,
  String? publicId,
  String leagueId = 'iron',
  String? zone,
}) {
  return {
    'rank': rank,
    'score': score ?? (100 - rank),
    'self': self,
    'nickname': nickname,
    'publicId':
        publicId ??
        '00000000-0000-4000-8000-${rank.toString().padLeft(12, '0')}',
    'leagueId': leagueId,
    'level': 4,
    'frameTier': 'iron',
    'zone': ?zone,
  };
}

TournamentController _controller({
  required Directory dir,
  required ScriptedUatApi api,
  GuestAuthClient? session,
}) {
  return TournamentController(
    config: const UatConfig(
      baseUrl: 'https://staging.puzzle-duel.app',
      bearer: 'Bearer test',
      playerLabel: 'Verified',
    ),
    api: api,
    stateDirectory: dir,
    identity: PracticeIdentityStore(dir),
    sessionAuth: session,
    haptics: const SilentTournamentHaptics(),
  );
}

void main() {
  tearDown(() {
    debugAdaptiveLeagueEnabledOverride = null;
  });

  testWidgets('league board has standings and summit tabs only', (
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
      'weekStart': '2026-12-21',
      'membership': {'leagueId': 'iron', 'division': 0},
      'self': {
        'rank': 1,
        'score': 10,
        'self': true,
        'playerId': 'internal-self',
      },
      'rows': [
        {
          'rank': 1,
          'score': 10,
          'self': true,
          'nickname': 'Ada',
          'publicId': '11111111-1111-4111-8111-111111111111',
          'level': 7,
          'frameTier': 'iron',
          'zone': 'promote',
        },
      ],
    };
    controller.leagueSummit = {
      'state': 'OPEN',
      'weekStart': '2026-12-21',
      'summit': {'leagueId': 'silver', 'division': 0},
      'rows': [
        {
          'rank': 1,
          'score': 99,
          'self': false,
          'nickname': 'Bea',
          'leagueId': 'nothingness',
          'publicId': '22222222-2222-4222-8222-222222222222',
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
    expect(find.byKey(const Key('league-tab-summit')), findsOneWidget);
    expect(find.byKey(const Key('league-tab-today')), findsNothing);
    expect(find.text('Bugünün Performansları'), findsNothing);
    expect(find.byKey(const Key('league-self-row')), findsOneWidget);
    expect(find.byKey(const Key('league-self-card')), findsNothing);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('Sen'), findsNothing);
    expect(find.text('SENİN SIRAN'), findsNothing);
    expect(find.text('internal-self'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('league-self-row')),
        matching: find.byKey(const Key('league-zone-promote')),
      ),
      findsOneWidget,
    );
    expect(find.byType(LeaguePlayerRow), findsWidgets);

    final titleBefore = tester.getTopLeft(
      find.byKey(const Key('league-title')),
    );
    final tabBefore = tester.getTopLeft(
      find.byKey(const Key('league-tab-standings')),
    );
    final headerBefore = tester.getTopLeft(
      find.byKey(const Key('league-header')),
    );

    await tester.tap(find.byKey(const Key('league-tab-summit')));
    await tester.pump();
    expect(find.byKey(const Key('league-summit-tier')), findsOneWidget);
    expect(find.text('Gümüş'), findsOneWidget);
    expect(find.text('Bea'), findsOneWidget);
    expect(find.text('Terfi bölgesi'), findsNothing);
    expect(find.text('Düşüş bölgesi'), findsNothing);
    expect(find.byKey(const Key('league-zone-promote')), findsNothing);
    expect(find.byKey(const Key('league-zone-relegate')), findsNothing);

    final titleAfter = tester.getTopLeft(find.byKey(const Key('league-title')));
    final tabAfter = tester.getTopLeft(
      find.byKey(const Key('league-tab-standings')),
    );
    final headerAfter = tester.getTopLeft(
      find.byKey(const Key('league-summit-header')),
    );
    expect((titleAfter.dy - titleBefore.dy).abs(), lessThan(0.5));
    expect((tabAfter.dy - tabBefore.dy).abs(), lessThan(0.5));
    expect((headerAfter.dy - headerBefore.dy).abs(), lessThan(0.5));
    expect(
      requested.where(
        (path) =>
            path.contains('/v1/tournament/leaderboards/') ||
            path.contains('/v1/tournament/league/today') ||
            path.contains('category='),
      ),
      isEmpty,
    );
  });

  testWidgets('shared rows keep rank and score slots on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final dir = Directory.systemTemp.createTempSync('pzd73-league-narrow');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'https://staging.puzzle-duel.app',
        bearer: 'Bearer test',
        playerLabel: 'Verified',
      ),
      api: ScriptedUatApi(
        (method, path, body) async =>
            const UatHttpResult(404, {'error': 'NOT_FOUND'}),
      ),
      stateDirectory: dir,
      identity: PracticeIdentityStore(dir),
      haptics: const SilentTournamentHaptics(),
    );
    addTearDown(controller.dispose);
    controller.leagueStandings = {
      'state': 'OPEN',
      'membership': {'leagueId': 'bronze', 'division': 1},
      'rows': [
        {
          'rank': 2,
          'score': 44,
          'self': true,
          'nickname': 'Ada',
          'level': 4,
          'frameTier': 'bronze',
        },
      ],
    };
    controller.leagueSummit = {
      'state': 'OPEN',
      'summit': {'leagueId': 'bronze', 'division': 1},
      'rows': [
        {
          'rank': 2,
          'score': 44,
          'self': true,
          'nickname': 'Ada',
          'level': 4,
          'frameTier': 'bronze',
          'leagueId': 'bronze',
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
    expect(tester.takeException(), isNull);
    final standingsScore = tester.getTopRight(find.text('44').first);
    await tester.tap(find.byKey(const Key('league-tab-summit')));
    await tester.pump();
    final summitScore = tester.getTopRight(find.text('44').first);
    expect((summitScore.dx - standingsScore.dx).abs(), lessThan(1.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('verified tap opens the same preview from both segments', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('pzd73-league-open');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    const bea = '22222222-2222-4222-8222-222222222222';
    final api = ScriptedUatApi((method, path, body) async {
      if (path == '/v1/players/$bea/profile') {
        return const UatHttpResult(200, {
          'publicId': bea,
          'nickname': 'Bea',
          'showcase': [],
          'tournamentRecords': [],
        });
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final session = GuestAuthClient(
      origin: 'https://staging.puzzle-duel.app',
      credentials: _MemStore(),
    );
    session.debugSeedAccess(
      GuestAccess.parse(
        accessToken: _jwt(
          sub: '11111111-1111-4111-8111-111111111111',
          accountType: 'verified',
        ),
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'https://staging.puzzle-duel.app',
        bearer: 'Bearer test',
        playerLabel: 'Verified',
      ),
      api: api,
      stateDirectory: dir,
      identity: PracticeIdentityStore(dir),
      sessionAuth: session,
      haptics: const SilentTournamentHaptics(),
    );
    addTearDown(controller.dispose);
    controller.leagueStandings = {
      'state': 'OPEN',
      'membership': {'leagueId': 'iron', 'division': 0},
      'rows': [
        {'rank': 1, 'score': 10, 'self': true, 'nickname': 'Ada'},
        {
          'rank': 2,
          'score': 8,
          'self': false,
          'nickname': 'Bea',
          'publicId': bea,
        },
      ],
    };
    controller.leagueSummit = {
      'state': 'OPEN',
      'summit': {'leagueId': 'iron', 'division': 0},
      'rows': [
        {
          'rank': 1,
          'score': 8,
          'self': false,
          'nickname': 'Bea',
          'publicId': bea,
          'leagueId': 'iron',
        },
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: LeagueLeaderboardView(
            controller: controller,
            publicProfileEnabled: true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Bea'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const Key('public-profile-preview-sheet')),
      findsOneWidget,
    );
    expect(find.text('Bea'), findsWidgets);
    await tester.tap(find.byKey(const Key('public-profile-preview-close')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('league-tab-summit')));
    await tester.pump();
    await tester.tap(find.text('Bea'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byKey(const Key('public-profile-preview-sheet')),
      findsOneWidget,
    );
  });

  testWidgets('guest tap does not open a public profile preview', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('pzd73-league-guest');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    const bea = '22222222-2222-4222-8222-222222222222';
    final controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'https://staging.puzzle-duel.app',
        bearer: 'Bearer test',
        playerLabel: 'Guest',
      ),
      api: ScriptedUatApi(
        (method, path, body) async =>
            const UatHttpResult(404, {'error': 'NOT_FOUND'}),
      ),
      stateDirectory: dir,
      identity: PracticeIdentityStore(dir),
      haptics: const SilentTournamentHaptics(),
    );
    addTearDown(controller.dispose);
    controller.leagueStandings = {
      'state': 'OPEN',
      'membership': {'leagueId': 'iron', 'division': 0},
      'rows': [
        {
          'rank': 2,
          'score': 8,
          'self': false,
          'nickname': 'Bea',
          'publicId': bea,
        },
      ],
    };
    await tester.pumpWidget(
      MaterialApp(
        home: TournamentLocale(
          locale: const Locale('tr'),
          child: LeagueLeaderboardView(
            controller: controller,
            publicProfileEnabled: true,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.text('Bea'));
    await tester.pump();
    expect(find.byKey(const Key('public-profile-preview-sheet')), findsNothing);
    expect(
      controller.appFeedback?.message,
      'Herkese açık profiller doğrulanmış hesapta açılır.',
    );
  });

  testWidgets('one-player league shows self once in rank order with nickname', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('pzd73-league-one');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final requested = <String>[];
    final controller = _controller(
      dir: dir,
      api: ScriptedUatApi((method, path, body) async {
        requested.add(path);
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      }),
    );
    addTearDown(controller.dispose);
    controller.leagueStandings = {
      'state': 'OPEN',
      'membership': {'leagueId': 'iron', 'division': 0},
      'self': _player(rank: 1, nickname: 'Ada', self: true, zone: 'stay'),
      'rows': [_player(rank: 1, nickname: 'Ada', self: true, zone: 'stay')],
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
    expect(find.byKey(const Key('league-self-card')), findsNothing);
    expect(find.byKey(const Key('league-self-row')), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('Sen'), findsNothing);
    expect(find.text('#1'), findsOneWidget);
    expect(find.byType(LeaguePlayerRow), findsOneWidget);
    expect(requested, isEmpty);
  });

  testWidgets(
    'eight-player league keeps self in actual rank without a pin card',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final dir = Directory.systemTemp.createTempSync('pzd73-league-eight');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final names = ['Bea', 'Cem', 'Deniz', 'Ece', 'Ada', 'Fay', 'Gul', 'Hale'];
      final rows = [
        for (var i = 0; i < names.length; i++)
          _player(
            rank: i + 1,
            nickname: names[i],
            self: names[i] == 'Ada',
            zone: i < 4 ? 'promote' : 'relegate',
          ),
      ];
      final controller = _controller(
        dir: dir,
        api: ScriptedUatApi(
          (method, path, body) async =>
              const UatHttpResult(404, {'error': 'NOT_FOUND'}),
        ),
      );
      addTearDown(controller.dispose);
      controller.leagueStandings = {
        'state': 'OPEN',
        'membership': {'leagueId': 'iron', 'division': 0},
        'self': rows[4],
        'rows': rows,
      };
      controller.leagueSummit = {
        'state': 'OPEN',
        'summit': {'leagueId': 'iron', 'division': 0},
        'rows': rows,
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
      expect(find.byKey(const Key('league-self-card')), findsNothing);
      expect(find.text('Ada'), findsOneWidget);
      expect(find.text('Sen'), findsNothing);
      expect(find.text('#5'), findsOneWidget);
      expect(find.byType(LeaguePlayerRow), findsNWidgets(8));
      expect(tester.takeException(), isNull);
      final adaTop = tester.getTopLeft(find.text('Ada')).dy;
      expect(adaTop, greaterThan(tester.getTopLeft(find.text('Ece')).dy));
      expect(adaTop, lessThan(tester.getTopLeft(find.text('Fay')).dy));
      final standingsScore = tester.getTopRight(find.text('95').first);

      await tester.tap(find.byKey(const Key('league-tab-summit')));
      await tester.pump();
      expect(find.byKey(const Key('league-summit-self-card')), findsNothing);
      expect(find.byKey(const Key('league-summit-self-row')), findsOneWidget);
      expect(find.text('Ada'), findsOneWidget);
      expect(find.text('Sen'), findsNothing);
      expect(find.byType(LeaguePlayerRow), findsNWidgets(8));
      final summitScore = tester.getTopRight(find.text('95').first);
      expect((summitScore.dx - standingsScore.dx).abs(), lessThan(1.0));
    },
  );

  testWidgets('summit pagination pins self only while off the visible page', (
    tester,
  ) async {
    debugAdaptiveLeagueEnabledOverride = true;
    final dir = Directory.systemTemp.createTempSync('pzd73-league-page');
    addTearDown(() {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
    });
    final requested = <String>[];
    final page1 = [
      for (var i = 1; i <= 3; i++)
        _player(rank: i, nickname: 'P$i', self: false, leagueId: 'silver'),
    ];
    final self = _player(
      rank: 4,
      nickname: 'Ada',
      self: true,
      leagueId: 'silver',
    );
    final session = GuestAuthClient(
      origin: 'https://staging.puzzle-duel.app',
      credentials: _MemStore(),
    );
    session.debugSeedAccess(
      GuestAccess.parse(
        accessToken: _jwt(
          sub: '11111111-1111-4111-8111-111111111111',
          accountType: 'verified',
        ),
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      ),
    );
    final controller = _controller(
      dir: dir,
      session: session,
      api: ScriptedUatApi((method, path, body) async {
        requested.add(path);
        if (path.startsWith('/v1/tournament/league/summit?cursor=')) {
          return UatHttpResult(200, {
            'state': 'OPEN',
            'weekStart': '2026-12-21',
            'summit': {'leagueId': 'silver', 'division': 0},
            'rows': [self],
          });
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      }),
    );
    addTearDown(controller.dispose);
    controller.leagueStandings = {
      'state': 'OPEN',
      'membership': {'leagueId': 'iron', 'division': 0},
      'rows': [_player(rank: 1, nickname: 'Zed', self: true)],
    };
    controller.leagueSummit = {
      'state': 'OPEN',
      'weekStart': '2026-12-21',
      'summit': {'leagueId': 'silver', 'division': 0},
      'self': self,
      'rows': page1,
      'nextCursor': 'page-2',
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
    await tester.tap(find.byKey(const Key('league-tab-summit')));
    await tester.pump();
    expect(find.byKey(const Key('league-summit-self-card')), findsOneWidget);
    expect(find.byKey(const Key('league-summit-self-row')), findsNothing);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('Sen'), findsNothing);
    expect(find.text('P1'), findsOneWidget);
    expect(find.text('P3'), findsOneWidget);

    await tester.tap(find.byKey(const Key('league-summit-more')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    expect(
      requested.where((path) => path.contains('/v1/tournament/league/summit')),
      isNotEmpty,
    );
    expect(
      requested.where(
        (path) =>
            path.contains('/v1/players/') ||
            path.contains('/v1/tournament/leaderboards/') ||
            path.contains('/v1/tournament/league/today'),
      ),
      isEmpty,
    );
    expect(find.byKey(const Key('league-summit-self-card')), findsNothing);
    expect(find.byKey(const Key('league-summit-self-row')), findsOneWidget);
    expect(find.text('Ada'), findsOneWidget);
    expect(find.text('#4'), findsOneWidget);
    expect(find.text('P1'), findsOneWidget);
  });

  testWidgets(
    'summit does not insert a league-only self into the summit list',
    (tester) async {
      debugAdaptiveLeagueEnabledOverride = true;
      final dir = Directory.systemTemp.createTempSync('pzd73-summit-outsider');
      addTearDown(() {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      });
      final requested = <String>[];
      final controller = _controller(
        dir: dir,
        api: ScriptedUatApi((method, path, body) async {
          requested.add(path);
          return const UatHttpResult(404, {'error': 'NOT_FOUND'});
        }),
      );
      addTearDown(controller.dispose);
      controller.leagueStandings = {
        'state': 'OPEN',
        'membership': {'leagueId': 'iron', 'division': 0},
        'self': _player(rank: 2, nickname: 'Ada', self: true, leagueId: 'iron'),
        'rows': [
          _player(rank: 1, nickname: 'Zed', self: false, leagueId: 'iron'),
          _player(rank: 2, nickname: 'Ada', self: true, leagueId: 'iron'),
        ],
      };
      controller.leagueSummit = {
        'state': 'OPEN',
        'weekStart': '2026-12-21',
        'summit': {'leagueId': 'silver', 'division': 0},
        'self': _player(rank: 2, nickname: 'Ada', self: true, leagueId: 'iron'),
        'rows': [
          _player(rank: 1, nickname: 'Bea', self: false, leagueId: 'silver'),
          _player(rank: 2, nickname: 'Cem', self: false, leagueId: 'silver'),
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
      await tester.tap(find.byKey(const Key('league-tab-summit')));
      await tester.pump();
      expect(find.text('Bea'), findsOneWidget);
      expect(find.text('Cem'), findsOneWidget);
      expect(find.text('Ada'), findsNothing);
      expect(find.text('Sen'), findsNothing);
      expect(find.byKey(const Key('league-summit-self-card')), findsOneWidget);
      expect(find.byKey(const Key('league-summit-self-row')), findsNothing);
      expect(find.text('Bu Zirve sayfasında sıran yok.'), findsOneWidget);
      expect(find.byType(LeaguePlayerRow), findsNWidgets(2));
      expect(
        requested.where(
          (path) =>
              path.contains('/v1/players/') ||
              path.contains('/v1/tournament/league/standings') ||
              path.contains('/v1/tournament/leaderboards/'),
        ),
        isEmpty,
      );
    },
  );
}

String _jwt({required String sub, required String accountType}) {
  String encode(Object value) =>
      base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
  return '${encode({'alg': 'none'})}.${encode({'iss': 'https://staging.puzzle-duel.app', 'aud': 'puzzle-duel-api', 'sub': sub, 'account_type': accountType, 'fid': 'fid'})}.sig';
}

final class _MemStore implements GuestCredentialStore {
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> writeRefreshToken(String token) async {}
  @override
  Future<void> clearRefreshToken() async {}
  @override
  Future<String?> readPendingRotationId() async => null;
  @override
  Future<void> writePendingRotationId(String id) async {}
  @override
  Future<void> clearPendingRotationId() async {}
  @override
  Future<String?> readPendingLinkProvider() async => null;
  @override
  Future<void> writePendingLinkProvider(String encoded) async {}
  @override
  Future<void> clearPendingLinkProvider() async {}
  @override
  Future<String?> readIdentityBinding() async => null;
  @override
  Future<void> writeIdentityBinding(String encoded) async {}
  @override
  Future<void> clearIdentityBinding() async {}
  @override
  Future<String?> readVaultJournal() async => null;
  @override
  Future<void> writeVaultJournal(String encoded) async {}
  @override
  Future<void> clearVaultJournal() async {}
}
