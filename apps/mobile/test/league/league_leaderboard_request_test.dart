import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/league/adaptive_league_config.dart';
import 'package:puzzle_duel_mobile/tournament/guest_auth.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import '../tournament/tournament_command_test.dart' show ScriptedUatApi;

const _playerId = '11111111-1111-4111-8111-111111111111';

String _verifiedJwt() {
  final header = base64Url
      .encode(utf8.encode(jsonEncode({'alg': 'none'})))
      .replaceAll('=', '');
  final payload = base64Url
      .encode(
        utf8.encode(
          jsonEncode({
            'iss': 'https://staging.puzzle-duel.app',
            'aud': 'puzzle-duel-api',
            'sub': _playerId,
            'account_type': 'verified',
            'fid': 'test-fid',
          }),
        ),
      )
      .replaceAll('=', '');
  return '$header.$payload.sig';
}

final class _MemStore implements GuestCredentialStore {
  String? token;
  String? rotationId;
  String? pendingLink;
  String? identityBinding;
  String? vaultJournal;

  @override
  Future<String?> readRefreshToken() async => token;
  @override
  Future<void> writeRefreshToken(String value) async => token = value;
  @override
  Future<void> clearRefreshToken() async => token = null;
  @override
  Future<String?> readPendingRotationId() async => rotationId;
  @override
  Future<void> writePendingRotationId(String id) async => rotationId = id;
  @override
  Future<void> clearPendingRotationId() async => rotationId = null;
  @override
  Future<String?> readPendingLinkProvider() async => pendingLink;
  @override
  Future<void> writePendingLinkProvider(String provider) async {
    pendingLink = provider;
  }

  @override
  Future<void> clearPendingLinkProvider() async => pendingLink = null;
  @override
  Future<String?> readIdentityBinding() async => identityBinding;
  @override
  Future<void> writeIdentityBinding(String encoded) async {
    identityBinding = encoded;
  }

  @override
  Future<void> clearIdentityBinding() async => identityBinding = null;
  @override
  Future<String?> readVaultJournal() async => vaultJournal;
  @override
  Future<void> writeVaultJournal(String encoded) async {
    vaultJournal = encoded;
  }

  @override
  Future<void> clearVaultJournal() async {
    vaultJournal = null;
  }
}

bool _isDailyOrCategoryLeaderboard(String path) {
  final uri = Uri.parse(path);
  if (uri.path == '/v1/tournament/leaderboards/daily') return true;
  if (uri.path == '/v1/tournament/league/today') return true;
  final category = uri.queryParameters['category'];
  if (category != null && category != 'ALL') return true;
  if (uri.path == '/v1/tournament/leaderboards/weekly' &&
      category != null &&
      category != 'ALL') {
    return true;
  }
  return false;
}

