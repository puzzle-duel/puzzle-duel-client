import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_milestones.dart';
import 'package:puzzle_duel_mobile/badges/local/local_badge_ledger.dart';
import 'package:puzzle_duel_mobile/badges/local/practice_badge_reconcile.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/practice_store.dart';

void main() {
  late Directory dir;
  late PracticeIdentityStore identity;
  late LocalBadgeLedger ledger;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pzd78-badge-reconcile');
    identity = PracticeIdentityStore(dir);
    await identity.load();
    ledger = LocalBadgeLedger(store: MemoryKvStore(), identity: identity);
  });

  tearDown(() async {
    if (await dir.exists()) await dir.delete(recursive: true);
  });

  PracticeRecord celestial(String id, String completedAt) {
    return PracticeRecord(
      sessionId: id,
      difficulty: 'easy',
      rulesVersion: BadgeMilestones.celestialPracticeRules,
      generatorVersion: BadgeMilestones.celestialPracticeGenerator,
      seed: 1,
      score: 10,
      terminalReason: 'ended',
      completedAt: completedAt,
    );
  }

  PracticeRecord legacy(String id, String completedAt) {
    return PracticeRecord(
      sessionId: id,
      difficulty: 'medium',
      rulesVersion: 'core-001.v3',
      generatorVersion: 'gen-001.v1',
      seed: 2,
      score: 10,
      terminalReason: 'ended',
      completedAt: completedAt,
    );
  }

  Future<void> recordAll(List<PracticeRecord> records) async {
    for (final record in records) {
      final completedAt = DateTime.parse(record.completedAt).toUtc();
      await ledger.recordPracticeCompletion(
        completionId: record.sessionId,
        completedAtMs: completedAt.millisecondsSinceEpoch,
        difficulty: record.difficulty,
        rulesVersion: record.rulesVersion,
        generatorVersion: record.generatorVersion,
      );
    }
  }

  test('celestial completions award practice master at 10 and 20', () async {
    final records = [
      for (var i = 0; i < 20; i++)
        celestial(
          'celestial-$i',
          '2026-12-${(i + 1).toString().padLeft(2, '0')}T08:00:00.000Z',
        ),
    ];
    await recordAll(records.take(9).toList());
    expect((await ledger.earnedCounts())[BadgeId.practiceMaster], 0);
    await recordAll(records.take(10).toList());
    expect((await ledger.earnedCounts())[BadgeId.practiceMaster], 1);
    await recordAll(records.take(11).toList());
    expect((await ledger.earnedCounts())[BadgeId.practiceMaster], 1);
    await recordAll(records.take(19).toList());
    expect((await ledger.earnedCounts())[BadgeId.practiceMaster], 1);
    await recordAll(records);
    expect((await ledger.earnedCounts())[BadgeId.practiceMaster], 2);
  });

  test('legacy and celestial completions count together', () async {
    final records = <PracticeRecord>[
      for (var i = 0; i < 5; i++)
        legacy('legacy-$i', '2026-12-01T0$i:00:00.000Z'),
      for (var i = 0; i < 5; i++)
        celestial('celestial-$i', '2026-12-02T0$i:00:00.000Z'),
    ];
    await recordAll(records);
    expect((await ledger.earnedCounts())[BadgeId.practiceMaster], 1);
  });

  test('duplicate session and restart reconcile stay idempotent', () async {
    final record = celestial('same-session', '2026-11-03T15:04:05.000Z');
    await recordAll([record, record]);
    expect(await ledger.pendingCount(), 1);

    final restarted = LocalBadgeLedger(store: ledger.store, identity: identity);
    await reconcilePracticeBadgeHistory(ledger: restarted, records: [record]);
    expect(await restarted.pendingCount(), 1);
    expect((await restarted.earnedCounts())[BadgeId.loyalty], 1);
  });

  test(
    'reconcile restores missing celestial history with original time',
    () async {
      final original = celestial(
        'missing-celestial',
        '2026-10-02T21:22:23.000Z',
      );
      await reconcilePracticeBadgeHistory(ledger: ledger, records: [original]);
      final pending = await ledger.peekPendingCompletions();
      expect(pending, hasLength(1));
      expect(pending.single['completionId'], 'missing-celestial');
      expect(
        pending.single['completedAtMs'],
        DateTime.parse(original.completedAt).millisecondsSinceEpoch,
      );
      expect(pending.single['utcDate'], '2026-10-02');
    },
  );

  test('incomplete and crossed pairs are not reconciled', () async {
    await reconcilePracticeBadgeHistory(
      ledger: ledger,
      records: [
        PracticeRecord(
          sessionId: 'crossed',
          difficulty: 'easy',
          rulesVersion: BadgeMilestones.celestialPracticeRules,
          generatorVersion: 'gen-001.v1',
          seed: 1,
          score: 1,
          terminalReason: 'ended',
          completedAt: '2026-12-01T00:00:00.000Z',
        ),
        PracticeRecord(
          sessionId: 'unfinished',
          difficulty: 'easy',
          rulesVersion: BadgeMilestones.celestialPracticeRules,
          generatorVersion: BadgeMilestones.celestialPracticeGenerator,
          seed: 1,
          score: 1,
          terminalReason: '',
          completedAt: '2026-12-01T00:00:00.000Z',
        ),
      ],
    );
    expect(await ledger.pendingCount(), 0);
  });
}
