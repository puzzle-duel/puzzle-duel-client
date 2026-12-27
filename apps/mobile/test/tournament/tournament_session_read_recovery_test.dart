import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/same_device_recovery.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_nav.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import 'tournament_command_test.dart' show ScriptedUatApi;

const _player = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _session = '11111111-1111-4111-8111-111111111111';

void main() {
  // Historical session-secret read/recovery contract; active league reads
  // are covered separately by league_leaderboard_request_test.dart.

  TestWidgetsFlutterBinding.ensureInitialized();

  test('expired session leaderboard recovers without Home refresh', () async {
    final harness = await _Harness.start();
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';

    await harness.controller.readHistoricalRankingForTest(weekly: true);

    expect(harness.sessionPosts(), 2);
    expect(harness.commandPosts(), 0);
    expect(harness.api.sessionSecret, 'secret-recovered');
    expect(harness.controller.leaderboard['rows'], isA<List>());
    expect(harness.controller.busy, isFalse);
    expect(harness.controller.errorCode, isNull);
    expect(harness.identity.activePlayerId, _player);
    expect(harness.weeklyGets(), 1);
  });

  test('five simultaneous leaderboard reads share one recovery', () async {
    final harness = await _Harness.start();
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';

    await Future.wait([
      for (var i = 0; i < 5; i++) harness.controller.readHistoricalRankingForTest(weekly: true),
    ]);

    expect(harness.sessionPosts(), 2);
    expect(harness.api.sessionSecret, 'secret-recovered');
    expect(harness.controller.busy, isFalse);
  });

  test('readable session HTTP 401 retries the leaderboard once', () async {
    final harness = await _Harness.start(rejectFirstWeekly: true);
    addTearDown(harness.dispose);
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';

    await harness.controller.readHistoricalRankingForTest(weekly: true);

    expect(harness.weeklyGets(), 2);
    expect(harness.sessionPosts(), 2);
    expect(harness.api.sessionSecret, 'secret-recovered');
    expect(harness.controller.busy, isFalse);
    expect(harness.controller.errorCode, isNull);
    expect(harness.identity.activePlayerId, _player);
  });

  test('a second leaderboard 401 does not recover again', () async {
    final harness = await _Harness.start(weeklyStatus: 401);
    addTearDown(harness.dispose);
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';

    await harness.controller.readHistoricalRankingForTest(weekly: true);

    expect(harness.weeklyGets(), 2);
    expect(harness.sessionPosts(), 2);
    expect(harness.controller.busy, isFalse);
  });

  test('HTTP 403 does not open a replacement session', () async {
    final harness = await _Harness.start(weeklyStatus: 403);
    addTearDown(harness.dispose);
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';

    await harness.controller.readHistoricalRankingForTest(weekly: true);

    expect(harness.weeklyGets(), 1);
    expect(harness.sessionPosts(), 1);
    expect(harness.api.sessionSecret, 'secret-initial');
    expect(harness.controller.busy, isFalse);
  });

  test('foreground resume recovers an expired session', () async {
    final harness = await _Harness.start();
    addTearDown(harness.dispose);
    harness.expire();

    harness.controller.setAppForeground(false);
    harness.controller.setAppForeground(true);
    await harness.waitForPosts(2);

    expect(harness.sessionPosts(), 2);
    expect(harness.api.sessionSecret, 'secret-recovered');
    expect(harness.commandPosts(), 0);
    expect(harness.identity.activePlayerId, _player);
  });

  test('device registration 404 does not block readable recovery', () async {
    const channel = MethodChannel('pzd/device_signing');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          if (call.method == 'registerProof') {
            return const {
              'spkiBase64Url': 'proof',
              'signatureBase64Url': 'proof',
            };
          }
          return null;
        });
    addTearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );
    final harness = await _Harness.start(
      deviceRecovery: const SameDeviceRecovery(isSupportedDevice: _yes),
    );
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';

    await harness.controller.readHistoricalRankingForTest(weekly: true);

    expect(harness.registerPosts(), greaterThan(0));
    expect(harness.controller.debugSameDeviceRegistered, isFalse);
    expect(harness.api.sessionSecret, 'secret-recovered');
    expect(harness.controller.leaderboard['rows'], isA<List>());
  });

  test('active writer expiry does not mint a session from a read', () async {
    final harness = await _Harness.start();
    addTearDown(harness.dispose);
    harness.controller.seriesId = _session;
    harness.controller.route = const TournamentRoute(
      place: TournamentPlace.playing,
    );
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';
    final secret = harness.api.sessionSecret;

    await harness.controller.readHistoricalRankingForTest(weekly: true);

    expect(harness.sessionPosts(), 1);
    expect(harness.commandPosts(), 0);
    expect(harness.api.sessionSecret, secret);
    expect(harness.controller.busy, isFalse);
  });

  test('logout during recovery does not publish the late session', () async {
    final harness = await _Harness.start(holdRecoveryPost: true);
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';

    final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitForPosts(2);
    await harness.controller.invalidateTournamentGameplaySession(
      reason: 'logout',
    );
    harness.releaseRecovery();
    await pending;

    expect(harness.api.sessionSecret, isNull);
    expect(harness.identity.activePlayerId, _player);
  });
}

