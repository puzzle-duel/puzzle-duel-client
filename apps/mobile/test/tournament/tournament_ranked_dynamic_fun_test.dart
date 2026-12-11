import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_haptics.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_celestial_feedback_config.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/ranked_rules.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_prediction_config.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

const _seriesId = '11111111-1111-4111-8111-111111111111';

TournamentDynamicFunState _dfd(int seed) =>
    (generateTournamentDynamicFunChallenge(
      difficulty: DifficultyProfile.easy,
      subgameSeed: seed,
    ) as TournamentDynamicFunChallenge).state;

GameState _legacy() => parseGameState(
  (jsonDecode(
    File('test/tournament/fixtures/V3-02-single-wave.json').readAsStringSync(),
  ) as Map<String, Object?>)['initialState'],
);

Move _firstLegal(TournamentDynamicFunState s) {
  for (var r = 0; r < s.board.boardSize; r++) {
    for (var c = 0; c < s.board.boardSize; c++) {
      final move = Move(
        offerIndex: 0,
        tap: Coordinate(row: r, column: c),
      );
      if (applyTournamentDynamicFunMove(s, move).result is MoveApplied) {
        return move;
      }
    }
  }
  throw StateError('no legal move');
}

Map<String, Object?> _boardPayload(Object? state, int revision, int score) => {
  'seriesId': _seriesId,
  'ordinal': 1,
  'ordinalLabel': 'E1',
  'seriesScore': score,
  'score': score,
  'awaitAdvance': false,
  'resultsPublished': false,
  'boardRevision': revision,
  'writerGeneration': 1,
  'stateHash': state is Map && state['contract'] == kCelestialRankedRules
      ? state['stateHash'] : 'h$revision',
  'idleDeadlineAtMs': 5000,
  'serverNowMs': 1000,
  'writerSessionMatches': true,
  'state': state,
};

final class _Api extends UatApi {
  _Api(this.onRequest)
    : super(baseUrl: 'http://127.0.0.1', bearer: 'Bearer test');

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
  Future<UatHttpResult> post(
    String path, [
    Object? body,
    String? sessionSecretOverride,
  ]) async {
    final result = await onRequest('POST', path, body);
    if (path != '/v1/tournament/session' || result.json is! Map) return result;
    return UatHttpResult(result.status, {
      ...(result.json as Map<String, Object?>),
      'playerId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'sessionId': _seriesId,
      'expiresAtMs': 9000000000000,
    });
  }

