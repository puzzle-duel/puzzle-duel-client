import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_milestones.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/practice_store.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';

const _playerA = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
const _playerB = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';

PracticeRecord _celestial(String id, String completedAt) {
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

Future<TournamentController> _controller(Directory dir) async {
  final identity = PracticeIdentityStore(dir);
  await identity.load();
  return TournamentController(
    config: const UatConfig(
      baseUrl: 'https://staging.puzzle-duel.app',
      bearer: 'guest',
      playerLabel: 'Guest',
    ),
    stateDirectory: dir,
    identity: identity,
    haptics: const SilentTournamentHaptics(),
  );
}

void main() {
  test(
    'failed guest adoption leaves the verified badge ledger unchanged',
    () async {
      final dir = await Directory.systemTemp.createTemp('pzd78-adopt-fail');
      addTearDown(() => dir.delete(recursive: true));
      final controller = await _controller(dir);
      final guestId = controller.identity.guestLocalId;
      final guestStore = PracticeStore(
        directory: dir,
        scope: PracticeIdentityScope.guest(guestId),
        identity: controller.identity,
      );
      await guestStore.append(
        _celestial('guest-celestial-1', '2026-12-01T08:00:00.000Z'),
      );
      await controller.recordCompletedPracticeBadge(
        completionId: 'guest-celestial-1',
        completedAtMs: DateTime.parse('2026-12-01T08:00:00.000Z')
            .millisecondsSinceEpoch,
        difficulty: 'easy',
        rulesVersion: BadgeMilestones.celestialPracticeRules,
        generatorVersion: BadgeMilestones.celestialPracticeGenerator,
      );
      expect(await controller.localBadgeLedger.pendingCount(), 1);

      controller.localBadgeLedger.fence();
      expect(
        await controller.identity.bindAuthenticatedPlayer(_playerA),
        isTrue,
      );
      await controller.adoptGuestBadgesAndReconcile(
        guestLocalId: '11111111-1111-4111-8111-111111111111',
        targetPlayerId: _playerA,
      );
      expect(
        await controller.localBadgeLedger.hasAuthorizedGuestAdoption(
          sourceGuestLocalId: guestId,
          targetPlayerId: _playerA,
        ),
        isFalse,
      );
      expect(await controller.localBadgeLedger.pendingCount(), 0);
      expect(
        (await controller.localBadgeLedger
            .earnedCounts())[BadgeId.practiceMaster],
        0,
      );

      await controller.reconcileGuestPracticeBadgesForAdoption(guestId);
      expect(await controller.localBadgeLedger.pendingCount(), 0);
      controller.dispose();
    },
  );

  test(
    'successful authorized adoption reconciles guest history once',
    () async {
      final dir = await Directory.systemTemp.createTemp('pzd78-adopt-ok');
      addTearDown(() => dir.delete(recursive: true));
      final controller = await _controller(dir);
      final guestId = controller.identity.guestLocalId;
      final guestStore = PracticeStore(
        directory: dir,
        scope: PracticeIdentityScope.guest(guestId),
        identity: controller.identity,
      );
      for (var i = 0; i < 10; i++) {
        final id = 'guest-celestial-$i';
        final completedAt =
            '2026-12-${(i + 1).toString().padLeft(2, '0')}T08:00:00.000Z';
        await guestStore.append(_celestial(id, completedAt));
      }

      controller.localBadgeLedger.fence();
      expect(
        await controller.identity.bindAuthenticatedPlayer(_playerA),
        isTrue,
      );
      await controller.adoptGuestBadgesAndReconcile(
        guestLocalId: guestId,
        targetPlayerId: _playerA,
      );
      expect(
        await controller.localBadgeLedger.hasAuthorizedGuestAdoption(
          sourceGuestLocalId: guestId,
          targetPlayerId: _playerA,
        ),
        isTrue,
      );
      expect(
        (await controller.localBadgeLedger
            .earnedCounts())[BadgeId.practiceMaster],
        1,
      );
      final pending = await controller.localBadgeLedger.pendingCount();

      await controller.adoptGuestBadgesAndReconcile(
        guestLocalId: guestId,
        targetPlayerId: _playerA,
      );
      expect(await controller.localBadgeLedger.pendingCount(), pending);
      expect(
        (await controller.localBadgeLedger
            .earnedCounts())[BadgeId.practiceMaster],
        1,
      );
      controller.dispose();
    },
  );

  test('account switch does not move the previous scope completion', () async {
    final dir = await Directory.systemTemp.createTemp('pzd78-switch');
    addTearDown(() => dir.delete(recursive: true));
    final controller = await _controller(dir);
    expect(await controller.identity.bindAuthenticatedPlayer(_playerA), isTrue);
    final scopeA = controller.identity.activeScope;
    final epochA = controller.accountStateEpoch;

    controller.localBadgeLedger.fence();
    expect(await controller.identity.bindAuthenticatedPlayer(_playerB), isTrue);
    controller.accountStateEpoch++;
    await controller.recordCompletedPracticeBadge(
      completionId: 'late-a',
      completedAtMs: DateTime.parse('2026-12-04T08:00:00.000Z')
          .millisecondsSinceEpoch,
      difficulty: 'easy',
      rulesVersion: BadgeMilestones.celestialPracticeRules,
      generatorVersion: BadgeMilestones.celestialPracticeGenerator,
      expectedScope: scopeA,
      expectedEpoch: epochA,
    );
    expect(await controller.localBadgeLedger.pendingCount(), 0);

    controller.localBadgeLedger.fence();
    expect(await controller.identity.bindAuthenticatedPlayer(_playerA), isTrue);
    expect(await controller.localBadgeLedger.pendingCount(), 0);
    controller.dispose();
  });

  test('reconcile does not invent completions PracticeStore already pruned', () async {
    final dir = await Directory.systemTemp.createTemp('pzd78-pruned');
    addTearDown(() => dir.delete(recursive: true));
    final controller = await _controller(dir);
    final store = controller.practiceStore();
    for (var i = 0; i < PracticeStore.maxRecords + 1; i++) {
      await store.append(
        _celestial(
          'kept-$i',
          '2026-11-${((i % 28) + 1).toString().padLeft(2, '0')}T08:00:00.000Z',
        ),
      );
    }
    final remaining = await store.load();
    expect(remaining, hasLength(PracticeStore.maxRecords));
    expect(remaining.any((record) => record.sessionId == 'kept-0'), isFalse);

    await controller.reconcilePracticeBadgeHistoryForActiveScope();
    expect(
      await controller.localBadgeLedger.pendingCount(),
      PracticeStore.maxRecords,
    );
    final pending = await controller.localBadgeLedger.peekPendingCompletions(
      limit: PracticeStore.maxRecords,
    );
    final ids = {for (final row in pending) row['completionId']};
    expect(ids.contains('kept-0'), isFalse);
    controller.dispose();
  });

  test(
    'beginLocal finishes identity migration before the directory can close',
    () async {
      for (var i = 0; i < 8; i++) {
        final dir = await Directory.systemTemp.createTemp('pzd78-boot-$i');
        final controller = await _controller(dir);
        await controller.beginLocal();
        controller.dispose();
        await dir.delete(recursive: true);
        expect(dir.existsSync(), isFalse);
      }
    },
  );
}
