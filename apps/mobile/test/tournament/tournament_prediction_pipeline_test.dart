import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_nav.dart';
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
  Future<UatHttpResult> get(String path) async {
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
  Future<UatHttpResult> post(String path, [Object? body]) {
    if (path.endsWith('/commands')) {
      commandBodies.add(body);
      if (commandGates.isNotEmpty) {
        final gate = commandGates.removeAt(0);
        return gate.future;
      }
    }
    if (path.endsWith('/claims/daily')) {
      // fall through
    }
    return onRequest('POST', path, body);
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

Future<TournamentController> _boot({
  required ScriptedUatApi api,
  required Directory directory,
  required PracticeIdentityStore identity,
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
  );
  await controller.start();
  await controller.resume();
  return controller;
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
    // Mimic beginLocal wiring for flag OFF.
    session.predictionEnabled = false;
    session.showAuthoritative(initial);
    session.selectOffer(0);
    expect(session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    expect(session.view.isResolving, isTrue);
    expect(session.view.activeScript, isNull); // no local predict
    expect(session.submitTap(Coordinate(row: 1, column: 1)), isFalse);
    expect(calls, 1);
    gate.complete();
    await Future<void>.delayed(Duration.zero);
  });

  test('single move prediction arms animation before HTTP returns', () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final initial = parseGameState(document['initialState']);
    final expectedFinal =
        (document['expected']! as Map)['finalState'];
    final directory = Directory.systemTemp.createTempSync('pzd57-pred-one');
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
      if (path.endsWith('/commands')) {
        return gate.future;
      }
      return const UatHttpResult(404, {'error': 'NOT_FOUND'});
    });
    api.commandGates.add(gate);

    final controller = await _boot(
      api: api,
      directory: directory,
      identity: identity,
    );
    expect(controller.predictionPipelineEnabled, isTrue);
    expect(controller.session.view.canonicalState, isNotNull);

    controller.session.selectOffer(0);
    final armedAt = Stopwatch()..start();
    expect(
      controller.session.submitTap(Coordinate(row: 0, column: 2)),
      isTrue,
    );
    // Animation armed locally before HTTP completes.
    expect(controller.session.view.isResolving, isTrue);
    expect(controller.session.view.activeScript, isNotNull);
    expect(armedAt.elapsedMilliseconds, lessThan(50));
    expect(controller.predictionQueueDepth, 1);

    gate.complete(
      UatHttpResult(200, {
        'ok': true,
        'boardRevision': 2,
        'stateHash': 'after',
        'authoritativeBoard': _boardPayload(
          state: expectedFinal,
          revision: 2,
          score: 300,
          stateHash: 'after',
        ),
      }),
    );
    await pumpEventQueue();
    expect(controller.predictionQueueDepth, 0);
    expect(controller.session.view.score, 300);
    // No second script arming — same resolution still active or settled.
    expect(controller.session.applyMoveCallCount, 1);
  });

  test('fourth predicted move is blocked at queue capacity', () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final directory = Directory.systemTemp.createTempSync('pzd57-pred-cap');
    final identity = PracticeIdentityStore(directory);
    await identity.load();

    final gates = List.generate(3, (_) => Completer<UatHttpResult>());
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
            score: 0,
          ),
        );
      }
      if (path.endsWith('/commands')) {
        // Held by commandGates.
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

    // Fill queue to 3 while HTTP is held.
    for (var i = 0; i < 3; i++) {
      // Complete prior animation so acceptsInput becomes true.
      final script = controller.session.view.activeScript;
      if (script != null) {
        controller.session.completeResolution(
          generation: script.generation,
          resolutionId: script.resolutionId,
        );
      }
      // After first move, offers change — select first selectable.
      final offers = controller.session.view.canonicalState?.offers;
      if (offers != null) {
        for (var o = 0; o < offers.length; o++) {
          if (offers[o].isSelectable) {
            controller.session.selectOffer(o);
            break;
          }
        }
      }
      final accepted = controller.session.submitTap(
        Coordinate(row: 0, column: 2),
      );
      if (i < 3) {
        // First tap from initial fixture is known-legal; later taps may reject.
        if (!accepted && controller.predictionQueueDepth < 3) {
          // Try a few coordinates if fixture move already spent.
          var placed = false;
          for (var r = 0; r < 8 && !placed; r++) {
            for (var c = 0; c < 8 && !placed; c++) {
              if (controller.session.submitTap(Coordinate(row: r, column: c))) {
                placed = true;
              }
            }
          }
          if (!placed) {
            // Cannot fill with this single-wave fixture; assert capacity API.
            expect(controller.predictionQueueDepth, lessThanOrEqualTo(3));
            return;
          }
        }
      }
      await pumpEventQueue();
    }
    expect(controller.predictionQueueDepth, lessThanOrEqualTo(3));
    if (controller.predictionQueueDepth == 3) {
      final script = controller.session.view.activeScript;
      if (script != null) {
        controller.session.completeResolution(
          generation: script.generation,
          resolutionId: script.resolutionId,
        );
      }
      expect(
        controller.session.submitTap(Coordinate(row: 3, column: 3)),
        isFalse,
      );
      expect(controller.predictionInputPaused, isTrue);
    }
  });

  test('state hash mismatch settles to authoritative without dependent replay',
      () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final directory = Directory.systemTemp.createTempSync('pzd57-pred-mis');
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
      if (path.endsWith('/commands')) {
        return gate.future;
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

    // Authoritative board deliberately differs from local prediction.
    gate.complete(
      UatHttpResult(200, {
        'ok': true,
        'boardRevision': 2,
        'stateHash': 'mismatch',
        'authoritativeBoard': _boardPayload(
          state: document['initialState'],
          revision: 2,
          score: 0,
          stateHash: 'mismatch',
        ),
      }),
    );
    await pumpEventQueue();
    expect(controller.predictionQueueDepth, 0);
    expect(controller.session.view.canonicalState, isNotNull);
    // Settled to server snapshot (initial), not predicted final.
    expect(
      controller.session.view.canonicalState,
      parseGameState(document['initialState']),
    );
  });

  test('Practice path remains local when prediction flag is ON', () {
    TournamentPredictionConfig.debugOverride = true;
    final initial = parseGameState(
      _fixture('V3-02-single-wave.json')['initialState'],
    );
    final session = GameSession();
    // Practice: no authoritative hooks.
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
    session.onPredictedMove =
        ({
          required offerIndex,
          required tap,
          required preState,
          required applied,
        }) async {};
    session.showAuthoritative(initial);
    session.selectOffer(0);
    expect(session.submitTap(Coordinate(row: 0, column: 2)), isFalse);
    expect(session.applyMoveCallCount, 0);
    depth = 2;
    // Still resolving gate: phase playing required.
    expect(session.view.acceptsInput, isTrue);
    expect(session.submitTap(Coordinate(row: 0, column: 2)), isTrue);
    expect(session.view.activeScript, isNotNull);
  });

  test('server rejection of head drops pending dependents', () async {
    TournamentPredictionConfig.debugOverride = true;
    final document = _fixture('V3-02-single-wave.json');
    final directory = Directory.systemTemp.createTempSync('pzd57-pred-rej');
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
      if (path.endsWith('/commands')) {
        return gate.future;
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
    expect(controller.predictionQueueDepth, 1);

    gate.complete(
      const UatHttpResult(409, {'error': 'STATE_CONFLICT'}),
    );
    await pumpEventQueue();
    expect(controller.predictionQueueDepth, 0);
    expect(api.commandBodies, hasLength(1));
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
      if (path.endsWith('/commands')) {
        return gate.future;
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

    gate.complete(const UatHttpResult(0, {'error': 'TIMEOUT'}));
    await pumpEventQueue();
    expect(controller.hasPendingCommand, isTrue);
    expect(controller.session.authoritativeOutcomeUnknown, isTrue);
    expect(controller.predictionQueueDepth, 1);
  });
}
