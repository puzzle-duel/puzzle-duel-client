import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/practice_store.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory directory;
  late PracticeIdentityStore identity;

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('pzd43-practice-store');
    identity = PracticeIdentityStore(directory, random: Random(9));
    await identity.load();
  });

  tearDown(() {
    if (directory.existsSync()) directory.deleteSync(recursive: true);
  });

  PracticeStore store() => PracticeStore(
    store: DirectoryKvStore(directory),
    scope: identity.activeScope,
    identity: identity,
  );

  PracticeRecord record({
    required String sessionId,
    required String difficulty,
    required int score,
    String rulesVersion = 'core-001.v2',
    String generatorVersion = 'gen-001.v1',
  }) {
    return PracticeRecord(
      sessionId: sessionId,
      difficulty: difficulty,
      rulesVersion: rulesVersion,
      generatorVersion: generatorVersion,
      seed: 1,
      score: score,
      terminalReason: 'move_limit_reached',
      completedAt: '2026-11-19T12:00:00.000Z',
      moveCount: 10,
    );
  }

  test('Celestial fresh seed and recent layout history survive store recreation', () async {
    final rng = Random(42);
    final seeds = [
      for (var i = 0; i < 32; i++) store().freshCelestialSeed(random: rng),
    ];
    expect(seeds.toSet(), hasLength(32));
    expect(seeds, everyElement(inInclusiveRange(0, 0xffffffff)));
    String hash(int i) => i.toRadixString(16).padLeft(64, '0');
    for (var i = 0; i < 12; i++) {
      await store().rememberCelestialBoardHash('easy', hash(i));
    }
    expect(await store().recentCelestialBoardHashes('easy'), [
      for (var i = 11; i >= 4; i--) hash(i),
    ]);
    expect(await store().recentCelestialBoardHashes('hard'), isEmpty);
    await store().rememberCelestialBoardHash('easy', hash(7));
    expect((await store().recentCelestialBoardHashes('easy')).first, hash(7));
    expect(await store().recentCelestialBoardHashes('easy'), hasLength(8));
    await identity.bindAuthenticatedPlayer('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa');
    expect(await store().recentCelestialBoardHashes('easy'), isEmpty);
    await identity.clearAuthenticatedPlayer();
    expect((await store().recentCelestialBoardHashes('easy')).first, hash(7));
    expect(await store().nextSeed(), 1);
  });

  test('starts empty and persists completions asynchronously', () async {
    final practice = store();
    expect(await practice.load(), isEmpty);
    expect((await practice.stats()).completedCount, 0);
    expect(
      await practice.append(
        record(sessionId: 'a1', difficulty: 'easy', score: 40),
      ),
      isTrue,
    );
    expect(await practice.load(), hasLength(1));
    expect(
      await practice.bestScore(
        'easy',
        rulesVersion: 'core-001.v2',
        generatorVersion: 'gen-001.v1',
      ),
      40,
    );
  });

  test('preserves personal bests when history is pruned', () async {
    final practice = store();
    for (var i = 0; i < PracticeStore.maxRecords + 5; i++) {
      await practice.append(
        record(sessionId: 's$i', difficulty: 'easy', score: i == 0 ? 1000 : i),
      );
    }
    expect(await practice.load(), hasLength(PracticeStore.maxRecords));
    expect(
      await practice.bestScore(
        'easy',
        rulesVersion: 'core-001.v2',
        generatorVersion: 'gen-001.v1',
      ),
      1000,
    );
  });

  test('corrupt bests file does not erase valid history bests permanently', () async {
    final practice = store();
    await practice.append(
      record(sessionId: 'ok', difficulty: 'medium', score: 77),
    );
    final bests = File(
      '${directory.path}/practice-bests-${identity.activeScope.storageKey}.json',
    );
    await bests.writeAsString('{not-json');
    expect(
      await practice.bestScore(
        'medium',
        rulesVersion: 'core-001.v2',
        generatorVersion: 'gen-001.v1',
      ),
      77,
    );
  });

  test('rejects duplicates and isolates incompatible versions', () async {
    final practice = store();
    final first = record(sessionId: 'same', difficulty: 'easy', score: 20);
    expect(await practice.append(first), isTrue);
    expect(await practice.append(first), isFalse);
    await practice.append(
      record(
        sessionId: 'old',
        difficulty: 'easy',
        score: 999,
        rulesVersion: 'core-001.v1',
      ),
    );
    expect(
      await practice.bestScore(
        'easy',
        rulesVersion: 'core-001.v2',
        generatorVersion: 'gen-001.v1',
      ),
      20,
    );
  });

  test('shared geometry personal best cannot overwrite old Celestial best', () async {
    final practice = store();
    await practice.append(record(
      sessionId: 'old-celestial',
      difficulty: 'easy',
      score: 1000,
      rulesVersion: kCelestialPracticeRules,
      generatorVersion: kCelestialPracticeGenerator,
    ));
    await practice.append(record(
      sessionId: 'shared-celestial',
      difficulty: 'easy',
      score: 3000,
      rulesVersion: kSharedPatternCelestialPracticeRules,
      generatorVersion: kSharedPatternCelestialPracticeGenerator,
    ));
    expect(await store().bestScore(
      'easy',
      rulesVersion: kCelestialPracticeRules,
      generatorVersion: kCelestialPracticeGenerator,
    ), 1000);
    expect(await store().bestScore(
      'easy',
      rulesVersion: kSharedPatternCelestialPracticeRules,
      generatorVersion: kSharedPatternCelestialPracticeGenerator,
    ), 3000);
    expect(await store().load(), hasLength(2));
  });
}