  @override
  Future<UatHttpResult> postTraced(
    String path,
    Object? body, {
    required String traceId,
    String? sessionSecretOverride,
  }) => post(path, body);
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

final class _Harness {
  _Harness(this.controller, this.sfx, this.audio);
  final TournamentController controller;
  final RecordingGameSfx sfx;
  final RecordingGameplay2Audio audio;
}

/// Boots onto a board whose `state` is [initial]; the first command answers
/// with [afterMove] (an authoritative board state).
Future<_Harness> _boot(
  Object? initial, {
  Object? Function()? afterMove,
  Object? Function()? receipt,
  Future<void>? commandGate,
}) async {
  final directory = Directory.systemTemp.createTempSync('pzd64-1c');
  final identity = PracticeIdentityStore(directory);
  await identity.load();
  Object? boardState = initial;
  var revision = 1;
  final api = _Api((method, path, body) async {
    if (method == 'POST' && path.endsWith('/session')) {
      return const UatHttpResult(201, {'sessionSecret': 'secret'});
    }
    if (path.endsWith('/claims/daily')) {
      return const UatHttpResult(201, {
        'seriesId': _seriesId,
        'status': 'ACTIVE',
        'original': true,
      });
    }
    if (path.endsWith('/board')) {
      return UatHttpResult(200, _boardPayload(boardState, revision, 0));
    }
    if (path.endsWith('/commands') && afterMove != null) {
      if (commandGate != null) await commandGate;
      boardState = afterMove();
      revision += 1;
      return UatHttpResult(200, {
        'ok': true,
        'boardRevision': revision,
        'stateHash': _boardPayload(boardState, revision, 0)['stateHash'],
        if (receipt != null) 'admissionResult': receipt(),
        'authoritativeBoard': _boardPayload(boardState, revision, 0),
      });
    }
    return const UatHttpResult(404, {'error': 'NOT_FOUND'});
  });
  final sfx = RecordingGameSfx();
  final audio = RecordingGameplay2Audio();
  TournamentController.debugCelestialFactory = ({required hapticsEnabled}) =>
      Gameplay2PracticeFeedbackController(
        audio: audio,
        haptics: Gameplay2HapticDirector(transport: RecordingHapticTransport()),
        hapticsEnabled: hapticsEnabled,
      );
  final controller = TournamentController(
    config: const UatConfig(
      baseUrl: 'http://127.0.0.1',
      bearer: 'Bearer test',
      playerLabel: 'pzd64',
    ),
    api: api,
    stateDirectory: directory,
    identity: identity,
    haptics: const SilentTournamentHaptics(),
    sfx: sfx,
  );
  await controller.start();
  await controller.resume();
  return _Harness(controller, sfx, audio);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    PracticeCelestialFeedbackConfig.debugOverride = true;
  });
  tearDown(() {
    PracticeCelestialFeedbackConfig.debugOverride = null;
    TournamentPredictionConfig.debugOverride = null;
    TournamentCelestialConfig.debugOverride = null;
    TournamentController.debugCelestialFactory = null;
  });

  group('parseRankedBoardState', () {
    test('legacy board parses exactly as before', () {
      final legacy = _legacy();
      final snapshot = parseRankedBoardState(legacy.toJson());
      expect(snapshot.isDynamicFun, isFalse);
      expect(snapshot.board, legacy);
    });

    test('Dynamic Fun envelope exposes board and supply', () {
      final s = _dfd(17);
      final snapshot = parseRankedBoardState(s.toJson());
      expect(snapshot.isDynamicFun, isTrue);
      expect(snapshot.board, s.board);
      expect(snapshot.dynamicFun, s);
    });

    test('unknown contract and forged envelope fail closed', () {
      final json = _dfd(17).toJson();
      expect(
        () => parseRankedBoardState({...json, 'contract': 'core-001.v5'}),
        throwsFormatException,
      );
      expect(
        () => parseRankedBoardState({...json, 'mathVersion': 'native'}),
        throwsA(isA<TournamentDynamicFunFormatException>()),
      );
      expect(() => parseRankedBoardState(const []), throwsFormatException);
    });
  });

  group('rankedPresentationResolver', () {
    test('legacy boards keep CORE-001.v3 applyMove', () {
      expect(
        identical(
          rankedPresentationResolver(
            preEnvelope: null,
            authoritativeEnvelope: null,
          ),
          applyMove,
        ),
        isTrue,
      );
    });

    test('replays the authoritative trace when envelopes agree', () {
      final pre = _dfd(17);
      final move = _firstLegal(pre);
      final after = applyTournamentDynamicFunMove(pre, move).state;
      final result = rankedPresentationResolver(
        preEnvelope: pre,
        authoritativeEnvelope: after,
      )(pre.board, move);
      expect(result, isA<MoveApplied>());
      expect((result as MoveApplied).finalState, after.board);
    });

    test('any disagreement yields a non-applied result (server wins)', () {
      final pre = _dfd(17);
      final move = _firstLegal(pre);
      final other = _dfd(18);
      final resolve = rankedPresentationResolver(
        preEnvelope: pre,
        authoritativeEnvelope: other,
      );
      expect(resolve(pre.board, move), isA<MoveUnsafe>());
      expect(
        rankedPresentationResolver(
          preEnvelope: null,
          authoritativeEnvelope: other,
        )(pre.board, move),
        isA<MoveUnsafe>(),
      );
    });
  });

  group('TournamentController with a Dynamic Fun series', () {
    test(
      'adopts the envelope; prediction stays off even if flagged on',
      () async {
        TournamentPredictionConfig.debugOverride = true;
        final s = _dfd(17);
        final h = await _boot(s.toJson());
        expect(h.controller.rankedDynamicFunActive, isTrue);
        expect(h.controller.session.view.canonicalState, s.board);
        expect(h.controller.session.predictionEnabled, isFalse);
        expect(h.controller.rankedCelestial, isNotNull);
      },
    );

    test('user selection routes once to shared Celestial audio', () async {
      final pre = _dfd(17);
      final h = await _boot(pre.toJson());
      final session = h.controller.session;
      final turns = session.view.canonicalState!.turnsUsed;
      final index = _firstLegal(pre).offerIndex;
      final before = session.view.selectedOfferIndex;
      session.selectOffer(index);
      final after = session.view.selectedOfferIndex;
      expect(after, index);
      h.controller.noteSelection(before: before, after: after);
      h.controller.noteSelection(before: after, after: after);
      h.controller.noteSelection(before: after, after: null);
      h.controller.notifyListeners();
      expect(h.audio.events, [Gameplay2SfxId.selection]);
      expect(h.sfx.events, isEmpty);
      expect(session.view.canonicalState!.turnsUsed, turns);
      h.controller.setSound(false);
      h.controller.noteSelection(before: null, after: index);
      expect(h.audio.events, [Gameplay2SfxId.selection]);
    });

    test('legacy series keeps legacy cues and no Celestial', () async {
      final h = await _boot(_legacy().toJson());
      expect(h.controller.rankedDynamicFunActive, isFalse);
      expect(h.controller.rankedCelestial, isNull);
    });

    test(
      'accepted move shows the authoritative board; no legacy duplicate cues',
      () async {
        final pre = _dfd(17);
        final move = _firstLegal(pre);
        final after = applyTournamentDynamicFunMove(pre, move).state;
        final h = await _boot(pre.toJson(), afterMove: after.toJson);
        h.sfx.events.clear();
        h.controller.session.selectOffer(move.offerIndex);
        expect(h.controller.session.submitTap(move.tap), isTrue);
        await pumpEventQueue();
        expect(h.controller.session.view.canonicalState, after.board);
        expect(
          h.controller.session.view.activeScript,
          isNotNull,
          reason: 'animation replays the server-agreed trace',
        );
        expect(
          h.sfx.events.where(
            (e) => e == GameSfxEvent.place || e == GameSfxEvent.clear,
          ),
          isEmpty,
          reason: 'Celestial owns placement/clear cues for Dynamic Fun',
        );
      },
    );

    test('authoritative mismatch settles to the server board', () async {
      final pre = _dfd(17);
      final move = _firstLegal(pre);
      final forged = applyTournamentDynamicFunMove(
        _dfd(18),
        _firstLegal(_dfd(18)),
      ).state;
      final h = await _boot(pre.toJson(), afterMove: forged.toJson);
      h.controller.session.selectOffer(move.offerIndex);
      expect(h.controller.session.submitTap(move.tap), isTrue);
      await pumpEventQueue();
      expect(h.controller.session.view.canonicalState, forged.board);
      expect(h.controller.session.view.activeScript, isNull);
    });

    test('account switch clears the ranked envelope and Celestial', () async {
      final h = await _boot(_dfd(17).toJson());
      expect(h.controller.rankedDynamicFunActive, isTrue);
      h.controller.invalidateAccountScopedPresentation(reason: 'test');
      expect(h.controller.rankedDynamicFunActive, isFalse);
      expect(h.controller.rankedCelestial, isNull);
    });
  });

  group('ranked Celestial controller', () {
    // A no-clear accepted move uses the same server receipt path as a recursive
    // move. Recursive row/wave geometry is independently covered in wire tests.
    final stone = {'shape': 'circle', 'direction': 'right'};
    final hashA = List.filled(64, 'a').join();
    final hashB = List.filled(64, 'b').join();
    final digest = List.filled(64, 'c').join();
    Map<String, Object?> snapshot({required bool after}) => {
      'contract': kCelestialRankedRules,
      'generatorVersion': kCelestialRankedGenerator,
      'balanceVersion': kCelestialRankedBalance,
      'rowPlanDigest': digest,
      'cursor': 0,
      'preview': List.generate(4, (_) => List<Object?>.filled(7, null)),
      'stateHash': after ? hashB : hashA,
      'board': {
        'rulesVersion': 'core-001.v3',
        'boardSize': 7,
        'moveLimit': 21,
        'blocked': <Object?>[],
        'cells': List.generate(7, (r) => List<Object?>.generate(7, (c) =>
          after && r == 0 && c == 1 ? stone : null)),
        'offers': List.generate(3, (_) => {'kind': 'piece', ...stone}),
        'turnsUsed': after ? 1 : 0,
        'score': 0,
        'status': 'in_progress',
        'terminalReason': null,
      },
    };
    Map<String, Object?> receipt({bool tamper = false}) => {
      'seriesKey': _seriesId,
      'playerId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'decision': 'apply',
      'subgameOrdinal': 1,
      'boardRevision': 2,
      'stateHash': hashB,
      'celestialPresentation': {
        'version': kCelestialRankedPresentation,
        'beforeHash': tamper ? hashB : hashA,
        'afterHash': hashB,
        'placement': {'offerIndex': 0, 'tap': [0, 0], 'landing': [0, 1]},
        'comboCount': 0,
        'scoreDelta': 0,
        'events': <Object?>[],
        'snapshot': snapshot(after: true),
      },
    };

    setUp(() {
      TournamentCelestialConfig.debugOverride = true;
      TournamentPredictionConfig.debugOverride = true;
    });

    test('capability is opt-in and accepted receipt arms shared animation', () async {
      expect(clientRankedRulesHeader.split(','), contains(kCelestialRankedRules));
      final h = await _boot(snapshot(after: false),
          afterMove: () => snapshot(after: true), receipt: () => receipt());
      addTearDown(h.controller.dispose);
      final c = h.controller;
      final session = c.session;
      expect(c.rankedCelestialFlowActive, isTrue);
      expect(c.rankedCelestial, isNotNull);
      expect(session.predictionEnabled, isFalse);
      expect(session.view.celestialQueue, hasLength(4));
      session.selectOffer(0);
      expect(session.submitTap(Coordinate(row: 0, column: 0)), isTrue);
      await pumpEventQueue();
      expect(session.view.canonicalState?.turnsUsed, 1);
      expect(session.view.activeScript?.celestialFlow, isA<CelestialRankedPresentation>());
      expect(session.applyMoveCallCount, 0);
      c.invalidateAccountScopedPresentation(reason: 'test');
      expect(c.rankedCelestialFlowActive, isFalse);
      expect(c.rankedCelestial, isNull);
    });

    test('tampered receipt settles verified board without success animation', () async {
      final h = await _boot(snapshot(after: false),
          afterMove: () => snapshot(after: true),
          receipt: () => receipt(tamper: true));
      addTearDown(h.controller.dispose);
      final session = h.controller.session;
      session.selectOffer(0);
      expect(session.submitTap(Coordinate(row: 0, column: 0)), isTrue);
      await pumpEventQueue();
      expect(session.view.canonicalState?.turnsUsed, 1);
      expect(session.view.activeScript, isNull);
      expect(session.applyMoveCallCount, 0);
    });

    test('late receipt after account invalidation cannot republish old board', () async {
      final gate = Completer<void>();
      final h = await _boot(snapshot(after: false),
          afterMove: () => snapshot(after: true),
          receipt: () => receipt(), commandGate: gate.future);
      addTearDown(h.controller.dispose);
      final c = h.controller;
      c.session.selectOffer(0);
      expect(c.session.submitTap(Coordinate(row: 0, column: 0)), isTrue);
      await pumpEventQueue();
      c.invalidateAccountScopedPresentation(reason: 'test');
      gate.complete();
      await pumpEventQueue();
      expect(c.rankedCelestialFlowActive, isFalse);
      expect(c.session.view.activeScript, isNull);
      expect(c.session.view.celestialQueue, isNull);
    });
  });

  group('capability header and upgrade copy', () {
    test('header lists v3 and the Dynamic Fun contract only', () {
      expect(kClientRankedRulesHeader.split(','), [
        'core-001.v3',
        kTournamentDynamicFunRulesV1,
      ]);
    });

    test('CLIENT_UPGRADE_REQUIRED has actionable, non-monetary copy', () {
      for (final code in ['en', 'tr']) {
        final copy = TournamentCopy(Locale(code));
        final text = copy.forError('CLIENT_UPGRADE_REQUIRED');
        expect(text, copy.clientUpgradeRequired);
        expect(text, isNot(copy.rejectedMove));
      }
    });
  });
}