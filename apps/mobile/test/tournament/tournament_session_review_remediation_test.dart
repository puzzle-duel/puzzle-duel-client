import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/same_device_recovery.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_nav.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import 'tournament_command_test.dart' show ScriptedUatApi;

const _player = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _otherPlayer = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const _session = '11111111-1111-4111-8111-111111111111';

void main() {
  // Historical session-secret read/recovery contract; active league reads
  // are covered separately by league_leaderboard_request_test.dart.

  TestWidgetsFlutterBinding.ensureInitialized();

  Future<_Probe> probe(int status, {bool timeout = false}) async {
    final harness = await _Harness.start(
      sessionGetStatus: status,
      timeout: timeout,
    );
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';
    await harness.controller.readHistoricalRankingForTest(weekly: true);
    return _Probe(harness.sessionPosts(), harness.api.sessionSecret);
  }

  test('session GET 401 opens one replacement', () async {
    final seen = await probe(401);
    expect(seen.posts, 2);
    expect(seen.secret, 'secret-recovered');
  });

  test('session GET 403 does not replace', () async {
    final seen = await probe(403);
    expect(seen.posts, 1);
    expect(seen.secret, 'secret-initial');
  });

  test('session GET 404 does not replace', () async {
    final seen = await probe(404);
    expect(seen.posts, 1);
    expect(seen.secret, 'secret-initial');
  });

  test('session GET 429 does not replace', () async {
    final seen = await probe(429);
    expect(seen.posts, 1);
    expect(seen.secret, 'secret-initial');
  });

  test('session GET 500 does not replace', () async {
    final seen = await probe(500);
    expect(seen.posts, 1);
    expect(seen.secret, 'secret-initial');
  });

  test('session GET 503 does not replace', () async {
    final seen = await probe(503);
    expect(seen.posts, 1);
    expect(seen.secret, 'secret-initial');
  });

  test('session GET timeout does not replace', () async {
    final seen = await probe(0, timeout: true);
    expect(seen.posts, 1);
    expect(seen.secret, 'secret-initial');
  });

  test('session GET offline does not replace', () async {
    final seen = await probe(0);
    expect(seen.posts, 1);
    expect(seen.secret, 'secret-initial');
  });

  test('valid GET session does not POST', () async {
    final harness = await _Harness.start(sessionGetStatus: 200);
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';
    await harness.controller.readHistoricalRankingForTest(weekly: true);
    expect(harness.sessionPosts(), 1);
    expect(harness.api.sessionSecret, 'secret-initial');
    expect(harness.weeklyGets(), 1);
  });

  test('malformed replacement does not clear the current secret', () async {
    for (final body in <Map<String, Object?>>[
      {'sessionId': _session, 'sessionSecret': 'next', 'expiresAtMs': 1},
      {'playerId': _player, 'sessionSecret': 'next', 'expiresAtMs': 1},
      {'playerId': _player, 'sessionId': _session, 'sessionSecret': 'next'},
      {
        'playerId': _player,
        'sessionId': _session,
        'sessionSecret': 'next',
        'expiresAtMs': 1,
      },
      {
        'playerId': 'not-a-uuid',
        'sessionId': _session,
        'sessionSecret': 'next',
        'expiresAtMs': 9,
      },
      {'playerId': _player, 'sessionId': _session, 'expiresAtMs': 9},
      {
        'playerId': _otherPlayer,
        'sessionId': _session,
        'sessionSecret': 'next',
        'expiresAtMs': 9,
      },
    ]) {
      final harness = await _Harness.start(replacement: body);
      addTearDown(harness.dispose);
      harness.expire();
      harness.controller.weeks = const ['2026-11-23'];
      harness.controller.weekStart = '2026-11-23';
      await harness.controller.readHistoricalRankingForTest(weekly: true);
      expect(harness.sessionPosts(), 2, reason: '$body');
      expect(harness.api.sessionSecret, 'secret-initial', reason: '$body');
      expect(harness.identity.activePlayerId, _player, reason: '$body');
    }
  });

  test('writer start during session GET blocks replacement', () async {
    final harness = await _Harness.start(holdSessionGet: true);
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';
    final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitForSessionGets(1);
    harness.controller.seriesId = _session;
    harness.controller.route = const TournamentRoute(
      place: TournamentPlace.playing,
    );
    harness.releaseSessionGet();
    await pending;
    expect(harness.sessionPosts(), 1);
    expect(harness.api.sessionSecret, 'secret-initial');
  });

  test('writer start during replacement POST blocks publication', () async {
    final harness = await _Harness.start(holdRecoveryPost: true);
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';
    final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitForPosts(2);
    harness.controller.seriesId = _session;
    harness.controller.route = const TournamentRoute(
      place: TournamentPlace.playing,
    );
    harness.releaseRecovery();
    await pending;
    expect(harness.api.sessionSecret, 'secret-initial');
    expect(harness.commandPosts(), 0);
  });

  test('writer start during device registration rolls back', () async {
    final harness = await _Harness.start(holdRecoveryRegister: true);
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';
    final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitForRegisters(2);
    harness.controller.seriesId = _session;
    harness.controller.route = const TournamentRoute(
      place: TournamentPlace.playing,
    );
    harness.releaseRegister();
    await pending;
    expect(harness.api.sessionSecret, 'secret-initial');
  });

  test('foreground PATCH 401 joins one readable recovery', () async {
    final harness = await _Harness.start(holdPatch: true);
    addTearDown(harness.dispose);
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';
    harness.controller.setAppForeground(true);
    await harness.waitForPatches(1);
    harness.expire();
    final reading = harness.controller.readHistoricalRankingForTest(weekly: true);
    harness.releasePatch();
    await reading;
    expect(harness.sessionPosts(), 2);
    expect(harness.api.sessionSecret, 'secret-recovered');
  });

  test('explicit refresh joins automatic recovery', () async {
    final harness = await _Harness.start(holdSessionGet: true);
    addTearDown(harness.dispose);
    harness.expire();
    final reading = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitForSessionGets(1);
    final refresh = harness.controller.refreshTournament(
      origin: TournamentRefreshOrigin.pullToRefresh,
    );
    harness.releaseSessionGet();
    await Future.wait([reading, refresh]);
    expect(harness.sessionPosts(), 2);
    expect(harness.api.sessionSecret, 'secret-recovered');
  });

  test('a new account epoch does not join the previous recovery', () async {
    final harness = await _Harness.start(
      holdRecoveryPost: true,
      unauthorizedWithoutSecret: true,
    );
    addTearDown(harness.dispose);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';
    final first = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitForPosts(2);
    harness.controller.markAccountStateUpdated();
    harness.releaseRecovery();
    await first;
    expect(harness.api.sessionSecret, isNot('secret-recovered'));
    await harness.controller.readHistoricalRankingForTest(weekly: true);
    expect(harness.sessionPosts(), 3);
    expect(harness.api.sessionSecret, 'secret-recovered');
  });

  test('dispose during recovery does not publish', () async {
    final harness = await _Harness.start(holdRecoveryPost: true);
    harness.expire();
    harness.controller.weeks = const ['2026-11-23'];
    harness.controller.weekStart = '2026-11-23';
    final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitForPosts(2);
    harness.controller.dispose();
    harness.releaseRecovery();
    await pending;
    expect(harness.api.sessionSecret, isNot('secret-recovered'));
    if (harness.directory.existsSync()) {
      harness.directory.deleteSync(recursive: true);
    }
  });

  test(
    'leaderboard retry shares one trace and report stays privacy-safe',
    () async {
      final harness = await _Harness.start(rejectFirstWeekly: true);
      addTearDown(harness.dispose);
      harness.controller.weeks = const ['2026-11-23'];
      harness.controller.weekStart = '2026-11-23';
      await harness.controller.readHistoricalRankingForTest(weekly: true);
      final traces = harness.api.getTraces.whereType<String>().toList();
    expect(traces.length, greaterThanOrEqualTo(2));
    expect(traces.toSet().length, 1);
    final sharedTrace = traces.first;
    expect(sharedTrace, matches(RegExp(r'^[a-f0-9]{32}$')));
      final secret = harness.api.sessionSecret!;
      final report = UatApi.diagnosticReportEvents([
        LogEvent(
          level: LogLevel.warning,
          code: LogCode.authExpired,
          operation: 'tournament_session_rejected',
          requestId: 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa',
          traceId: sharedTrace,
          httpStatus: 401,
          errorCode: 'UNAUTHENTICATED',
        ),
        LogEvent(
          level: LogLevel.info,
          code: LogCode.sessionRestored,
          operation: 'tournament_session_recovery_succeeded',
          requestId: 'bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb',
          traceId: sharedTrace,
        ),
      ]);
      final encoded = report.toString();
      expect(encoded.contains(secret), isFalse);
      expect(encoded.contains(sharedTrace), isTrue);
      expect(report.first['requestId'], isNot(report.last['requestId']));
      final submitted = await harness.api.sendDiagnosticReport();
      expect(submitted.status, isNot(201));
      expect(harness.sessionPosts(), 2);
    },
  );
}

