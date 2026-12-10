import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/tournament/guest_auth.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/personal_records_repository.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/practice_store.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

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

const _legacyRules = personalRecordsPracticeRules;
const _legacyGen = personalRecordsPracticeGenerator;
const _dfRules = personalRecordsPracticeDynamicFunRules;
const _dfGen = personalRecordsPracticeDynamicFunGenerator;
const _candidateC = 'gen-001.practice-combo.adaptive.v1';

/// Mirrors backend `syncPracticePersonalRecords` (PZD-64 remediation):
/// closed allowlist, per-record rejections, max-only storage per identity.
/// [legacyOnlyBackend] emulates the pre-remediation whole-batch 400.
final class _FakeBackend {
  _FakeBackend({this.dynamicFunEnabled = true, this.legacyOnlyBackend = false});

  bool dynamicFunEnabled;
  bool legacyOnlyBackend;
  final stored = <String, Map<String, Object?>>{};
  final postedBatches = <List<Map<String, Object?>>>[];
  int transientFailuresRemaining = 0;

  bool _supported(String rules, String gen) {
    if (gen == _legacyGen) {
      return const {
        'core-001.v1',
        'core-001.v2',
        'core-001.v3',
      }.contains(rules);
    }
    return gen == _dfGen && rules == _dfRules && dynamicFunEnabled;
  }

  List<Map<String, Object?>> get _records => stored.values.toList();

  UatHttpResult handle(String method, Object? body) {
    if (method == 'GET') {
      return UatHttpResult(200, {'records': _records, 'schemaReady': true});
    }
    final records = [
      for (final r in ((body as Map)['records'] as List))
        Map<String, Object?>.from(r as Map),
    ];
    postedBatches.add(records);
    if (transientFailuresRemaining > 0) {
      transientFailuresRemaining -= 1;
      return const UatHttpResult(500, {'error': 'SERVER'});
    }
    if (legacyOnlyBackend &&
        records.any((r) => r['generatorVersion'] != _legacyGen)) {
      return const UatHttpResult(400, {'error': 'MALFORMED_REQUEST'});
    }
    final acks = <Map<String, Object?>>[];
    final rejections = <Map<String, Object?>>[];
    for (final r in records) {
      final rules = r['rulesVersion']! as String;
      final gen = r['generatorVersion']! as String;
      if (!_supported(rules, gen)) {
        rejections.add({
          'difficulty': r['difficulty'],
          'rulesVersion': rules,
          'generatorVersion': gen,
          'completionId': r['completionId'],
          'localRevision': r['localRevision'],
          'reason': 'UNSUPPORTED_RECORD_IDENTITY',
        });
        continue;
      }
      final key = '${r['difficulty']}|$rules|$gen';
      final score = (r['score']! as num).toInt();
      final prior = stored[key];
      final priorScore = prior == null ? -1 : (prior['score']! as num).toInt();
      if (score > priorScore) {
        stored[key] = {
          'difficulty': r['difficulty'],
          'source': 'practice',
          'score': score,
          'rulesVersion': rules,
          'generatorVersion': gen,
          'achievedAt': r['achievedAt'],
          'completionId': r['completionId'],
        };
      }
      final remote = (stored[key]!['score']! as num).toInt();
      acks.add({
        'difficulty': r['difficulty'],
        'rulesVersion': rules,
        'generatorVersion': gen,
        'completionId': r['completionId'],
        'localRevision': r['localRevision'],
        'acceptedScore': score,
        'remoteScore': remote,
      });
    }
    return UatHttpResult(200, {
      'schemaReady': true,
      'records': _records,
      'acknowledgements': acks,
      'rejections': rejections,
    });
  }
}

final class _Api extends UatApi {
  _Api(this._handler) : super(baseUrl: 'https://staging.test', bearer: 'x');

  final Future<UatHttpResult> Function(String method, Object? body) _handler;

  @override
  Future<UatHttpResult> get(String path, {String? traceId}) =>
      _handler('GET', null);

