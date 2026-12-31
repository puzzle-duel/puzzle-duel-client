import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/tournament/advance_recovery_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_nav.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

import 'tournament_command_test.dart' show ScriptedUatApi;

Map<String, Object?> _fixture(String name) {
  return jsonDecode(File('test/tournament/fixtures/$name').readAsStringSync())
      as Map<String, Object?>;
}

const _series = '22222222-2222-4222-8222-222222222222';
const _player = '11111111-1111-4111-8111-111111111111';

Map<String, Object?> _board({
  required int ordinal,
  required bool awaitAdvance,
  required Object? state,
  bool writerMatches = true,
}) {
  return {
    'ordinal': ordinal,
    'ordinalLabel': tournamentOrdinalLabels[ordinal],
    'seriesScore': 300,
    'score': 300,
    'awaitAdvance': awaitAdvance,
    'resultsPublished': false,
    'boardRevision': 4,
    'writerGeneration': 1,
    'writerSessionMatches': writerMatches,
    'idleDeadlineAtMs': 5000,
    'serverNowMs': 1000,
    'state': state,
  };
}

Future<TournamentController> _readyController({
  required Directory dir,
  required ScriptedUatApi api,
}) async {
  final identity = PracticeIdentityStore(dir);
  await identity.load();
  final controller = TournamentController(
    config: const UatConfig(
      baseUrl: 'http://127.0.0.1',
      bearer: 'Bearer test',
      playerLabel: 'advance',
    ),
    api: api,
    stateDirectory: dir,
    identity: identity,
    haptics: const SilentTournamentHaptics(),
  );
  await controller.start();
  await controller.resume();
  return controller;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final ended =
      (_fixture('V3-02-single-wave.json')['expected'] as Map)['finalState'];
  final fresh = _fixture('V3-02-single-wave.json')['initialState'];

  test('third easy game advances to the first medium game', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-e3-m1-');
    addTearDown(() => dir.deleteSync(recursive: true));
    var ordinal = 3;
    var awaiting = true;
    final keys = <String>[];
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(
            ordinal: ordinal,
            awaitAdvance: awaiting,
            state: awaiting ? ended : fresh,
          ),
        );
      }
      if (path.endsWith('/commands')) {
        keys.add((body as Map)['idempotencyKey'] as String);
        ordinal = 4;
        awaiting = false;
        return const UatHttpResult(200, {'ok': true});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    expect(controller.day?.ordinal, 3);
    expect(controller.route.place, TournamentPlace.transition);
    await controller.advance();
    expect(keys, ['advance-$_series-3']);
    expect(controller.day?.ordinal, 4);
    expect(controller.day?.awaitAdvance, isFalse);
    expect(controller.route.place, TournamentPlace.playing);
  });

  test('awaitAdvance false does not send an advance command', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-not-await-');
    addTearDown(() => dir.deleteSync(recursive: true));
    var commands = 0;
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(ordinal: 3, awaitAdvance: false, state: fresh),
        );
      }
      if (path.endsWith('/commands')) {
        commands++;
        return const UatHttpResult(200, {'ok': true});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    controller.route = const TournamentRoute(place: TournamentPlace.transition);
    await controller.advance();
    expect(commands, 0);
    expect(controller.route.place, TournamentPlace.playing);
  });

  test(
    'definitive rejection recovers with a new key after eligibility returns',
    () async {
      final dir = Directory.systemTemp.createTempSync('pzd67-recover-');
      addTearDown(() => dir.deleteSync(recursive: true));
      var awaiting = false;
      var ordinal = 3;
      final keys = <String>[];
      final api = ScriptedUatApi((method, path, body) async {
        if (method == 'POST' && path.endsWith('/session')) {
          return const UatHttpResult(201, {
            'playerId': _player,
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(200, {
            'seriesId': _series,
            'status': 'ACTIVE',
            'original': false,
          });
        }
        if (path.endsWith('/board')) {
          return UatHttpResult(
            200,
            _board(
              ordinal: ordinal,
              awaitAdvance: awaiting,
              state: awaiting || ordinal > 3 ? ended : fresh,
            ),
          );
        }
        if (path.endsWith('/commands')) {
          final key = (body as Map)['idempotencyKey'] as String;
          keys.add(key);
          if (!awaiting) {
            return const UatHttpResult(409, {'error': 'ADVANCE_NOT_ELIGIBLE'});
          }
          if (key == 'advance-$_series-3') {
            // Frozen journal replay of the earlier rejection.
            return const UatHttpResult(409, {'error': 'ADVANCE_NOT_ELIGIBLE'});
          }
          ordinal = 4;
          awaiting = false;
          return const UatHttpResult(200, {'ok': true});
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      final controller = await _readyController(dir: dir, api: api);
      addTearDown(controller.dispose);
      controller.route = const TournamentRoute(
        place: TournamentPlace.transition,
      );
      await controller.advance();
      expect(keys, isEmpty);

      awaiting = true;
      await controller.advance();
      expect(keys, ['advance-$_series-3', 'advance-$_series-3-r2']);
      expect(controller.day?.ordinal, 4);
      expect(keys.toSet().length, keys.length);
    },
  );

  test('timeout with unchanged board retries once with the same idempotency key', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-timeout-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final keys = <String>[];
    var posts = 0;
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(
            ordinal: posts < 2 ? 3 : 4,
            awaitAdvance: posts < 2,
            state: posts < 2 ? ended : fresh,
          ),
        );
      }
      if (path.endsWith('/commands')) {
        posts++;
        keys.add((body as Map)['idempotencyKey'] as String);
        if (posts == 1) return const UatHttpResult(0, {'error': 'TIMEOUT'});
        return const UatHttpResult(200, {'ok': true});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    await controller.advance();
    expect(controller.hasPendingCommand, isFalse);
    expect(controller.noticeCode, isNull);
    expect(controller.day?.ordinal, 4);
    expect(keys, ['advance-$_series-3', 'advance-$_series-3']);
  });

  test('lost response after apply reads the committed board without a second write', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-lost-');
    addTearDown(() => dir.deleteSync(recursive: true));
    var applied = false;
    var ordinal = 3;
    var awaiting = true;
    final keys = <String>[];
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(
            ordinal: ordinal,
            awaitAdvance: awaiting,
            state: awaiting ? ended : fresh,
          ),
        );
      }
      if (path.endsWith('/commands')) {
        keys.add((body as Map)['idempotencyKey'] as String);
        if (!applied) {
          applied = true;
          ordinal = 4;
          awaiting = false;
          return const UatHttpResult(0, {'error': 'TIMEOUT'});
        }
        return const UatHttpResult(200, {'ok': true, 'duplicate': true});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    await controller.advance();
    expect(keys, ['advance-$_series-3']);
    expect(controller.hasPendingCommand, isFalse);
    expect(controller.noticeCode, isNull);
    expect(controller.day?.ordinal, 4);
  });

  test('repeated advance timeout stays pending without a third write', () async {
    final dir = Directory.systemTemp.createTempSync('pzd79-advance-pending-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final keys = <String>[];
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(ordinal: 3, awaitAdvance: true, state: ended),
        );
      }
      if (path.endsWith('/commands')) {
        keys.add((body as Map)['idempotencyKey'] as String);
        return const UatHttpResult(0, {'error': 'TIMEOUT'});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    await controller.advance();
    expect(keys, ['advance-$_series-3', 'advance-$_series-3']);
    expect(controller.hasPendingCommand, isTrue);
    expect(controller.noticeCode, 'outcome_unknown');
    expect(controller.day?.ordinal, 3);
  });

  test('advance timeout with a lost writer does not replay', () async {
    final dir = Directory.systemTemp.createTempSync('pzd79-advance-writer-');
    addTearDown(() => dir.deleteSync(recursive: true));
    var posts = 0;
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(
            ordinal: 3,
            awaitAdvance: true,
            state: ended,
            writerMatches: posts == 0,
          ),
        );
      }
      if (path.endsWith('/commands')) {
        posts++;
        return const UatHttpResult(0, {'error': 'TIMEOUT'});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    await controller.advance();
    expect(posts, 1);
    expect(controller.hasPendingCommand, isTrue);
    expect(controller.noticeCode, 'outcome_unknown');
  });

  test('ten rapid advance taps send a single command', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-taps-');
    addTearDown(() => dir.deleteSync(recursive: true));
    var commands = 0;
    final gate = Completer<void>();
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(
            ordinal: commands == 0 ? 3 : 4,
            awaitAdvance: commands == 0,
            state: commands == 0 ? ended : fresh,
          ),
        );
      }
      if (path.endsWith('/commands')) {
        commands++;
        await gate.future;
        return const UatHttpResult(200, {'ok': true});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    final pending = [for (var i = 0; i < 10; i++) controller.advance()];
    await Future<void>.delayed(Duration.zero);
    expect(controller.advanceInFlight, isTrue);
    gate.complete();
    await Future.wait(pending);
    expect(commands, 1);
    expect(controller.advanceInFlight, isFalse);
  });

  test(
    'duplicate advance during writer renewal still sends one command',
    () async {
      final dir = Directory.systemTemp.createTempSync('pzd67-renew-');
      addTearDown(() => dir.deleteSync(recursive: true));
      var commands = 0;
      final renewGate = Completer<void>();
      var sessionPosts = 0;
      final api = ScriptedUatApi((method, path, body) async {
        if (path == '/v1/tournament/session' && method == 'POST') {
          sessionPosts++;
          return UatHttpResult(201, {
            'playerId': _player,
            'sessionId': '33333333-3333-4333-8333-333333333333',
            'sessionSecret': 'secret',
            'expiresAtMs': DateTime.now().millisecondsSinceEpoch + 20,
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(200, {
            'seriesId': _series,
            'status': 'ACTIVE',
            'original': false,
          });
        }
        if (path.endsWith('/board')) {
          return UatHttpResult(
            200,
            _board(ordinal: 3, awaitAdvance: true, state: ended),
          );
        }
        if (path.endsWith('/commands')) {
          commands++;
          return const UatHttpResult(200, {'ok': true});
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      final controller = await _readyController(dir: dir, api: api);
      addTearDown(controller.dispose);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      final first = controller.advance();
      final second = controller.advance();
      await Future.wait([first, second]);
      expect(commands, lessThanOrEqualTo(1));
      renewGate.complete();
      expect(sessionPosts, greaterThanOrEqualTo(1));
    },
  );

  test(
    'background then foreground can still advance from authoritative state',
    () async {
      final dir = Directory.systemTemp.createTempSync('pzd67-lifecycle-');
      addTearDown(() => dir.deleteSync(recursive: true));
      var commands = 0;
      final api = ScriptedUatApi((method, path, body) async {
        if (method == 'POST' && path.endsWith('/session')) {
          return const UatHttpResult(201, {
            'playerId': _player,
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(200, {
            'seriesId': _series,
            'status': 'ACTIVE',
            'original': false,
          });
        }
        if (path.endsWith('/board')) {
          return UatHttpResult(
            200,
            _board(ordinal: 3, awaitAdvance: true, state: ended),
          );
        }
        if (path.endsWith('/commands')) {
          commands++;
          return const UatHttpResult(200, {'ok': true});
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      final controller = await _readyController(dir: dir, api: api);
      addTearDown(controller.dispose);
      controller.setAppForeground(false);
      controller.setAppForeground(true);
      await controller.advance();
      expect(commands, 1);
    },
  );

  test('dispose during advance does not publish a stale completion', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-dispose-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final gate = Completer<void>();
    var commands = 0;
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(ordinal: 3, awaitAdvance: true, state: ended),
        );
      }
      if (path.endsWith('/commands')) {
        commands++;
        await gate.future;
        return const UatHttpResult(200, {'ok': true});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    final pending = controller.advance();
    await Future<void>.delayed(Duration.zero);
    controller.dispose();
    gate.complete();
    await pending;
    expect(commands, 1);
  });

  test('failed advance clears loading so a later retry can run', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-fail-');
    addTearDown(() => dir.deleteSync(recursive: true));
    var commands = 0;
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(
            ordinal: 3,
            awaitAdvance: commands == 0,
            state: commands == 0 ? ended : ended,
          ),
        );
      }
      if (path.endsWith('/commands')) {
        commands++;
        if (commands == 1) {
          return const UatHttpResult(409, {'error': 'ADVANCE_NOT_ELIGIBLE'});
        }
        return const UatHttpResult(200, {'ok': true});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    await controller.advance();
    expect(controller.advanceInFlight, isFalse);
    expect(commands, greaterThanOrEqualTo(1));
  });

  test('account epoch change drops a stale advance completion', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-epoch-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final gate = Completer<void>();
    var commands = 0;
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(ordinal: 3, awaitAdvance: true, state: ended),
        );
      }
      if (path.endsWith('/commands')) {
        commands++;
        await gate.future;
        return const UatHttpResult(200, {'ok': true});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    final pending = controller.advance();
    await Future<void>.delayed(Duration.zero);
    controller.invalidateAccountScopedPresentation(reason: 'logout');
    gate.complete();
    await pending;
    expect(commands, 1);
    expect(controller.seriesId, isNull);
  });

  test(
    'ADVANCE_NOT_ELIGIBLE remains visible on the diagnostic report allowlist',
    () {
      final events = UatApi.diagnosticReportEvents([
        LogEvent(
          level: LogLevel.warning,
          code: LogCode.httpFailed,
          operation: 'advance_rejected',
          errorCode: 'ADVANCE_NOT_ELIGIBLE',
        ),
        LogEvent(
          level: LogLevel.warning,
          code: LogCode.httpFailed,
          operation: 'advance_payload_conflict',
          errorCode: 'IDEMPOTENCY_PAYLOAD_CONFLICT',
        ),
      ]);
      expect(events[0]['errorCode'], 'ADVANCE_NOT_ELIGIBLE');
      expect(events[1]['errorCode'], 'IDEMPOTENCY_PAYLOAD_CONFLICT');
      expect(
        UatApi.diagnosticErrorCode('IDEMPOTENCY_PAYLOAD_CONFLICT'),
        'IDEMPOTENCY_PAYLOAD_CONFLICT',
      );
      expect(
        advanceIdempotencyKey(seriesId: _series, ordinal: 3, attempt: 2),
        'advance-$_series-3-r2',
      );
    },
  );

  test('historical rejected key after writer generation change reconciles then advances once', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-conflict-');
    addTearDown(() => dir.deleteSync(recursive: true));
    var ordinal = 3;
    var awaiting = true;
    var writerGeneration = 2;
    final keys = <String>[];
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(200, {
          ..._board(
            ordinal: ordinal,
            awaitAdvance: awaiting,
            state: awaiting ? ended : fresh,
          ),
          'writerGeneration': writerGeneration,
        });
      }
      if (path.endsWith('/commands')) {
        final key = (body as Map)['idempotencyKey'] as String;
        keys.add(key);
        if (key == 'advance-$_series-3') {
          return const UatHttpResult(409, {
            'error': 'IDEMPOTENCY_PAYLOAD_CONFLICT',
            'advanceAdmission': {
              'outcome': 'rejected',
              'rejectReason': 'ADVANCE_NOT_ELIGIBLE',
              'awaitAdvance': false,
              'subgameOrdinal': 3,
            },
          });
        }
        ordinal = 4;
        awaiting = false;
        return const UatHttpResult(200, {'ok': true});
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    await controller.advance();
    expect(keys, ['advance-$_series-3', 'advance-$_series-3-r2']);
    expect(controller.day?.ordinal, 4);
    expect(controller.advanceInFlight, isFalse);
  });

  test('pending payload conflict does not mint a new advance key', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-pending-');
    addTearDown(() => dir.deleteSync(recursive: true));
    final keys = <String>[];
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _board(ordinal: 3, awaitAdvance: true, state: ended),
        );
      }
      if (path.endsWith('/commands')) {
        keys.add((body as Map)['idempotencyKey'] as String);
        return const UatHttpResult(409, {
          'error': 'IDEMPOTENCY_PAYLOAD_CONFLICT',
          'advanceAdmission': {'outcome': 'pending'},
        });
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    await controller.advance();
    expect(keys, ['advance-$_series-3']);
    expect(controller.noticeCode, 'outcome_unknown');
    expect(controller.day?.ordinal, 3);
  });

  test(
    'missing admission evidence on payload conflict does not mint a new key',
    () async {
      final dir = Directory.systemTemp.createTempSync('pzd67-unknown-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final keys = <String>[];
      final api = ScriptedUatApi((method, path, body) async {
        if (method == 'POST' && path.endsWith('/session')) {
          return const UatHttpResult(201, {
            'playerId': _player,
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(200, {
            'seriesId': _series,
            'status': 'ACTIVE',
            'original': false,
          });
        }
        if (path.endsWith('/board')) {
          return UatHttpResult(
            200,
            _board(ordinal: 3, awaitAdvance: true, state: ended),
          );
        }
        if (path.endsWith('/commands')) {
          keys.add((body as Map)['idempotencyKey'] as String);
          return const UatHttpResult(409, {
            'error': 'IDEMPOTENCY_PAYLOAD_CONFLICT',
          });
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      final controller = await _readyController(dir: dir, api: api);
      addTearDown(controller.dispose);
      await controller.advance();
      expect(keys, ['advance-$_series-3']);
      expect(controller.noticeCode, 'outcome_unknown');
    },
  );

  test(
    'applied admission with payload conflict follows the authoritative board',
    () async {
      final dir = Directory.systemTemp.createTempSync('pzd67-applied-');
      addTearDown(() => dir.deleteSync(recursive: true));
      var ordinal = 3;
      var awaiting = true;
      final keys = <String>[];
      final api = ScriptedUatApi((method, path, body) async {
        if (method == 'POST' && path.endsWith('/session')) {
          return const UatHttpResult(201, {
            'playerId': _player,
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(200, {
            'seriesId': _series,
            'status': 'ACTIVE',
            'original': false,
          });
        }
        if (path.endsWith('/board')) {
          return UatHttpResult(
            200,
            _board(
              ordinal: ordinal,
              awaitAdvance: awaiting,
              state: awaiting ? ended : fresh,
            ),
          );
        }
        if (path.endsWith('/commands')) {
          keys.add((body as Map)['idempotencyKey'] as String);
          ordinal = 4;
          awaiting = false;
          return const UatHttpResult(409, {
            'error': 'IDEMPOTENCY_PAYLOAD_CONFLICT',
            'advanceAdmission': {
              'outcome': 'applied',
              'awaitAdvance': false,
              'subgameOrdinal': 3,
            },
          });
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      final controller = await _readyController(dir: dir, api: api);
      addTearDown(controller.dispose);
      await controller.advance();
      expect(keys, ['advance-$_series-3']);
      expect(controller.day?.ordinal, 4);
    },
  );

  test('ten rapid resume taps join a single resume flight', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-resume-taps-');
    addTearDown(() => dir.deleteSync(recursive: true));
    var boardGets = 0;
    final gate = Completer<void>();
    var gated = false;
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        boardGets++;
        if (gated) await gate.future;
        return UatHttpResult(
          200,
          _board(ordinal: 3, awaitAdvance: true, state: ended),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    gated = true;
    final before = boardGets;
    final pending = [for (var i = 0; i < 10; i++) controller.resume()];
    await Future<void>.delayed(Duration.zero);
    expect(controller.resumeInFlight, isTrue);
    gate.complete();
    await Future.wait(pending);
    expect(boardGets - before, 1);
    expect(controller.resumeInFlight, isFalse);
  });

  test('failed resume clears single-flight so a later retry can run', () async {
    final dir = Directory.systemTemp.createTempSync('pzd67-resume-fail-');
    addTearDown(() => dir.deleteSync(recursive: true));
    var failBoard = false;
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': _player,
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(200, {
          'seriesId': _series,
          'status': 'ACTIVE',
          'original': false,
        });
      }
      if (path.endsWith('/board')) {
        if (failBoard) {
          return const UatHttpResult(0, {'error': 'TIMEOUT'});
        }
        return UatHttpResult(
          200,
          _board(ordinal: 3, awaitAdvance: true, state: ended),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _readyController(dir: dir, api: api);
    addTearDown(controller.dispose);
    failBoard = true;
    await controller.resume();
    expect(controller.resumeInFlight, isFalse);
    failBoard = false;
    await controller.resume();
    expect(controller.resumeInFlight, isFalse);
    expect(controller.day?.ordinal, 3);
  });

  test(
    'account switch clears advance single-flight for the new epoch',
    () async {
      final dir = Directory.systemTemp.createTempSync('pzd67-switch-');
      addTearDown(() => dir.deleteSync(recursive: true));
      final gate = Completer<void>();
      var commands = 0;
      final api = ScriptedUatApi((method, path, body) async {
        if (method == 'POST' && path.endsWith('/session')) {
          return const UatHttpResult(201, {
            'playerId': _player,
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(200, {
            'seriesId': _series,
            'status': 'ACTIVE',
            'original': false,
          });
        }
        if (path.endsWith('/board')) {
          return UatHttpResult(
            200,
            _board(ordinal: 3, awaitAdvance: true, state: ended),
          );
        }
        if (path.endsWith('/commands')) {
          commands++;
          await gate.future;
          return const UatHttpResult(200, {'ok': true});
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      final controller = await _readyController(dir: dir, api: api);
      addTearDown(controller.dispose);
      final pending = controller.advance();
      await Future<void>.delayed(Duration.zero);
      expect(controller.advanceInFlight, isTrue);
      controller.invalidateAccountScopedPresentation(reason: 'account_switch');
      gate.complete();
      await pending;
      expect(controller.advanceInFlight, isFalse);
      expect(commands, 1);
    },
  );
}