void main() {
  tearDown(() {
    debugAdaptiveLeagueEnabledOverride = null;
  });

  test(
    'Leaderboard V2 issues zero daily and category leaderboard requests',
    () async {
      debugAdaptiveLeagueEnabledOverride = true;
      final dir = await Directory.systemTemp.createTemp('pzd71-league-req');
      addTearDown(() => dir.delete(recursive: true));
      final requested = <String>[];
      final api = ScriptedUatApi((method, path, body) async {
        requested.add(path);
        if (path == '/v1/tournament/league/standings') {
          return const UatHttpResult(200, {
            'state': 'OPEN',
            'membership': {'leagueId': 'iron', 'division': 0},
            'rows': [
              {'rank': 1, 'score': 10, 'self': true, 'nickname': 'Ada'},
            ],
          });
        }
        if (path.startsWith('/v1/tournament/league/summit')) {
          return const UatHttpResult(200, {
            'state': 'OPEN',
            'summit': {'leagueId': 'silver', 'division': 0},
            'rows': [
              {
                'rank': 1,
                'score': 99,
                'self': false,
                'nickname': 'Bea',
                'leagueId': 'silver',
              },
            ],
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
          accessToken: _verifiedJwt(),
          expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
        ),
      );
      final controller = TournamentController(
        config: UatConfig(
          baseUrl: 'https://staging.puzzle-duel.app',
          bearer: _verifiedJwt(),
          playerLabel: 'Verified',
        ),
        api: api,
        stateDirectory: dir,
        identity: PracticeIdentityStore(dir),
        sessionAuth: session,
        haptics: const SilentTournamentHaptics(),
      );
      addTearDown(controller.dispose);

      await controller.openWeekly(fromHome: true);
      await controller.openDaily();
      await controller.setCategory('EASY');
      await controller.setCategory('MEDIUM');
      await controller.setCategory('HARD');
      await controller.loadLeagueSummit();
      await controller.loadMoreLeaderboard();

      expect(
        requested.where(_isDailyOrCategoryLeaderboard),
        isEmpty,
        reason: requested.join('\n'),
      );
      expect(
        requested.where(
          (path) => path.contains('/v1/tournament/leaderboards/'),
        ),
        isEmpty,
        reason: requested.join('\n'),
      );
      expect(
        requested.where((path) => path == '/v1/tournament/league/standings'),
        isNotEmpty,
      );
      expect(
        requested.where(
          (path) => path.startsWith('/v1/tournament/league/summit'),
        ),
        isNotEmpty,
      );
      expect(controller.category, 'ALL');
    },
  );

  for (final status in [401, 403]) {
    test('active league HTTP $status never creates a tournament session', () async {
      final dir = await Directory.systemTemp.createTemp('pzd79-league-auth');
      addTearDown(() => dir.delete(recursive: true));
      final calls = <String>[];
      final api = ScriptedUatApi((method, path, body) async {
        calls.add('$method $path');
        return UatHttpResult(status, {'error': 'AUTH_REQUIRED'});
      });
      final controller = _verifiedController(dir, api);
      addTearDown(controller.dispose);
      await controller.openWeekly(fromHome: true);
      expect(controller.leagueStandings, isEmpty);
      expect(controller.busy, isFalse);
      expect(calls, ['GET /v1/tournament/league/standings']);
    });
  }

  test('active league guest cannot read standings or summit', () async {
    final dir = await Directory.systemTemp.createTemp('pzd79-league-guest');
    addTearDown(() => dir.delete(recursive: true));
    final calls = <String>[];
    final api = ScriptedUatApi((method, path, body) async {
      calls.add('$method $path');
      return const UatHttpResult(200, {});
    });
    final controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'https://staging.puzzle-duel.app',
        bearer: 'Bearer test',
        playerLabel: 'Guest',
      ),
      api: api,
      stateDirectory: dir,
      identity: PracticeIdentityStore(dir),
      haptics: const SilentTournamentHaptics(),
    );
    addTearDown(controller.dispose);
    await controller.openWeekly(fromHome: true);
    await controller.loadLeagueSummit();
    expect(calls, isEmpty);
    expect(controller.errorCode, 'RANKED_AUTH_REQUIRED');
    expect(controller.leagueStandings, isEmpty);
    expect(controller.leagueSummit, isEmpty);
  });

  test('reopening league fences the old summit and keeps new loading state', () async {
    final dir = await Directory.systemTemp.createTemp('pzd79-summit-reopen');
    addTearDown(() => dir.delete(recursive: true));
    final stale = Completer<UatHttpResult>();
    final fresh = Completer<UatHttpResult>();
    var summitGets = 0;
    final api = ScriptedUatApi((method, path, body) async {
      if (path == '/v1/tournament/league/standings') {
        return const UatHttpResult(200, {'rows': []});
      }
      if (path == '/v1/tournament/league/summit') {
        return ++summitGets == 1 ? stale.future : fresh.future;
      }
      return const UatHttpResult(404, {});
    });
    final controller = _verifiedController(dir, api);
    addTearDown(controller.dispose);
    await controller.openWeekly(fromHome: true);
    final oldRequest = controller.loadLeagueSummit();
    expect(controller.leagueSummitInFlight, isTrue);
    controller.returnToHomeShell();
    await controller.openWeekly(fromHome: true);
    final newRequest = controller.loadLeagueSummit();
    expect(summitGets, 2);
    stale.complete(const UatHttpResult(200, {'rows': [{'nickname': 'Old'}]}));
    await oldRequest;
    expect(controller.leagueSummitInFlight, isTrue);
    expect(controller.leagueSummit, isEmpty);
    fresh.complete(const UatHttpResult(200, {'rows': [{'nickname': 'New'}]}));
    await newRequest;
    expect(controller.leagueSummitInFlight, isFalse);
    expect(controller.leagueSummit['rows'], [{'nickname': 'New'}]);
  });

  test('logout fences in-flight summit pagination', () async {
    final dir = await Directory.systemTemp.createTemp('pzd79-summit-logout');
    addTearDown(() => dir.delete(recursive: true));
    final next = Completer<UatHttpResult>();
    final api = ScriptedUatApi((method, path, body) async {
      if (path == '/v1/tournament/league/standings') {
        return const UatHttpResult(200, {'rows': []});
      }
      if (path == '/v1/tournament/league/summit') {
        return const UatHttpResult(200, {
          'rows': [{'nickname': 'First'}],
          'nextCursor': 'page-2',
        });
      }
      if (path == '/v1/tournament/league/summit?cursor=page-2') {
        return next.future;
      }
      return const UatHttpResult(404, {});
    });
    final controller = _verifiedController(dir, api);
    addTearDown(controller.dispose);
    await controller.openWeekly(fromHome: true);
    await controller.loadLeagueSummit();
    expect(controller.leagueSummit['nextCursor'], 'page-2');
    final pending = controller.loadLeagueSummit(more: true);
    expect(controller.leagueSummitInFlight, isTrue);
    controller.applyGuestSessionAfterLogout(rankedAuthRequired: true);
    next.complete(const UatHttpResult(200, {'rows': [{'nickname': 'Private'}]}));
    await pending;
    expect(controller.leagueSummit, isEmpty);
    expect(controller.leagueSummitInFlight, isFalse);
  });

  test(
    'legacy daily leaderboard path remains available when flag is OFF',
    () async {
      debugAdaptiveLeagueEnabledOverride = false;
      final dir = await Directory.systemTemp.createTemp('pzd71-legacy-daily');
      addTearDown(() => dir.delete(recursive: true));
      final requested = <String>[];
      final api = ScriptedUatApi((method, path, body) async {
        requested.add(path);
        return const UatHttpResult(200, {'rows': []});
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

      await controller.openDaily();
      expect(
        requested.where(
          (path) => path.contains('/v1/tournament/leaderboards/daily'),
        ),
        isNotEmpty,
      );
    },
  );
}

TournamentController _verifiedController(Directory dir, ScriptedUatApi api) {
  final session = GuestAuthClient(
    origin: 'https://staging.puzzle-duel.app',
    credentials: _MemStore(),
  );
  session.debugSeedAccess(
    GuestAccess.parse(
      accessToken: _verifiedJwt(),
      expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
    ),
  );
  return TournamentController(
    config: UatConfig(
      baseUrl: 'https://staging.puzzle-duel.app',
      bearer: _verifiedJwt(),
      playerLabel: 'Verified',
    ),
    api: api,
    stateDirectory: dir,
    identity: PracticeIdentityStore(dir),
    sessionAuth: session,
    haptics: const SilentTournamentHaptics(),
  );
}