final class _Probe {
  const _Probe(this.posts, this.secret);
  final int posts;
  final String? secret;
}

final class _Harness {
  _Harness._({
    required this.controller,
    required this.api,
    required this.identity,
    required this.directory,
    required this.sessionPosts,
    required this.weeklyGets,
    required this.commandPosts,
    required this.releaseRecovery,
    required this.releaseSessionGet,
    required this.releaseRegister,
    required this.releasePatch,
    required this.waitForPosts,
    required this.waitForSessionGets,
    required this.waitForRegisters,
    required this.waitForPatches,
  });

  final TournamentController controller;
  final ScriptedUatApi api;
  final PracticeIdentityStore identity;
  final Directory directory;
  final int Function() sessionPosts;
  final int Function() weeklyGets;
  final int Function() commandPosts;
  final void Function() releaseRecovery;
  final void Function() releaseSessionGet;
  final void Function() releaseRegister;
  final void Function() releasePatch;
  final Future<void> Function(int count) waitForPosts;
  final Future<void> Function(int count) waitForSessionGets;
  final Future<void> Function(int count) waitForRegisters;
  final Future<void> Function(int count) waitForPatches;

  static Future<_Harness> start({
    int sessionGetStatus = 401,
    bool timeout = false,
    bool holdSessionGet = false,
    bool holdRecoveryPost = false,
    bool holdRecoveryRegister = false,
    bool holdPatch = false,
    bool rejectFirstWeekly = false,
    bool unauthorizedWithoutSecret = false,
    Map<String, Object?>? replacement,
  }) async {
    final directory = Directory.systemTemp.createTempSync('pzd62-review-');
    final identity = PracticeIdentityStore(directory);
    await identity.load();
    await identity.bindAuthenticatedPlayer(_player);
    late TournamentController controller;
    int liveExpiry() =>
        controller.debugUtcNow().toUtc().millisecondsSinceEpoch +
        const Duration(days: 2).inMilliseconds;
    var posts = 0;
    var gets = 0;
    var weekly = 0;
    var commands = 0;
    var registers = 0;
    var patches = 0;
    final postGate = Completer<void>();
    final getGate = Completer<void>();
    final registerGate = Completer<void>();
    final patchGate = Completer<void>();
    late final ScriptedUatApi api;
    api = ScriptedUatApi((method, path, body) async {
      if (path == '/v1/tournament/session' && method == 'POST') {
        posts++;
        if (posts > 1 && holdRecoveryPost) await postGate.future;
        if (posts == 1) {
          return UatHttpResult(201, {
            'playerId': _player,
            'sessionId': _session,
            'sessionSecret': 'secret-initial',
            'expiresAtMs': liveExpiry(),
          });
        }
        final recovered =
            replacement ??
            {
              'playerId': _player,
              'sessionId': _session,
              'sessionSecret': 'secret-recovered',
              'expiresAtMs': liveExpiry(),
            };
        final bodyMap = Map<String, Object?>.from(recovered);
        if (replacement == null) bodyMap['expiresAtMs'] = liveExpiry();
        return UatHttpResult(201, bodyMap);
      }
      if (path == '/v1/tournament/session' && method == 'GET') {
        gets++;
        if (holdSessionGet) await getGate.future;
        if (sessionGetStatus == 0) {
          return UatHttpResult(
            0,
            {'error': timeout ? 'TIMEOUT' : 'OFFLINE'},
            category: timeout
                ? UatFailureCategory.responseTimeout
                : UatFailureCategory.offline,
          );
        }
        if (sessionGetStatus == 200) {
          return UatHttpResult(200, {
            'playerId': _player,
            'sessionId': _session,
            'expiresAtMs': liveExpiry(),
          });
        }
        return UatHttpResult(sessionGetStatus, {'error': 'UNAUTHENTICATED'});
      }
      if (path == '/v1/tournament/session' && method == 'PATCH') {
        patches++;
        if (holdPatch) await patchGate.future;
        return const UatHttpResult(401, {'error': 'UNAUTHENTICATED'});
      }
      if (path.endsWith('/devices/register')) {
        registers++;
        if (holdRecoveryRegister && registers > 1) await registerGate.future;
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      }
      if (path.contains('/leaderboards/weekly')) {
        weekly++;
        if (unauthorizedWithoutSecret &&
            (api.sessionSecret == null || api.sessionSecret!.isEmpty)) {
          return const UatHttpResult(401, {'error': 'UNAUTHENTICATED'});
        }
        if (rejectFirstWeekly && weekly == 1) {
          return const UatHttpResult(401, {'error': 'UNAUTHENTICATED'});
        }
        return const UatHttpResult(200, {'rows': <Object>[], 'state': 'OPEN'});
      }
      if (path.contains('/commands')) {
        commands++;
        return const UatHttpResult(200, {});
      }
      return const UatHttpResult(200, {});
    })..enrichVerifiedSessions = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('pzd/device_signing'),
          (call) async => call.method == 'registerProof'
              ? {'spkiBase64Url': 'abc', 'signatureBase64Url': 'def'}
              : null,
        );
    controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer player-a',
        playerLabel: 'A',
      ),
      api: api,
      deviceRecovery: SameDeviceRecovery(isSupportedDevice: () => true),
      stateDirectory: directory,
      identity: identity,
      haptics: const SilentTournamentHaptics(),
    );
    await controller.refreshTournament(origin: TournamentRefreshOrigin.startup);
    Future<void> wait(int Function() read, int count) async {
      for (var i = 0; i < 50 && read() < count; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(read(), greaterThanOrEqualTo(count));
    }

    return _Harness._(
      controller: controller,
      api: api,
      identity: identity,
      directory: directory,
      sessionPosts: () => posts,
      weeklyGets: () => weekly,
      commandPosts: () => commands,
      releaseRecovery: () {
        if (!postGate.isCompleted) postGate.complete();
      },
      releaseSessionGet: () {
        if (!getGate.isCompleted) getGate.complete();
      },
      releaseRegister: () {
        if (!registerGate.isCompleted) registerGate.complete();
      },
      releasePatch: () {
        if (!patchGate.isCompleted) patchGate.complete();
      },
      waitForPosts: (count) => wait(() => posts, count),
      waitForSessionGets: (count) => wait(() => gets, count),
      waitForRegisters: (count) => wait(() => registers, count),
      waitForPatches: (count) => wait(() => patches, count),
    );
  }

  void expire() {
    final expired = DateTime.now().toUtc().add(const Duration(days: 3));
    controller.debugUtcNow = () => expired;
  }

  Future<void> dispose() async {
    releaseRecovery();
    releaseSessionGet();
    releaseRegister();
    releasePatch();
    controller.dispose();
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  }
}
