import 'dart:async';
import 'dart:convert';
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

const _playerA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _playerB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
const _sessionA = '11111111-1111-4111-8111-111111111111';
const _sessionB = '22222222-2222-4222-8222-222222222222';
const _sessionC = '33333333-3333-4333-8333-333333333333';

void main() {
  // Historical session-secret read/recovery contract; active league reads
  // are covered separately by league_leaderboard_request_test.dart.

  TestWidgetsFlutterBinding.ensureInitialized();
  const signer = MethodChannel('pzd/device_signing');

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(signer, (call) async {
          if (call.method == 'registerProof') {
            return <String, String>{
              'spkiBase64Url': 'public-key',
              'signatureBase64Url': 'signature',
            };
          }
          return null;
        });
    UatApi.captureTransportDiagnostics = false;
    UatApi.capturedTransportDiagnostics.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(signer, null);
    UatApi.captureTransportDiagnostics = false;
    UatApi.capturedTransportDiagnostics.clear();
  });

  test(
    'logout during device registration does not restore credentials',
    () async {
      final harness = await _Fence.start(holdSecondRegister: true);
      addTearDown(harness.dispose);
      harness.armLeaderboard();
      harness.expire();
      final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
      await harness.waitUntil(() => harness.registers >= 2);
      expect(harness.api.sessionSecret, 'secret-initial');
      expect(harness.controller.debugVerifiedSessionId, _sessionA);
      expect(harness.controller.debugVerifiedPlayerId, _playerA);

      harness.controller.invalidateAccountScopedPresentation(reason: 'logout');
      await harness.controller.invalidateTournamentGameplaySession(
        reason: 'logout',
      );
      await harness.controller.clearAuthenticatedPracticeScope();
      harness.releaseRegister();
      await pending;

      expect(harness.api.sessionSecret, isNull);
      expect(harness.controller.debugVerifiedPlayerId, isNull);
      expect(harness.controller.debugVerifiedSessionId, isNull);
      expect(harness.identity.activePlayerId, isNull);
      expect(harness.controller.debugSessionRenewalArmed, isFalse);
      expect(harness.persistedSecrets(), isNot(contains('secret-recovered')));
      expect(harness.posts, 2);
      expect(
        harness.controller.leaderboard['rows'],
        isNot(contains('secret-recovered')),
      );
    },
  );

  test('account switch during registration keeps the newer session', () async {
    final harness = await _Fence.start(holdSecondRegister: true);
    addTearDown(harness.dispose);
    harness.armLeaderboard();
    harness.expire();
    final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitUntil(() => harness.registers >= 2);
    expect(harness.api.sessionSecret, 'secret-initial');

    harness.controller.markAccountStateUpdated();
    harness.api.bearer = UatApi.normalizeBearer('Bearer player-b');
    harness.api.sessionSecret = 'secret-b';
    await harness.identity.bindAuthenticatedPlayer(_playerB);
    harness.releaseRegister();
    await pending;

    expect(harness.api.sessionSecret, 'secret-b');
    expect(harness.identity.activePlayerId, _playerB);
    expect(harness.controller.debugVerifiedSessionId, isNot(_sessionB));
    expect(harness.posts, 2);
  });

  test('newer recovery finishes before the old registration', () async {
    final harness = await _Fence.start(holdSecondRegister: true);
    addTearDown(harness.dispose);
    harness.armLeaderboard();
    harness.expire();
    final first = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitUntil(() => harness.registers >= 2);

    harness.controller.markAccountStateUpdated();
    await harness.controller.invalidateTournamentGameplaySession(
      reason: 'account_transition',
    );
    await harness.identity.bindAuthenticatedPlayer(_playerB);
    harness.replacement = {
      'playerId': _playerB,
      'sessionId': _sessionC,
      'sessionSecret': 'secret-new',
    };
    final second = harness.controller.readHistoricalRankingForTest(weekly: true);
    await second;

    expect(harness.api.sessionSecret, 'secret-new');
    expect(harness.controller.debugVerifiedPlayerId, _playerB);
    expect(harness.controller.debugVerifiedSessionId, _sessionC);
    expect(harness.identity.activePlayerId, _playerB);
    expect(harness.controller.debugSessionRenewalArmed, isTrue);
    expect(harness.persistedSecrets(), contains('secret-new'));
    final armedBeforeRelease = harness.controller.debugSessionRenewalArmed;

    harness.releaseRegister();
    await first;

    expect(harness.api.sessionSecret, 'secret-new');
    expect(harness.controller.debugVerifiedPlayerId, _playerB);
    expect(harness.controller.debugVerifiedSessionId, _sessionC);
    expect(harness.identity.activePlayerId, _playerB);
    expect(harness.controller.debugSessionRenewalArmed, armedBeforeRelease);
    expect(harness.persistedSecrets(), isNot(contains('secret-recovered')));
  });

  test('same-account relogin during identity bind is not cleared', () async {
    final harness = await _Fence.start();
    addTearDown(harness.dispose);
    harness.armLeaderboard();
    harness.expire();
    final gate = Completer<void>();
    harness.controller.debugBeforeIdentityBind = () => gate.future;
    final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitUntil(() => harness.registers >= 2);
    for (
      var i = 0;
      i < 20 && harness.controller.debugVerifiedSessionId != _sessionB;
      i++
    ) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(harness.controller.debugVerifiedSessionId, _sessionB);

    harness.controller.markAccountStateUpdated();
    await harness.controller.invalidateTournamentGameplaySession(
      reason: 'logout',
    );
    await harness.identity.bindAuthenticatedPlayer(_playerA);
    harness.api.sessionSecret = 'secret-relogin';
    gate.complete();
    await pending;

    expect(harness.api.sessionSecret, 'secret-relogin');
    expect(harness.identity.activePlayerId, _playerA);
    expect(harness.controller.debugSessionRenewalArmed, isFalse);
    expect(harness.controller.debugVerifiedSessionId, isNot(_sessionA));
  });

  test('dispose during registration does not publish the candidate', () async {
    final harness = await _Fence.start(holdSecondRegister: true);
    harness.armLeaderboard();
    harness.expire();
    final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitUntil(() => harness.registers >= 2);
    expect(harness.api.sessionSecret, 'secret-initial');
    harness.controller.dispose();
    harness.releaseRegister();
    await pending;
    expect(harness.api.sessionSecret, 'secret-initial');
    expect(harness.controller.debugVerifiedSessionId, _sessionA);
    expect(harness.persistedSecrets(), isNot(contains('secret-recovered')));
    if (harness.directory.existsSync()) {
      harness.directory.deleteSync(recursive: true);
    }
  });

  test(
    'ownership loss during identity bind does not clear the new player',
    () async {
      final harness = await _Fence.start();
      addTearDown(harness.dispose);
      harness.armLeaderboard();
      harness.expire();
      final gate = Completer<void>();
      harness.controller.debugBeforeIdentityBind = () => gate.future;
      final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
      await harness.waitUntil(() => harness.registers >= 2);
      for (
        var i = 0;
        i < 20 && harness.controller.debugVerifiedSessionId != _sessionB;
        i++
      ) {
        await Future<void>.delayed(Duration.zero);
      }

      harness.controller.markAccountStateUpdated();
      harness.api.sessionSecret = 'secret-b';
      await harness.identity.bindAuthenticatedPlayer(_playerB);
      final timer = harness.controller.debugSessionRenewalArmed;
      gate.complete();
      await pending;

      expect(harness.identity.activePlayerId, _playerB);
      expect(harness.api.sessionSecret, 'secret-b');
      expect(harness.controller.debugSessionRenewalArmed, timer);
    },
  );

  test('provisional session is hidden from writer and other reads', () async {
    final harness = await _Fence.start(holdSecondRegister: true);
    addTearDown(harness.dispose);
    harness.armLeaderboard();
    harness.expire();
    final first = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitUntil(() => harness.registers >= 2);
    final seen = harness.api.sessionSecret;
    harness.controller.seriesId = _sessionA;
    harness.controller.route = const TournamentRoute(
      place: TournamentPlace.playing,
    );
    await harness.controller.advance();
    final second = harness.controller.readHistoricalRankingForTest(weekly: true);
    await Future<void>.delayed(Duration.zero);

    expect(seen, 'secret-initial');
    expect(harness.api.sessionSecret, 'secret-initial');
    expect(harness.controller.debugVerifiedSessionId, _sessionA);
    expect(harness.commands, 0);
    expect(harness.posts, 2);
    harness.controller.seriesId = null;
    harness.controller.route = const TournamentRoute(
      place: TournamentPlace.weekly,
    );
    final joined = harness.controller.readHistoricalRankingForTest(weekly: true);
    await Future<void>.delayed(Duration.zero);
    expect(harness.posts, 2);
    harness.releaseRegister();
    await Future.wait([first, second, joined]);
    expect(harness.posts, 2);
    expect(harness.api.sessionSecret, 'secret-recovered');
  });

  test('malformed session GET does not succeed the leaderboard read', () async {
    final harness = await _Fence.start(sessionGet: _malformed);
    addTearDown(harness.dispose);
    _seedRows(harness);
    harness.expire();
    await harness.controller.readHistoricalRankingForTest(weekly: true);
    _expectReadFailed(harness, 'MALFORMED_REQUEST', observed: 200);
    expect(harness.posts, 1);
  });

  test('player mismatch does not succeed the leaderboard read', () async {
    final harness = await _Fence.start(
      sessionGet: () => {
        'playerId': _playerB,
        'sessionId': _sessionA,
        'expiresAtMs': 9,
      },
    );
    addTearDown(harness.dispose);
    _seedRows(harness);
    harness.expire();
    await harness.controller.readHistoricalRankingForTest(weekly: true);
    _expectReadFailed(harness, 'PLAYER_MISMATCH', observed: 200);
  });

  test(
    'malformed replacement POST does not succeed the leaderboard read',
    () async {
      final harness = await _Fence.start();
      addTearDown(harness.dispose);
      harness.replacement = {
        'playerId': _playerA,
        'sessionId': _sessionB,
        'expiresAtMs': 9,
      };
      _seedRows(harness);
      harness.expire();
      await harness.controller.readHistoricalRankingForTest(weekly: true);
      _expectReadFailed(harness, 'MALFORMED_REQUEST', observed: 201);
      expect(harness.api.sessionSecret, 'secret-initial');
      expect(harness.identity.activePlayerId, _playerA);
    },
  );

  test('stale recovery does not publish leaderboard success', () async {
    final harness = await _Fence.start(holdSessionGet: true);
    addTearDown(harness.dispose);
    _seedRows(harness);
    harness.expire();
    final pending = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitUntil(() => harness.sessionGets >= 1);
    harness.controller.markAccountStateUpdated();
    harness.releaseGet();
    await pending;
    expect(harness.controller.leaderboard['rows'], [
      {'score': 10},
    ]);
    expect(harness.controller.leaderboard.containsKey('error'), isFalse);
    expect(harness.controller.busy, isFalse);
    expect(harness.api.sessionSecret, 'secret-initial');
  });

  test('replacement POST shares the originating trace', () async {
    UatApi.captureTransportDiagnostics = true;
    final harness = await _Fence.start(rejectFirstWeekly: true);
    addTearDown(harness.dispose);
    UatApi.capturedTransportDiagnostics.clear();
    harness.api.postTraces.clear();
    harness.controller.debugSessionEvents = [];
    harness.armLeaderboard();
    await harness.controller.readHistoricalRankingForTest(weekly: true);

    final http = UatApi.capturedTransportDiagnostics
        .where((event) => event.traceId != null)
        .toList();
    final traces = http.map((event) => event.traceId).toSet();
    expect(traces, hasLength(1));
    expect(traces.single, matches(RegExp(r'^[a-f0-9]{32}$')));
    final requestIds = http.map((event) => event.requestId).toSet();
    expect(requestIds.length, http.length);
    expect(
      http.map((event) => event.httpVerb).toList(),
      containsAll([HttpVerb.get, HttpVerb.post]),
    );
    expect(harness.api.postTraces, [traces.single]);

    final report = UatApi.diagnosticReportEvents(http);
    final encoded = jsonEncode(report);
    expect(encoded, contains(traces.single));
    expect(encoded, isNot(contains('secret-initial')));
    expect(encoded, isNot(contains('secret-recovered')));
    expect(encoded, isNot(contains('Bearer')));
  });

  test('joined reads keep their own traces', () async {
    final harness = await _Fence.start(holdRecoveryPost: true);
    addTearDown(harness.dispose);
    harness.controller.debugSessionEvents = [];
    harness.armLeaderboard();
    harness.expire();
    final first = harness.controller.readHistoricalRankingForTest(weekly: true);
    await harness.waitUntil(() => harness.posts >= 2);
    final second = harness.controller.readHistoricalRankingForTest(weekly: true);
    await Future<void>.delayed(Duration.zero);
    harness.releasePost();
    await Future.wait([first, second]);

    expect(harness.posts, 2);
    expect(harness.api.postTraces, hasLength(1));
    final joins = harness.controller.debugSessionEvents!
        .where(
          (event) => event.operation == 'tournament_session_recovery_joined',
        )
        .map((event) => event.traceId)
        .toSet();
    expect(joins.length, greaterThanOrEqualTo(2));
    expect(joins, contains(harness.api.postTraces.single));
  });
}