bool _yes() => true;

final class _Harness {
  _Harness._({
    required this.controller,
    required this.api,
    required this.identity,
    required this.directory,
    required this.sessionPosts,
    required this.weeklyGets,
    required this.commandPosts,
    required this.registerPosts,
    required this.releaseRecovery,
  });

  final TournamentController controller;
  final ScriptedUatApi api;
  final PracticeIdentityStore identity;
  final Directory directory;
  final int Function() sessionPosts;
  final int Function() weeklyGets;
  final int Function() commandPosts;
  final int Function() registerPosts;
  final void Function() releaseRecovery;

  static Future<_Harness> start({
    bool rejectFirstWeekly = false,
    int weeklyStatus = 200,
    bool holdRecoveryPost = false,
    SameDeviceRecovery? deviceRecovery,
  }) async {
    final directory = Directory.systemTemp.createTempSync(
      'pzd-session-read-recovery-',
    );
    final identity = PracticeIdentityStore(directory);
    await identity.load();
    late TournamentController controller;
    int liveExpiry() =>
        controller.debugUtcNow().toUtc().millisecondsSinceEpoch +
        const Duration(days: 2).inMilliseconds;
    var posts = 0;
    var weekly = 0;
    var commands = 0;
    var registers = 0;
    final gate = Completer<void>();
    late final ScriptedUatApi api;
    api = ScriptedUatApi((method, path, body) async {
      if (path == '/v1/tournament/session' && method == 'POST') {
        posts++;
        final initial = posts == 1;
        if (!initial) {
          if (holdRecoveryPost) await gate.future;
          return UatHttpResult(201, {
            'playerId': _player,
            'sessionId': _session,
            'sessionSecret': 'secret-recovered',
            'expiresAtMs': liveExpiry(),
          });
        }
        return UatHttpResult(201, {
          'playerId': _player,
          'sessionId': _session,
          'sessionSecret': 'secret-initial',
          'expiresAtMs': liveExpiry(),
        });
      }
      if (path == '/v1/tournament/session' && method == 'GET') {
        return const UatHttpResult(401, {
          'error': 'UNAUTHENTICATED',
        }, category: UatFailureCategory.unauthenticated);
      }
      if (path == '/v1/tournament/session' && method == 'PATCH') {
        return const UatHttpResult(401, {
          'error': 'UNAUTHENTICATED',
        }, category: UatFailureCategory.unauthenticated);
      }
      if (path.endsWith('/devices/register')) {
        registers++;
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      }
      if (path.contains('/leaderboards/weekly')) {
        weekly++;
        final status = rejectFirstWeekly && weekly == 1 ? 401 : weeklyStatus;
        if (status != 200) {
          return UatHttpResult(
            status,
            {'error': status == 401 ? 'UNAUTHENTICATED' : 'FORBIDDEN'},
            category: status == 401
                ? UatFailureCategory.unauthenticated
                : UatFailureCategory.client,
          );
        }
        return const UatHttpResult(200, {'rows': <Object>[], 'state': 'OPEN'});
      }
      if (path.contains('/commands')) {
        commands++;
        return const UatHttpResult(200, {});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer player-a',
        playerLabel: 'A',
      ),
      api: api,
      deviceRecovery: deviceRecovery,
      stateDirectory: directory,
      identity: identity,
      haptics: const SilentTournamentHaptics(),
    );
    await controller.refreshTournament(origin: TournamentRefreshOrigin.startup);
    return _Harness._(
      controller: controller,
      api: api,
      identity: identity,
      directory: directory,
      sessionPosts: () => posts,
      weeklyGets: () => weekly,
      commandPosts: () => commands,
      registerPosts: () => registers,
      releaseRecovery: () {
        if (!gate.isCompleted) gate.complete();
      },
    );
  }

  void expire() {
    final expired = DateTime.now().toUtc().add(const Duration(days: 3));
    controller.debugUtcNow = () => expired;
  }

  Future<void> waitForPosts(int count) async {
    for (var i = 0; i < 50 && sessionPosts() < count; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    expect(sessionPosts(), greaterThanOrEqualTo(count));
  }

  Future<void> dispose() async {
    releaseRecovery();
    controller.dispose();
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  }
}