  @override
  Future<UatHttpResult> post(
    String path, [
    Object? body,
    String? sessionSecretOverride,
  ]) => _handler('POST', body);

  @override
  Future<UatHttpResult> postTraced(
    String path,
    Object? body, {
    required String traceId,
    String? sessionSecretOverride,
  }) => post(path, body);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const playerA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
  const playerB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
  const origin = 'https://staging.test';

  String verifiedJwt(String playerId) {
    final header = base64Url.encode(utf8.encode('{"alg":"none"}'));
    final payload = base64Url.encode(
      utf8.encode(
        jsonEncode({
          'iss': 'https://staging.puzzle-duel.app',
          'aud': 'puzzle-duel-api',
          'sub': playerId,
          'account_type': 'verified',
        }),
      ),
    );
    return '$header.$payload.sig';
  }

  late MemoryKvStore kv;
  late Directory directory;
  late PracticeIdentityStore identity;

  setUp(() async {
    kv = MemoryKvStore();
    directory = Directory.systemTemp.createTempSync('pzd64-df-sync');
    identity = PracticeIdentityStore(directory);
    await identity.load();
    await identity.bindAuthenticatedPlayer(playerA);
  });

  tearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  PracticeStore practiceStore() =>
      PracticeStore(store: kv, scope: identity.activeScope, identity: identity);

  GuestAuthClient verifiedSession(String playerId) {
    final session = GuestAuthClient(
      origin: 'https://staging.puzzle-duel.app',
      credentials: _MemStore(),
    );
    session.debugSeedAccess(
      GuestAccess.parse(
        accessToken: verifiedJwt(playerId),
        expiresAt: DateTime.utc(2030),
      ),
    );
    return session;
  }

  PersonalRecordsRepository repo(
    GuestAuthClient session,
    _FakeBackend backend, {
    DateTime Function()? clock,
  }) {
    return PersonalRecordsRepository(
      kv: kv,
      api: _Api((method, body) async => backend.handle(method, body)),
      sessionAuth: session,
      practiceStore: practiceStore,
      sleeper: (_) async {},
      clock: clock,
    );
  }

  PracticeRecord record({
    required String sessionId,
    required int score,
    String difficulty = 'easy',
    String rules = _dfRules,
    String gen = _dfGen,
  }) => PracticeRecord(
    sessionId: sessionId,
    difficulty: difficulty,
    rulesVersion: rules,
    generatorVersion: gen,
    seed: 7,
    score: score,
    terminalReason: 'ended',
    completedAt: '2026-12-10T10:00:00.000Z',
    moveCount: 139,
  );

  Future<void> complete(
    PersonalRecordsRepository repository,
    PracticeRecord r,
  ) async {
    await practiceStore().append(r);
    await repository.notifyLocalPracticeBest(record: r, improved: true);
    await repository.scheduleSyncIfNeeded();
  }

  String scopeOf(GuestAuthClient session) =>
      PersonalRecordsRepository.accountScopeKey(
        apiOrigin: origin,
        sessionAuth: session,
      )!;

  group('identity allowlist mirror', () {
    test('accepts legacy and Dynamic Fun E only', () {
      expect(isSyncablePracticeIdentity('core-001.v2', _legacyGen), isTrue);
      expect(isSyncablePracticeIdentity('core-001.v3', _legacyGen), isTrue);
      expect(isSyncablePracticeIdentity(_dfRules, _dfGen), isTrue);
      expect(isSyncablePracticeIdentity('core-001.v3', _dfGen), isFalse);
      expect(isSyncablePracticeIdentity(_dfRules, _candidateC), isFalse);
      expect(
        isSyncablePracticeIdentity(_dfRules, 'gen-001.practice-combo.v1'),
        isFalse,
      );
      expect(
        isSyncablePracticeIdentity(
          personalRecordsTournamentDynamicFunRules,
          personalRecordsTournamentDynamicFunGenerator,
        ),
        isFalse,
      );
    });
  });