void _seedRows(_Fence harness) {
  harness.controller.route = const TournamentRoute(
    place: TournamentPlace.weekly,
  );
  harness.controller.leaderboard = {
    'rows': [
      {'score': 10},
    ],
  };
  harness.controller.weeks = const ['2026-11-23'];
  harness.controller.weekStart = '2026-11-23';
  harness.controller.nextCursor = 'cursor-1';
}

void _expectReadFailed(_Fence harness, String code, {required int observed}) {
  expect(harness.controller.leaderboard['rows'], [
    {'score': 10},
  ]);
  expect(harness.controller.nextCursor, 'cursor-1');
  expect(harness.controller.leaderboard.containsKey('error'), isFalse);
  expect(harness.controller.busy, isFalse);
  expect(harness.controller.tournamentNoticeCode, code);
  final logged = harness.controller.debugSessionEvents!.where(
    (event) => event.errorCode == code && event.httpStatus == observed,
  );
  expect(logged, isNotEmpty);
}

Map<String, Object?> _malformed() => {
  'playerId': _playerA,
  'sessionId': _sessionA,
};

final class _Fence {
  _Fence._({
    required this.controller,
    required this.api,
    required this.identity,
    required this.directory,
    required this.releaseRegister,
    required this.releaseGet,
    required this.releasePost,
  });

