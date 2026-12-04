import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_command_queue.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_prediction_config.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

Map<String, Object?> _fixture(String name) {
  return jsonDecode(File('test/tournament/fixtures/$name').readAsStringSync())
      as Map<String, Object?>;
}

final class ScriptedUatApi extends UatApi {
  ScriptedUatApi(this.onRequest)
    : super(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test');

  final List<Object?> commandBodies = [];
  final List<Completer<UatHttpResult>> commandGates = [];
  final Future<UatHttpResult> Function(String method, String path, Object? body)
  onRequest;

  @override
  Future<UatHttpResult> get(String path, {String? traceId}) async {
    final result = await onRequest('GET', path, null);
    if (path.endsWith('/calendar') && result.status == 404) {
      return UatHttpResult(200, _defaultCalendarFixture());
    }
    return result;
  }

  @override
  Future<UatHttpResult> patch(String path) => onRequest('PATCH', path, null);

  @override
  Future<UatHttpResult> delete(String path) => onRequest('DELETE', path, null);

  @override
  Future<UatHttpResult> post(
    String path, [
    Object? body,
    String? sessionSecretOverride,
  ]) async {
    sessionSecretOverride;
    if (path.endsWith('/commands')) {
      commandBodies.add(body);
      if (commandGates.isNotEmpty) {
        return commandGates.removeAt(0).future;
      }
    }
    final result = await onRequest('POST', path, body);
    // Legacy scripts omit session identity and expiry. Production adoption
    // still requires them; this double supplies the missing metadata.
    if (path != '/v1/tournament/session' ||
        result.status != 201 ||
        result.json is! Map) {
      return result;
    }
    final map = Map<String, Object?>.from(result.json as Map);
    final secret = map['sessionSecret']?.toString();
    if (secret == null || secret.isEmpty) return result;
    map.putIfAbsent('playerId', () => 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    map.putIfAbsent('sessionId', () => '11111111-1111-4111-8111-111111111111');
    map.putIfAbsent('expiresAtMs', () => 9000000000000);
    return UatHttpResult(result.status, map, category: result.category);
  }

  @override
  Future<UatHttpResult> postTraced(
    String path,
    Object? body, {
    required String traceId,
    String? sessionSecretOverride,
  }) {
    sessionSecretOverride;
    traceId;
    return post(path, body);
  }
}

Map<String, Object?> _defaultCalendarFixture() {
  final today = DateTime.now().toUtc();
  final dayStart = DateTime.utc(today.year, today.month, today.day);
  final mondayOffset = (dayStart.weekday + 6) % 7;
  final monday = dayStart.subtract(Duration(days: mondayOffset));
  final days = <Map<String, Object?>>[];
  for (var i = 0; i < 7; i++) {
    final date = monday.add(Duration(days: i));
    final iso = date.toIso8601String().substring(0, 10);
    final isToday = date == dayStart;
    final isFuture = date.isAfter(dayStart);
    days.add({
      'date': iso,
      'status': isFuture
          ? 'LOCKED_FUTURE'
          : isToday
          ? 'AVAILABLE_TODAY'
          : 'AVAILABLE_PAST',
      'isToday': isToday,
      'canStart': !isFuture,
      'canResume': false,
      'canViewResults': false,
      'completedBoardCount': 0,
      'totalBoardCount': 6,
    });
  }
  return {
    'weekStartUtc': monday.toIso8601String().substring(0, 10),
    'weekEndUtc': monday
        .add(const Duration(days: 6))
        .toIso8601String()
        .substring(0, 10),
    'serverNowMs': DateTime.now().toUtc().millisecondsSinceEpoch,
    'currentTournamentDate': dayStart.toIso8601String().substring(0, 10),
    'completedDayCount': 0,
    'playablePastDayCount': mondayOffset,
    'accountScoped': true,
    'days': days,
  };
}

Map<String, Object?> _boardPayload({
  required Object? state,
  required int revision,
  required int score,
  int writerGeneration = 1,
  String stateHash = 'hash',
  String seriesId = '11111111-1111-4111-8111-111111111111',
}) {
  return {
    'seriesId': seriesId,
    'ordinal': 1,
    'ordinalLabel': 'E1',
    'seriesScore': score,
    'score': score,
    'awaitAdvance': false,
    'resultsPublished': false,
    'boardRevision': revision,
    'writerGeneration': writerGeneration,
    'stateHash': stateHash,
    'idleDeadlineAtMs': 5000,
    'serverNowMs': 1000,
    'writerSessionMatches': true,
    'state': state,
  };
}

Future<TournamentController> _boot({
  required ScriptedUatApi api,
  required Directory directory,
  required PracticeIdentityStore identity,
  LocalKvStore? kv,
}) async {
  final controller = TournamentController(
    config: const UatConfig(
      baseUrl: 'http://127.0.0.1',
      bearer: 'Bearer test',
      playerLabel: 'prediction',
    ),
    api: api,
    stateDirectory: directory,
    identity: identity,
    haptics: const SilentTournamentHaptics(),
    kv: kv,
  );
  await controller.start();
  await controller.resume();
  return controller;
}

/// Throws on journal writes to exercise I/O failure fencing.
final class _FailJournalWritesKv implements LocalKvStore {
  final MemoryKvStore _inner = MemoryKvStore();

  @override
  Future<bool> exists(String name) => _inner.exists(name);

  @override
  Future<String?> read(String name) => _inner.read(name);

  @override
  Future<List<String>> listFileNames() => _inner.listFileNames();

  @override
  Future<void> writeAtomic(String name, String contents) async {
    if (name.startsWith('tournament-cmd-journal-')) {
      throw StateError('journal write failed');
    }
    await _inner.writeAtomic(name, contents);
  }
}

Coordinate _tap(List<dynamic> pair) =>
    Coordinate(row: pair[0] as int, column: pair[1] as int);

void main() {
  tearDown(() {
    TournamentPredictionConfig.debugOverride = null;
  });

  test('flag OFF preserves wait-for-POST animation gating', () async {
    TournamentPredictionConfig.debugOverride = false;
    final initial = parseGameState(
      _fixture('V3-02-single-wave.json')['initialState'],
    );
    final session = GameSession();
    final gate = Completer<void>();
    var calls = 0;
    session.onAuthoritativeTap = (offer, tap) {
      calls += 1;
      return gate.future;
    };
    session.predictionEnabled = false;
    session.showAuthoritative(initial);
    session.selectOffer(0);
    expect(session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    expect(session.view.activeScript, isNull);
    expect(session.submitTap(Coordinate(row: 1, column: 1)), isFalse);
    expect(calls, 1);
    gate.complete();
    await Future<void>.delayed(Duration.zero);
  });

  test('acknowledgePredictedMatch never clobbers later predicted board', () {
    TournamentPredictionConfig.debugOverride = true;
    final doc = _fixture('prediction-three-moves.json');
    final initial = parseGameState(doc['initialState']);
    final after1 = parseGameState((doc['statesAfter'] as List)[0]);
    final after3 = parseGameState((doc['statesAfter'] as List)[2]);
    final session = GameSession();
    session.predictionEnabled = true;
    session.showAuthoritative(initial);
    session.showAuthoritative(after3); // presentation ahead at prediction 3
    expect(session.view.canonicalState, after3);
    session.acknowledgePredictedMatch(); // ACK1 must not rewind to after1
    expect(session.view.canonicalState, after3);
    expect(session.view.canonicalState, isNot(after1));
  });

  test(
    'three consecutive predictions: capacity, FIFO, ACK preserves latest',
    () async {
      TournamentPredictionConfig.debugOverride = true;
      final doc = _fixture('prediction-three-moves.json');
      final moves = (doc['moves'] as List).cast<Map>();
      final statesAfter = doc['statesAfter'] as List;
      final directory = Directory.systemTemp.createTempSync('pzd57-3move');
      final identity = PracticeIdentityStore(directory);
      await identity.load();

      final gates = List.generate(3, (_) => Completer<UatHttpResult>());
      var confirmedRevision = 1;
      Object? boardState = doc['initialState'];
      final api = ScriptedUatApi((method, path, body) async {
        if (method == 'POST' && path.endsWith('/session')) {
          return const UatHttpResult(201, {
            'playerId': '11111111-1111-4111-8111-111111111111',
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(201, {
            'seriesId': '11111111-1111-4111-8111-111111111111',
            'status': 'ACTIVE',
            'original': true,
          });
        }
        if (path.endsWith('/board')) {
          return UatHttpResult(
            200,
            _boardPayload(
              state: boardState,
              revision: confirmedRevision,
              score: 0,
            ),
          );
        }
        if (path.endsWith('/commands')) {
          return const UatHttpResult(500, {'error': 'UNEXPECTED'});
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      api.commandGates.addAll(gates);

      final controller = await _boot(
        api: api,
        directory: directory,
        identity: identity,
      );

      for (var i = 0; i < 3; i++) {
        final script = controller.session.view.activeScript;
        if (script != null) {
          controller.session.completeResolution(
            generation: script.generation,
            resolutionId: script.resolutionId,
          );
        }
        final m = moves[i];
        controller.session.selectOffer(m['offerIndex'] as int);
        expect(
          controller.session.submitTap(_tap(m['tap'] as List)),
          isTrue,
          reason: 'move ${i + 1} must predict',
        );
        await pumpEventQueue();
      }

      expect(controller.predictionQueueDepth, 3);
      expect(api.commandBodies, hasLength(1)); // exactly one HTTP in flight
      expect(controller.moveInFlight, isTrue);

      // Fourth rejected at capacity.
      final script3 = controller.session.view.activeScript;
      if (script3 != null) {
        controller.session.completeResolution(
          generation: script3.generation,
          resolutionId: script3.resolutionId,
        );
      }
      controller.session.selectOffer(0);
      expect(
        controller.session.submitTap(Coordinate(row: 2, column: 2)),
        isFalse,
      );
      expect(controller.predictionInputPaused, isTrue);

      final latestPredicted = parseGameState(statesAfter[2]);
      expect(controller.session.view.canonicalState, latestPredicted);

      // ACK1 — presentation stays at prediction 3.
      boardState = statesAfter[0];
      confirmedRevision = 2;
      gates[0].complete(
        UatHttpResult(200, {
          'ok': true,
          'boardRevision': 2,
          'stateHash': 's1',
          'authoritativeBoard': _boardPayload(
            state: statesAfter[0],
            revision: 2,
            score: 300,
            stateHash: 's1',
          ),
        }),
      );
      await pumpEventQueue();
      expect(controller.session.view.canonicalState, latestPredicted);
      expect(controller.predictionQueueDepth, 2);
      expect(api.commandBodies, hasLength(2));

      // ACK2
      boardState = statesAfter[1];
      confirmedRevision = 3;
      gates[1].complete(
        UatHttpResult(200, {
          'ok': true,
          'boardRevision': 3,
          'stateHash': 's2',
          'authoritativeBoard': _boardPayload(
            state: statesAfter[1],
            revision: 3,
            score: 300,
            stateHash: 's2',
          ),
        }),
      );
      await pumpEventQueue();
      expect(controller.session.view.canonicalState, latestPredicted);
      expect(controller.predictionQueueDepth, 1);

      // ACK3 converges.
      boardState = statesAfter[2];
      confirmedRevision = 4;
      gates[2].complete(
        UatHttpResult(200, {
          'ok': true,
          'boardRevision': 4,
          'stateHash': 's3',
          'authoritativeBoard': _boardPayload(
            state: statesAfter[2],
            revision: 4,
            score: 300,
            stateHash: 's3',
          ),
        }),
      );
      await pumpEventQueue();
      expect(controller.predictionQueueDepth, 0);
      expect(controller.session.view.canonicalState, latestPredicted);
      expect(api.commandBodies, hasLength(3));
    },
  );

  test(
    'reject second with dependent drops pending without blind replay',
    () async {
      TournamentPredictionConfig.debugOverride = true;
      final doc = _fixture('prediction-three-moves.json');
      final moves = (doc['moves'] as List).cast<Map>();
      final directory = Directory.systemTemp.createTempSync('pzd57-rej2');
      final identity = PracticeIdentityStore(directory);
      await identity.load();

      final g1 = Completer<UatHttpResult>();
      final g2 = Completer<UatHttpResult>();
      final api = ScriptedUatApi((method, path, body) async {
        if (method == 'POST' && path.endsWith('/session')) {
          return const UatHttpResult(201, {
            'playerId': '11111111-1111-4111-8111-111111111111',
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(201, {
            'seriesId': '11111111-1111-4111-8111-111111111111',
            'status': 'ACTIVE',
            'original': true,
          });
        }
        if (path.endsWith('/board')) {
          return UatHttpResult(
            200,
            _boardPayload(state: doc['initialState'], revision: 1, score: 0),
          );
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      api.commandGates.addAll([g1, g2]);

      final controller = await _boot(
        api: api,
        directory: directory,
        identity: identity,
      );

      controller.session.selectOffer(moves[0]['offerIndex'] as int);
      expect(
        controller.session.submitTap(_tap(moves[0]['tap'] as List)),
        isTrue,
      );
      await pumpEventQueue();
      final s1 = controller.session.view.activeScript!;
      controller.session.completeResolution(
        generation: s1.generation,
        resolutionId: s1.resolutionId,
      );
      controller.session.selectOffer(moves[1]['offerIndex'] as int);
      expect(
        controller.session.submitTap(_tap(moves[1]['tap'] as List)),
        isTrue,
      );
      await pumpEventQueue();
      expect(controller.predictionQueueDepth, 2);

      // ACK1 success then reject head (former move2).
      g1.complete(
        UatHttpResult(200, {
          'ok': true,
          'boardRevision': 2,
          'stateHash': 's1',
          'authoritativeBoard': _boardPayload(
            state: (doc['statesAfter'] as List)[0],
            revision: 2,
            score: 300,
            stateHash: 's1',
          ),
        }),
      );
      await pumpEventQueue();
      g2.complete(const UatHttpResult(409, {'error': 'STATE_CONFLICT'}));
      await pumpEventQueue();
      expect(controller.predictionQueueDepth, 0);
      expect(api.commandBodies, hasLength(2));
    },
  );

  test('journal write failure settles unknown without POST', () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final directory = Directory.systemTemp.createTempSync('pzd57-jio');
    final identity = PracticeIdentityStore(directory);
    await identity.load();
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(201, {
          'seriesId': '11111111-1111-4111-8111-111111111111',
          'status': 'ACTIVE',
          'original': true,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _boardPayload(state: document['initialState'], revision: 1, score: 0),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    final controller = await _boot(
      api: api,
      directory: directory,
      identity: identity,
      kv: _FailJournalWritesKv(),
    );
    controller.session.selectOffer(0);
    expect(controller.session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    await pumpEventQueue();
    expect(api.commandBodies, isEmpty);
    expect(controller.session.authoritativeOutcomeUnknown, isTrue);
    expect(controller.predictionQueueDepth, 1);
    expect(controller.predictionInputPaused, isTrue);
  });

  test('immutable body is not rewritten on dispatch', () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final directory = Directory.systemTemp.createTempSync('pzd57-immut');
    final identity = PracticeIdentityStore(directory);
    await identity.load();

    final gate = Completer<UatHttpResult>();
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(201, {
          'seriesId': '11111111-1111-4111-8111-111111111111',
          'status': 'ACTIVE',
          'original': true,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _boardPayload(state: document['initialState'], revision: 1, score: 0),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    api.commandGates.add(gate);

    final controller = await _boot(
      api: api,
      directory: directory,
      identity: identity,
    );
    controller.session.selectOffer(0);
    expect(controller.session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    await pumpEventQueue();
    expect(api.commandBodies, hasLength(1));
    final posted = api.commandBodies.first as Map;
    final postedMove = Map<String, Object?>.from(
      (posted['move'] as Map).cast<String, Object?>(),
    );
    expect(postedMove['writerGeneration'], 1);
    expect(postedMove['expectedBoardRevision'], 1);
    // Attempting mutation must throw (unmodifiable).
    expect(() => posted['idempotencyKey'] = 'mutated', throwsUnsupportedError);
    gate.complete(
      UatHttpResult(200, {
        'ok': true,
        'boardRevision': 2,
        'stateHash': 'after',
        'authoritativeBoard': _boardPayload(
          state: (document['expected']! as Map)['finalState'],
          revision: 2,
          score: 300,
          stateHash: 'after',
        ),
      }),
    );
    await pumpEventQueue();
  });

  test('timeout keeps unknown head for idempotent retry', () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final directory = Directory.systemTemp.createTempSync('pzd57-pred-to');
    final identity = PracticeIdentityStore(directory);
    await identity.load();

    final gate = Completer<UatHttpResult>();
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(201, {
          'seriesId': '11111111-1111-4111-8111-111111111111',
          'status': 'ACTIVE',
          'original': true,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _boardPayload(state: document['initialState'], revision: 1, score: 0),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    api.commandGates.add(gate);

    final controller = await _boot(
      api: api,
      directory: directory,
      identity: identity,
    );
    controller.session.selectOffer(0);
    expect(controller.session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    await pumpEventQueue();
    gate.complete(const UatHttpResult(0, {'error': 'TIMEOUT'}));
    await pumpEventQueue();
    expect(controller.hasPendingCommand, isTrue);
    expect(controller.session.authoritativeOutcomeUnknown, isTrue);
    expect(controller.predictionQueueDepth, 1);
  });

  test('stale account-switch response does not mutate new queue', () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final directory = Directory.systemTemp.createTempSync('pzd57-stale');
    final identity = PracticeIdentityStore(directory);
    await identity.load();

    final gate = Completer<UatHttpResult>();
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(201, {
          'seriesId': '11111111-1111-4111-8111-111111111111',
          'status': 'ACTIVE',
          'original': true,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _boardPayload(state: document['initialState'], revision: 1, score: 0),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    api.commandGates.add(gate);

    final controller = await _boot(
      api: api,
      directory: directory,
      identity: identity,
    );
    controller.session.selectOffer(0);
    expect(controller.session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    await pumpEventQueue();
    final depthBefore = controller.predictionQueueDepth;
    controller.invalidateAccountScopedPresentation(reason: 'account_switch');
    gate.complete(
      UatHttpResult(200, {
        'ok': true,
        'boardRevision': 2,
        'stateHash': 'after',
        'authoritativeBoard': _boardPayload(
          state: (document['expected']! as Map)['finalState'],
          revision: 2,
          score: 300,
          stateHash: 'after',
        ),
      }),
    );
    await pumpEventQueue();
    expect(controller.predictionQueueDepth, 0);
    expect(depthBefore, 1);
  });

  test('Practice path remains local when prediction flag is ON', () {
    TournamentPredictionConfig.debugOverride = true;
    final initial = parseGameState(
      _fixture('V3-02-single-wave.json')['initialState'],
    );
    final session = GameSession();
    session.predictionEnabled = false;
    session.showAuthoritative(initial);
    session.selectOffer(0);
    expect(session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    expect(session.view.activeScript, isNotNull);
    expect(session.applyMoveCallCount, 1);
  });

  test('GameSession blocks predict when queue depth reaches capacity', () {
    TournamentPredictionConfig.debugOverride = true;
    final initial = parseGameState(
      _fixture('V3-02-single-wave.json')['initialState'],
    );
    final session = GameSession();
    var depth = 3;
    session.predictionEnabled = true;
    session.predictionQueueDepth = () => depth;
    session.predictionQueueCapacity = () => 3;
    session.onPredictedMove = ({
      required offerIndex,
      required tap,
      required preState,
      required applied,
      required moveTraceId,
      required moveClock,
    }) async {};
    session.showAuthoritative(initial);
    session.selectOffer(0);
    expect(session.submitTap(Coordinate(row: 0, column: 2)), isFalse);
    depth = 2;
    expect(session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
  });

  test(
    'timeout-after-commit: advanced revision resolves via original key/payload',
    () async {
      TournamentPredictionConfig.debugOverride = true;
      final document = _fixture('V3-02-single-wave.json');
      final finalState = (document['expected']! as Map)['finalState'];
      final directory = Directory.systemTemp.createTempSync('pzd57-toc');
      final identity = PracticeIdentityStore(directory);
      await identity.load();

      final gate1 = Completer<UatHttpResult>();
      final gate2 = Completer<UatHttpResult>();
      var boardRevision = 1;
      Object? boardState = document['initialState'];
      final api = ScriptedUatApi((method, path, body) async {
        if (method == 'POST' && path.endsWith('/session')) {
          return const UatHttpResult(201, {
            'playerId': '11111111-1111-4111-8111-111111111111',
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(201, {
            'seriesId': '11111111-1111-4111-8111-111111111111',
            'status': 'ACTIVE',
            'original': true,
          });
        }
        if (path.endsWith('/board')) {
          return UatHttpResult(
            200,
            _boardPayload(
              state: boardState,
              revision: boardRevision,
              score: boardRevision > 1 ? 300 : 0,
              stateHash: boardRevision > 1 ? 'after' : 'hash',
            ),
          );
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      api.commandGates.addAll([gate1, gate2]);

      final controller = await _boot(
        api: api,
        directory: directory,
        identity: identity,
      );
      controller.session.selectOffer(0);
      expect(
        controller.session.submitTap(Coordinate(row: 0, column: 2)),
        isTrue,
      );
      await pumpEventQueue();
      expect(api.commandBodies, hasLength(1));
      final originalBody = Map<String, Object?>.from(
        (api.commandBodies.first as Map).cast<String, Object?>(),
      );

      // Transport timeout while server may already have committed.
      gate1.complete(const UatHttpResult(0, {'error': 'TIMEOUT'}));
      await pumpEventQueue();
      expect(controller.session.authoritativeOutcomeUnknown, isTrue);
      expect(controller.predictionQueueDepth, 1);

      // Client learns revision advanced (timeout-after-commit).
      boardRevision = 2;
      boardState = finalState;
      controller.board = _boardPayload(
        state: finalState,
        revision: 2,
        score: 300,
        stateHash: 'after',
      );

      await controller.retryUnknown();
      await pumpEventQueue();
      expect(api.commandBodies, hasLength(2));
      final retryBody = api.commandBodies[1] as Map;
      expect(retryBody['idempotencyKey'], originalBody['idempotencyKey']);
      expect(
        (retryBody['move'] as Map)['expectedBoardRevision'],
        (originalBody['move'] as Map)['expectedBoardRevision'],
      );
      expect(
        (retryBody['move'] as Map)['writerGeneration'],
        (originalBody['move'] as Map)['writerGeneration'],
      );

      // Backend duplicateReplay: same key+payload returns frozen 200.
      gate2.complete(
        UatHttpResult(200, {
          'ok': true,
          'boardRevision': 2,
          'stateHash': 'after',
          'duplicateReplay': true,
          'authoritativeBoard': _boardPayload(
            state: finalState,
            revision: 2,
            score: 300,
            stateHash: 'after',
          ),
        }),
      );
      await pumpEventQueue();
      expect(controller.predictionQueueDepth, 0);
      expect(controller.session.authoritativeOutcomeUnknown, isFalse);
      expect(controller.predictionInputPaused, isFalse);
    },
  );

  test(
    'kill/relaunch restores unresolved journal and keeps input blocked',
    () async {
      TournamentPredictionConfig.debugOverride = true;
      final document = _fixture('V3-02-single-wave.json');
      final directory = Directory.systemTemp.createTempSync('pzd57-relaunch');

      ScriptedUatApi apiFor(Completer<UatHttpResult> gate) {
        final api = ScriptedUatApi((method, path, body) async {
          if (method == 'POST' && path.endsWith('/session')) {
            return const UatHttpResult(201, {
              'playerId': '11111111-1111-4111-8111-111111111111',
              'sessionSecret': 'secret',
            });
          }
          if (path.endsWith('/claims/daily')) {
            return const UatHttpResult(201, {
              'seriesId': '11111111-1111-4111-8111-111111111111',
              'status': 'ACTIVE',
              'original': true,
            });
          }
          if (path.endsWith('/board')) {
            return UatHttpResult(
              200,
              _boardPayload(
                state: document['initialState'],
                revision: 1,
                score: 0,
              ),
            );
          }
          return const UatHttpResult(404, {'error': 'NOT_FOUND'});
        });
        api.commandGates.add(gate);
        return api;
      }

      // Process A: timeout leaves durable journal.
      final identityA = PracticeIdentityStore(directory);
      await identityA.load();
      final gateA = Completer<UatHttpResult>();
      final controllerA = await _boot(
        api: apiFor(gateA),
        directory: directory,
        identity: identityA,
      );
      controllerA.session.selectOffer(0);
      expect(
        controllerA.session.submitTap(Coordinate(row: 0, column: 2)),
        isTrue,
      );
      await pumpEventQueue();
      gateA.complete(const UatHttpResult(0, {'error': 'TIMEOUT'}));
      await pumpEventQueue();
      expect(controllerA.session.authoritativeOutcomeUnknown, isTrue);
      final scope = identityA.activeScope.storageKey;
      final journal = TournamentCommandJournal(DirectoryKvStore(directory));
      expect(await journal.read(scope), isNotNull);
      controllerA.dispose();

      // Process B: relaunch binds journal for matching series/ordinal only.
      final identityB = PracticeIdentityStore(directory);
      await identityB.load();
      final gateB = Completer<UatHttpResult>();
      final controllerB = await _boot(
        api: apiFor(gateB),
        directory: directory,
        identity: identityB,
      );
      await pumpEventQueue();
      expect(controllerB.session.authoritativeOutcomeUnknown, isTrue);
      expect(controllerB.predictionQueueDepth, 1);
      expect(controllerB.predictionInputPaused, isTrue);
      // Unrelated manifest selection must not discard unresolved journal.
      controllerB.selectedTournamentDate = '2099-01-01';
      expect(await journal.read(scope), isNotNull);
      gateB.complete(const UatHttpResult(0, {'error': 'TIMEOUT'}));
      await pumpEventQueue();
    },
  );

  test('stale A→B callback during renewal performs zero shared mutations', () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final directory = Directory.systemTemp.createTempSync('pzd57-ab');
    final identity = PracticeIdentityStore(directory);
    await identity.load();

    final gate = Completer<UatHttpResult>();
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(201, {
          'seriesId': '11111111-1111-4111-8111-111111111111',
          'status': 'ACTIVE',
          'original': true,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _boardPayload(state: document['initialState'], revision: 1, score: 0),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    api.commandGates.add(gate);

    final controller = await _boot(
      api: api,
      directory: directory,
      identity: identity,
    );
    controller.session.selectOffer(0);
    expect(controller.session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    await pumpEventQueue();
    expect(controller.moveInFlight, isTrue);

    // Account B supersedes A mid-flight.
    controller.invalidateAccountScopedPresentation(reason: 'account_switch');
    expect(controller.predictionQueueDepth, 0);
    expect(controller.moveInFlight, isFalse);

    gate.complete(
      UatHttpResult(200, {
        'ok': true,
        'boardRevision': 2,
        'stateHash': 'after',
        'authoritativeBoard': _boardPayload(
          state: (document['expected']! as Map)['finalState'],
          revision: 2,
          score: 300,
          stateHash: 'after',
        ),
      }),
    );
    await pumpEventQueue();
    // Stale callback: no re-enqueue, no notice clobber, no haptics side-queue.
    expect(controller.predictionQueueDepth, 0);
    expect(controller.moveInFlight, isFalse);
    expect(controller.hasPendingCommand, isFalse);
  });

  test('writer generation change rejects non-recovering head', () async {
    TournamentPredictionConfig.debugOverride = true;
    final doc = _fixture('prediction-three-moves.json');
    final moves = (doc['moves'] as List).cast<Map>();
    final directory = Directory.systemTemp.createTempSync('pzd57-writer');
    final identity = PracticeIdentityStore(directory);
    await identity.load();

    final g1 = Completer<UatHttpResult>();
    var boardRevision = 1;
    Object? boardState = doc['initialState'];
    var writerGeneration = 1;
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(201, {
          'seriesId': '11111111-1111-4111-8111-111111111111',
          'status': 'ACTIVE',
          'original': true,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _boardPayload(
            state: boardState,
            revision: boardRevision,
            score: 0,
            writerGeneration: writerGeneration,
          ),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    api.commandGates.add(g1);

    final controller = await _boot(
      api: api,
      directory: directory,
      identity: identity,
    );
    controller.session.selectOffer(moves[0]['offerIndex'] as int);
    expect(controller.session.submitTap(_tap(moves[0]['tap'] as List)), isTrue);
    await pumpEventQueue();
    final s1 = controller.session.view.activeScript!;
    controller.session.completeResolution(
      generation: s1.generation,
      resolutionId: s1.resolutionId,
    );
    controller.session.selectOffer(moves[1]['offerIndex'] as int);
    expect(controller.session.submitTap(_tap(moves[1]['tap'] as List)), isTrue);
    await pumpEventQueue();
    expect(controller.predictionQueueDepth, 2);

    // ACK1 then bump writer before dependent dispatch.
    boardState = (doc['statesAfter'] as List)[0];
    boardRevision = 2;
    writerGeneration = 2;
    g1.complete(
      UatHttpResult(200, {
        'ok': true,
        'boardRevision': 2,
        'stateHash': 's1',
        'authoritativeBoard': _boardPayload(
          state: (doc['statesAfter'] as List)[0],
          revision: 2,
          score: 300,
          stateHash: 's1',
          writerGeneration: 2,
        ),
      }),
    );
    await pumpEventQueue();
    // Dependent must not POST with stale writer — queue cleared.
    expect(controller.predictionQueueDepth, 0);
    expect(api.commandBodies, hasLength(1));
  });

  test(
    'hard cutoff clears queue and keeps input blocked until reload ok',
    () async {
      TournamentPredictionConfig.debugOverride = true;
      final document = _fixture('V3-02-single-wave.json');
      final directory = Directory.systemTemp.createTempSync('pzd57-cutoff');
      final identity = PracticeIdentityStore(directory);
      await identity.load();

      final gate = Completer<UatHttpResult>();
      var failBoardReload = false;
      final api = ScriptedUatApi((method, path, body) async {
        if (method == 'POST' && path.endsWith('/session')) {
          return const UatHttpResult(201, {
            'playerId': '11111111-1111-4111-8111-111111111111',
            'sessionSecret': 'secret',
          });
        }
        if (path.endsWith('/claims/daily')) {
          return const UatHttpResult(201, {
            'seriesId': '11111111-1111-4111-8111-111111111111',
            'status': 'ACTIVE',
            'original': true,
          });
        }
        if (path.endsWith('/board')) {
          if (failBoardReload) {
            return const UatHttpResult(503, {'error': 'UNAVAILABLE'});
          }
          return UatHttpResult(
            200,
            _boardPayload(
              state: document['initialState'],
              revision: 1,
              score: 0,
            ),
          );
        }
        return const UatHttpResult(404, {'error': 'NOT_FOUND'});
      });
      api.commandGates.add(gate);

      final controller = await _boot(
        api: api,
        directory: directory,
        identity: identity,
      );
      controller.session.selectOffer(0);
      expect(
        controller.session.submitTap(Coordinate(row: 0, column: 2)),
        isTrue,
      );
      await pumpEventQueue();
      failBoardReload = true;
      gate.complete(const UatHttpResult(409, {'error': 'HARD_CUTOFF_EXPIRED'}));
      await pumpEventQueue();
      expect(controller.predictionQueueDepth, 0);
      // Reload failed → remain blocked.
      expect(controller.session.authoritativeOutcomeUnknown, isTrue);
      expect(controller.predictionInputPaused, isTrue);
    },
  );

  test('SERIES_TERMINAL publication settles without blind replay', () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final directory = Directory.systemTemp.createTempSync('pzd57-term');
    final identity = PracticeIdentityStore(directory);
    await identity.load();

    final gate = Completer<UatHttpResult>();
    final api = ScriptedUatApi((method, path, body) async {
      if (method == 'POST' && path.endsWith('/session')) {
        return const UatHttpResult(201, {
          'playerId': '11111111-1111-4111-8111-111111111111',
          'sessionSecret': 'secret',
        });
      }
      if (path.endsWith('/claims/daily')) {
        return const UatHttpResult(201, {
          'seriesId': '11111111-1111-4111-8111-111111111111',
          'status': 'ACTIVE',
          'original': true,
        });
      }
      if (path.endsWith('/board')) {
        return UatHttpResult(
          200,
          _boardPayload(state: document['initialState'], revision: 1, score: 0),
        );
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    api.commandGates.add(gate);

    final controller = await _boot(
      api: api,
      directory: directory,
      identity: identity,
    );
    controller.session.selectOffer(0);
    expect(controller.session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    await pumpEventQueue();
    gate.complete(const UatHttpResult(409, {'error': 'SERIES_TERMINAL'}));
    await pumpEventQueue();
    expect(controller.predictionQueueDepth, 0);
    expect(api.commandBodies, hasLength(1));
  });

  test('notePredictionAnimationFirstFrame emits contract phase name', () {
    TournamentPredictionConfig.debugOverride = true;
    final session = GameSession();
    session.predictionEnabled = true;
    session.predictionTraceId = 'a' * 32;
    session.predictionClock = Stopwatch()..start();
    String? phase;
    session.onPredictionPhase = (name, {required traceId, required clock}) {
      phase = name;
    };
    session.notePredictionAnimationFirstFrame();
    expect(phase, 'move_animation_first_frame');
    expect(RegExp(r'^[a-zA-Z0-9_-]{1,64}$').hasMatch(phase!), isTrue);
  });
}