  test('legacy Practice PB sync still clears pending', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend();
    final repository = repo(session, backend);
    await complete(
      repository,
      record(
        sessionId: 'leg-1',
        score: 900,
        rules: _legacyRules,
        gen: _legacyGen,
      ),
    );
    expect(await repository.debugPendingScores(scopeOf(session)), isEmpty);
    expect(backend.stored.keys, ['easy|$_legacyRules|$_legacyGen']);
    expect(
      repository.debugLastSyncOutcome,
      PersonalRecordsSyncOutcome.clearedAll,
    );
  });

  test('Dynamic Fun Practice PB syncs under its own identity', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend();
    final repository = repo(session, backend);
    await complete(repository, record(sessionId: 'df-1', score: 2100));
    expect(await repository.debugPendingScores(scopeOf(session)), isEmpty);
    expect(backend.stored.keys, ['easy|$_dfRules|$_dfGen']);
    expect(backend.stored.values.single['generatorVersion'], _dfGen);
    final vm = await repository.loadViewModel();
    expect(vm.practice['easy']!.score, 2100);
    expect(vm.practice['easy']!.generatorVersion, _dfGen);
  });

  test('legacy and Dynamic Fun same difficulty never collide', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend();
    final repository = repo(session, backend);
    await complete(
      repository,
      record(
        sessionId: 'leg',
        score: 24500,
        rules: _legacyRules,
        gen: _legacyGen,
      ),
    );
    await complete(repository, record(sessionId: 'df', score: 1800));
    expect(backend.stored.length, 2);
    expect(backend.stored['easy|$_legacyRules|$_legacyGen']!['score'], 24500);
    expect(backend.stored['easy|$_dfRules|$_dfGen']!['score'], 1800);
    final vm = await repository.loadViewModel();
    // Dynamic Fun epoch displayed once it exists; never max across identities.
    expect(vm.practice['easy']!.score, 1800);
    expect(vm.practice['easy']!.generatorVersion, _dfGen);
  });

  test('existing pre-remediation pending Dynamic Fun entries survive and '
      'sync (difficulty-keyed file, app restart)', () async {
    final session = verifiedSession(playerA);
    final scopeKey = scopeOf(session);
    // Entry written by the pre-remediation build (keyed by difficulty).
    await kv.writeAtomic(
      'personal-records-pending-${UatApi.authBinding(scopeKey)}.json',
      jsonEncode({
        'schemaVersion': 1,
        'scopeKey': scopeKey,
        'pending': {
          'easy': {
            'difficulty': 'easy',
            'score': 3100,
            'rulesVersion': _dfRules,
            'generatorVersion': _dfGen,
            'achievedAt': '2026-12-10T09:00:00.000Z',
            'completionId': 'old-df',
            'localRevision': 3,
          },
          'hard': {
            'difficulty': 'hard',
            'score': 700,
            'rulesVersion': _legacyRules,
            'generatorVersion': _legacyGen,
            'achievedAt': '2026-12-01T09:00:00.000Z',
            'completionId': 'old-leg',
            'localRevision': 2,
          },
        },
      }),
    );
    final backend = _FakeBackend();
    final restarted = repo(session, backend);
    expect(await restarted.debugPendingScores(scopeKey), {
      'easy|$_dfRules|$_dfGen': 3100,
      'hard': 700,
    });
    await restarted.scheduleSyncIfNeeded();
    expect(await restarted.debugPendingScores(scopeKey), isEmpty);
    expect(backend.stored['easy|$_dfRules|$_dfGen']!['score'], 3100);
    expect(backend.stored['hard|$_legacyRules|$_legacyGen']!['score'], 700);
    expect(backend.postedBatches, hasLength(1));
  });

  test('offline completion then reconnect syncs Dynamic Fun', () async {
    final session = verifiedSession(playerA);
    var online = false;
    final backend = _FakeBackend();
    final repository = PersonalRecordsRepository(
      kv: kv,
      api: _Api(
        (method, body) async => online
            ? backend.handle(method, body)
            : const UatHttpResult(0, {'error': 'OFFLINE'}),
      ),
      sessionAuth: session,
      practiceStore: practiceStore,
      sleeper: (_) async {},
    );
    await complete(repository, record(sessionId: 'off', score: 1500));
    expect(
      repository.debugLastSyncOutcome,
      PersonalRecordsSyncOutcome.retryExhausted,
    );
    expect(await repository.debugPendingScores(scopeOf(session)), {
      'easy|$_dfRules|$_dfGen': 1500,
    });
    online = true;
    await repository.scheduleSyncIfNeeded(force: true);
    expect(await repository.debugPendingScores(scopeOf(session)), isEmpty);
    expect(backend.stored['easy|$_dfRules|$_dfGen']!['score'], 1500);
  });

  test('transient 500 retries with bounded backoff then succeeds', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend()..transientFailuresRemaining = 2;
    final repository = repo(session, backend);
    await complete(repository, record(sessionId: 't', score: 1200));
    expect(backend.postedBatches, hasLength(3));
    expect(await repository.debugPendingScores(scopeOf(session)), isEmpty);
  });

  test('duplicate submission is idempotent and keeps the max', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend();
    final repository = repo(session, backend);
    await complete(repository, record(sessionId: 'd1', score: 2000));
    // Replaying the same completion after restart must not change the server.
    final replay = repo(session, backend);
    await replay.seedPendingFromLocalBests(
      scopeKey: scopeOf(session),
      expectedGeneration: 0,
    );
    await replay.scheduleSyncIfNeeded();
    // Same completionId re-offered once (cold remote cache); server unchanged.
    expect(backend.postedBatches, hasLength(2));
    expect(
      backend.postedBatches.last.single['completionId'],
      backend.postedBatches.first.single['completionId'],
    );
    expect(backend.stored, hasLength(1));
    expect(backend.stored['easy|$_dfRules|$_dfGen']!['score'], 2000);
    // Lower score never lowers the stored best.
    await replay.notifyLocalPracticeBest(
      record: record(sessionId: 'd2', score: 10),
      improved: true,
    );
    await replay.scheduleSyncIfNeeded();
    expect(backend.stored['easy|$_dfRules|$_dfGen']!['score'], 2000);
    expect(await replay.debugPendingScores(scopeOf(session)), isEmpty);
  });

  test('per-record rejection parks durably without retry storm and keeps '
      'local PB', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend(dynamicFunEnabled: false);
    var now = DateTime.utc(2026, 12, 10, 12);
    final repository = repo(session, backend, clock: () => now);
    final scopeKey = scopeOf(session);
    await complete(repository, record(sessionId: 'rej', score: 1600));
    expect(backend.postedBatches, hasLength(1));
    expect(await repository.debugPendingScores(scopeKey), isEmpty);
    expect(await repository.debugParkedScores(scopeKey), {
      'easy|$_dfRules|$_dfGen': 1600,
    });
    for (var i = 0; i < 5; i++) {
      await repository.seedPendingFromLocalBests(
        scopeKey: scopeKey,
        expectedGeneration: 0,
      );
      await repository.scheduleSyncIfNeeded(force: true);
    }
    expect(backend.postedBatches, hasLength(1));
    final local = await practiceStore().personalBest(
      'easy',
      rulesVersion: _dfRules,
      generatorVersion: _dfGen,
    );
    expect(local!.score, 1600);
    final vm = await repository.loadViewModel();
    expect(vm.practice['easy']!.score, 1600);

    // Bounded re-offer after cooldown once support is enabled.
    backend.dynamicFunEnabled = true;
    now = now.add(PersonalRecordsRepository.parkedRetryAfter);
    await repository.seedPendingFromLocalBests(
      scopeKey: scopeOf(session),
      expectedGeneration: 0,
    );
    await repository.scheduleSyncIfNeeded(force: true);
    expect(backend.postedBatches, hasLength(2));
    expect(backend.stored['easy|$_dfRules|$_dfGen']!['score'], 1600);
  });

  test('pre-remediation backend 400 isolates batch, keeps legacy syncing, '
      'parks Dynamic Fun, no 400 loop', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend(legacyOnlyBackend: true);
    final repository = repo(session, backend);
    final scopeKey = scopeOf(session);
    final leg = record(
      sessionId: 'leg',
      score: 800,
      difficulty: 'hard',
      rules: _legacyRules,
      gen: _legacyGen,
    );
    final df = record(sessionId: 'df', score: 1900);
    await practiceStore().append(leg);
    await practiceStore().append(df);
    await repository.notifyLocalPracticeBest(record: leg, improved: true);
    await repository.notifyLocalPracticeBest(record: df, improved: true);
    await repository.scheduleSyncIfNeeded();
    for (var i = 0; i < 5; i++) {
      await repository.scheduleSyncIfNeeded(force: true);
    }
    final fourHundreds = backend.postedBatches
        .where((b) => b.any((r) => r['generatorVersion'] == _dfGen))
        .length;
    expect(fourHundreds, lessThanOrEqualTo(2));
    expect(backend.postedBatches.length, lessThanOrEqualTo(4));
    expect(backend.stored['hard|$_legacyRules|$_legacyGen']!['score'], 800);
    expect(await repository.debugPendingScores(scopeKey), isEmpty);
    expect(await repository.debugParkedScores(scopeKey), {
      'easy|$_dfRules|$_dfGen': 1900,
    });
  });

  test('higher local best re-queues a parked identity immediately', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend(dynamicFunEnabled: false);
    final repository = repo(session, backend);
    final scopeKey = scopeOf(session);
    await complete(repository, record(sessionId: 'a', score: 1000));
    expect(await repository.debugParkedScores(scopeKey), isNotEmpty);
    backend.dynamicFunEnabled = true;
    await complete(repository, record(sessionId: 'b', score: 1300));
    expect(backend.stored['easy|$_dfRules|$_dfGen']!['score'], 1300);
    expect(await repository.debugPendingScores(scopeKey), isEmpty);
  });

  test('unsupported generator (candidate C) stays local-only, never '
      'queued or relabelled', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend();
    final repository = repo(session, backend);
    await complete(
      repository,
      record(sessionId: 'c', score: 5000, gen: _candidateC),
    );
    expect(backend.postedBatches, isEmpty);
    expect(await repository.debugPendingScores(scopeOf(session)), isEmpty);
    final local = await practiceStore().personalBest(
      'easy',
      rulesVersion: _dfRules,
      generatorVersion: _candidateC,
    );
    expect(local!.score, 5000);
  });

  test('guest (unverified) never queues or posts', () async {
    final session = GuestAuthClient(
      origin: 'https://staging.puzzle-duel.app',
      credentials: _MemStore(),
    );
    final backend = _FakeBackend();
    final repository = repo(session, backend);
    await complete(repository, record(sessionId: 'g', score: 900));
    expect(backend.postedBatches, isEmpty);
    expect(repository.scopeKeyForActiveAccount(), isNull);
    final local = await practiceStore().personalBest(
      'easy',
      rulesVersion: _dfRules,
      generatorVersion: _dfGen,
    );
    expect(local!.score, 900);
  });

  test('logout during in-flight Dynamic Fun sync discards the ack and keeps '
      'pending for the original account', () async {
    final session = verifiedSession(playerA);
    final scopeA = scopeOf(session);
    final backend = _FakeBackend();
    final started = Completer<void>();
    final release = Completer<void>();
    final repository = PersonalRecordsRepository(
      kv: kv,
      api: _Api((method, body) async {
        if (method == 'POST') {
          started.complete();
          await release.future;
        }
        return backend.handle(method, body);
      }),
      sessionAuth: session,
      practiceStore: practiceStore,
      sleeper: (_) async {},
    );
    final r = record(sessionId: 'inflight', score: 2200);
    await practiceStore().append(r);
    await repository.notifyLocalPracticeBest(record: r, improved: true);
    final sync = repository.scheduleSyncIfNeeded();
    await started.future;
    repository.fenceSync();
    session.debugSeedAccess(
      GuestAccess.parse(
        accessToken: verifiedJwt(playerB),
        expiresAt: DateTime.utc(2030),
      ),
    );
    release.complete();
    await sync;
    expect(
      repository.debugLastSyncOutcome,
      isNot(PersonalRecordsSyncOutcome.clearedAll),
    );
    expect(await repository.debugPendingScores(scopeA), {
      'easy|$_dfRules|$_dfGen': 2200,
    });
    expect(await repository.debugPendingScores(scopeOf(session)), isEmpty);
  });

  test('account switch with pending Dynamic Fun entries never posts A under '
      'B', () async {
    final session = verifiedSession(playerA);
    final scopeA = scopeOf(session);
    var online = false;
    final backend = _FakeBackend();
    final bearersAtPost = <String>[];
    final repository = PersonalRecordsRepository(
      kv: kv,
      api: _Api((method, body) async {
        if (!online) return const UatHttpResult(0, {'error': 'OFFLINE'});
        if (method == 'POST') {
          bearersAtPost.add(session.cachedAccess!.playerId);
        }
        return backend.handle(method, body);
      }),
      sessionAuth: session,
      practiceStore: practiceStore,
      sleeper: (_) async {},
    );
    await complete(repository, record(sessionId: 'a-df', score: 1700));
    repository.fenceSync();
    session.debugSeedAccess(
      GuestAccess.parse(
        accessToken: verifiedJwt(playerB),
        expiresAt: DateTime.utc(2030),
      ),
    );
    online = true;
    await repository.scheduleSyncIfNeeded(force: true);
    expect(backend.postedBatches, isEmpty);
    expect(bearersAtPost, isEmpty);
    expect(await repository.debugPendingScores(scopeA), {
      'easy|$_dfRules|$_dfGen': 1700,
    });
  });

  test('Tournament cards prefer Dynamic Fun epoch and stay isolated from '
      'Practice', () async {
    final session = verifiedSession(playerA);
    final backend = _FakeBackend();
    backend.stored['medium|t-legacy'] = {
      'difficulty': 'medium',
      'source': 'tournament',
      'score': 50000,
      'rulesVersion': personalRecordsTournamentRules,
      'generatorVersion': personalRecordsTournamentGenerator,
      'achievedAt': '2026-12-01T00:00:00.000Z',
    };
    backend.stored['medium|t-df'] = {
      'difficulty': 'medium',
      'source': 'tournament',
      'score': 4200,
      'rulesVersion': personalRecordsTournamentDynamicFunRules,
      'generatorVersion': personalRecordsTournamentDynamicFunGenerator,
      'achievedAt': '2026-12-10T00:00:00.000Z',
    };
    backend.stored['hard|t-legacy'] = {
      'difficulty': 'hard',
      'source': 'tournament',
      'score': 30000,
      'rulesVersion': personalRecordsTournamentRules,
      'generatorVersion': personalRecordsTournamentGenerator,
      'achievedAt': '2026-12-01T00:00:00.000Z',
    };
    final repository = repo(session, backend);
    await repository.refreshRemote(expectedGeneration: 0);
    final vm = await repository.loadViewModel();
    expect(vm.tournament['medium']!.score, 4200);
    expect(
      vm.tournament['medium']!.generatorVersion,
      personalRecordsTournamentDynamicFunGenerator,
    );
    expect(vm.tournament['hard']!.score, 30000);
    expect(vm.practice['medium'], isNull);
    expect(vm.practice['hard'], isNull);
  });

  test('PRACTICE_RECORD_REJECTED is an allowlisted report error code', () {
    final events = UatApi.diagnosticReportEvents([
      LogEvent(
        level: LogLevel.warning,
        code: LogCode.httpFailed,
        operation: 'syncPracticeRecords_rejected',
        httpStatus: 200,
        errorCode: 'PRACTICE_RECORD_REJECTED',
      ),
    ]);
    expect(events.single['errorCode'], 'PRACTICE_RECORD_REJECTED');
  });
}