  final TournamentController controller;
  final ScriptedUatApi api;
  final PracticeIdentityStore identity;
  final Directory directory;
  final void Function() releaseRegister;
  final void Function() releaseGet;
  final void Function() releasePost;
  var posts = 0;
  var registers = 0;
  var sessionGets = 0;
  var commands = 0;
  Map<String, Object?>? replacement;

  static Future<_Fence> start({
    bool holdSecondRegister = false,
    bool holdSessionGet = false,
    bool holdRecoveryPost = false,
    bool rejectFirstWeekly = false,
    Map<String, Object?> Function()? sessionGet,
  }) async {
    final directory = Directory.systemTemp.createTempSync('pzd62-fence-');
    final identity = PracticeIdentityStore(directory);
    await identity.load();
    await identity.bindAuthenticatedPlayer(_playerA);
    late TournamentController controller;
    late _Fence harness;
    int liveExpiry() =>
        controller.debugUtcNow().toUtc().millisecondsSinceEpoch +
        const Duration(days: 2).inMilliseconds;
    final registerGate = Completer<void>();
    final getGate = Completer<void>();
    final postGate = Completer<void>();
    var weekly = 0;
    late final ScriptedUatApi api;
    api = ScriptedUatApi((method, path, body) async {
      if (path == '/v1/tournament/session' && method == 'POST') {
        harness.posts++;
        if (harness.posts > 1 && holdRecoveryPost) await postGate.future;
        if (harness.posts == 1) {
          return UatHttpResult(201, {
            'playerId': _playerA,
            'sessionId': _sessionA,
            'sessionSecret': 'secret-initial',
            'expiresAtMs': liveExpiry(),
          });
        }
        final bodyMap = Map<String, Object?>.from(
          harness.replacement ??
              {
                'playerId': _playerA,
                'sessionId': _sessionB,
                'sessionSecret': 'secret-recovered',
              },
        );
        bodyMap.putIfAbsent('expiresAtMs', liveExpiry);
        return UatHttpResult(201, bodyMap);
      }
      if (path == '/v1/tournament/session' && method == 'GET') {
        harness.sessionGets++;
        if (holdSessionGet) await getGate.future;
        final fields = sessionGet?.call();
        if (fields != null) {
          final map = Map<String, Object?>.from(fields);
          if (map['expiresAtMs'] == 9) map['expiresAtMs'] = liveExpiry();
          return UatHttpResult(200, map);
        }
        return const UatHttpResult(401, {'error': 'UNAUTHENTICATED'});
      }
      if (path.endsWith('/devices/register')) {
        harness.registers++;
        if (holdSecondRegister && harness.registers == 2) {
          await registerGate.future;
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      }
      if (path.contains('/leaderboards/weekly')) {
        weekly++;
        if (api.sessionSecret == null || api.sessionSecret!.isEmpty) {
          return const UatHttpResult(401, {'error': 'UNAUTHENTICATED'});
        }
        if (rejectFirstWeekly && weekly == 1) {
          return const UatHttpResult(401, {'error': 'UNAUTHENTICATED'});
        }
        return const UatHttpResult(200, {
          'rows': [
            {'score': 1},
          ],
        });
      }
      if (path.contains('/commands')) {
        harness.commands++;
        return const UatHttpResult(200, {});
      }
      return const UatHttpResult(200, {});
    })..enrichVerifiedSessions = false;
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
    controller.debugSessionEvents = [];
    harness = _Fence._(
      controller: controller,
      api: api,
      identity: identity,
      directory: directory,
      releaseRegister: () {
        if (!registerGate.isCompleted) registerGate.complete();
      },
      releaseGet: () {
        if (!getGate.isCompleted) getGate.complete();
      },
      releasePost: () {
        if (!postGate.isCompleted) postGate.complete();
      },
    );
    await controller.refreshTournament(origin: TournamentRefreshOrigin.startup);
    return harness;
  }

  void armLeaderboard() {
    controller.weeks = const ['2026-11-23'];
    controller.weekStart = '2026-11-23';
  }

  void expire() {
    final expired = DateTime.now().toUtc().add(const Duration(days: 3));
    controller.debugUtcNow = () => expired;
  }

  Future<void> waitUntil(bool Function() ready) async {
    for (var i = 0; i < 50 && !ready(); i++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(ready(), isTrue);
  }

  List<String> persistedSecrets() {
    final file = File('${directory.path}/pzd-uat-session.json');
    if (!file.existsSync()) return const [];
    final saved = jsonDecode(file.readAsStringSync());
    if (saved is! Map) return const [];
    final sessions = saved['sessions'];
    if (sessions is! Map) return const [];
    return [
      for (final value in sessions.values)
        if (value is Map && value['secret'] != null) value['secret'].toString(),
    ];
  }

  Future<void> dispose() async {
    releaseRegister();
    releaseGet();
    releasePost();
    controller.dispose();
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  }
}
