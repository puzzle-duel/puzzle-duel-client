import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_completion_outbox.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  final account = PracticeIdentityScope.tryPlayer(
    '12345678-1234-4123-8123-123456789012',
  )!;
  final other = PracticeIdentityScope.tryPlayer(
    '12345678-1234-4123-8123-123456789013',
  )!;

  WomboCompletionProof terminalProof() {
    var play = startWomboPlay(42);
    final moves = <Move>[];
    while (play.board.status != GameStatus.ended && moves.length < 200) {
      WomboPlayMoveApplied? next;
      Move? chosen;
      search:
      for (var slot = 0; slot < 3; slot++) {
        for (var row = 0; row < 8; row++) {
          for (var column = 0; column < 8; column++) {
            final move = Move(
              offerIndex: slot,
              tap: Coordinate(row: row, column: column),
            );
            final result = applyWomboPlayMove(play, move);
            if (result is WomboPlayMoveApplied) {
              next = result;
              chosen = move;
              break search;
            }
          }
        }
      }
      if (next == null || chosen == null) {
        throw StateError('no legal move before terminal status');
      }
      play = next.play;
      moves.add(chosen);
    }
    return WomboCompletionProof.verify(
      completionId: 'wombo-test-42',
      play: play,
      moves: moves,
    );
  }

  test('offline proof survives restart and retries once for its account', () async {
    final proof = terminalProof();
    final kv = MemoryKvStore();
    final initial = WomboCompletionOutbox(kv);
    await initial.record(scope: account, proof: proof);
    await initial.record(scope: account, proof: proof);
    final reopened = WomboCompletionOutbox(kv);
    expect(await reopened.pendingXp(account), 20);
    expect(await reopened.pendingXp(other), 0);

    var requests = 0;
    var confirmed = 0;
    Future<WomboReplayReply> offline(Map<String, Object?> payload) async {
      requests++;
      expect(payload, proof.toJson());
      throw StateError('offline');
    }
    await reopened.sync(
      scope: account,
      stillCurrent: () => true,
      post: offline,
      onConfirmed: (_) => confirmed++,
    );
    expect(requests, 1);
    expect(await reopened.pendingXp(account), 20);
    await reopened.sync(
      scope: account,
      stillCurrent: () => false,
      post: offline,
      onConfirmed: (_) => confirmed++,
    );
    expect(requests, 1);

    final next = ProgressionMath.snapshotForXp(20);
    final receipt = <String, Object?>{
      'granted': true,
      'sourceType': 'wombo_completion',
      'sourceId': proof.completionId,
      'ruleVersion': ProgressionRule.version,
      'xpDelta': 20,
      'awardedTotalXP': 20,
      'previousLevel': 1,
      'awardedLevel': next.level,
      'levelsGained': next.level - 1,
      'frameTier': next.frameTier.wire,
      'revision': 1,
    };
    Future<WomboReplayReply> online(Map<String, Object?> payload) async {
      requests++;
      expect(payload, proof.toJson());
      return WomboReplayReply(200, {
        'verified': true,
        'xpGranted': true,
        'score': proof.score,
        'bonusMoves': proof.bonusMoves,
        'xpDelta': 20,
        'progressionAward': receipt,
      });
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      await reopened.sync(
        scope: account,
        stillCurrent: () => true,
        post: online,
        onConfirmed: (_) => confirmed++,
      );
    }
    expect(requests, 2);
    expect(confirmed, 1);
    expect(await reopened.pendingXp(account), 0);
    expect(
      (await reopened.records(account)).single.state,
      WomboCompletionState.confirmed,
    );
  });

  test('tampered local score and unfinished replay cannot mint proof', () {
    final proof = terminalProof();
    expect(
      () => WomboCompletionProof.parse({
        ...proof.toJson(),
        'claimedScore': proof.score + 100,
      }),
      throwsFormatException,
    );
    expect(
      () => WomboCompletionProof.verify(
        completionId: 'unfinished-game',
        play: startWomboPlay(42),
        moves: [],
      ),
      throwsStateError,
    );
  });

  test('shared Wombo completed proof stays durable and version pinned', () async {
    var state = startSharedPatternWomboCelestialPlay(7);
    final moves = <Move>[];
    // The completed backend-generated seed-7 cross-runtime parity fixture.
    const taps = [
      [1, 2, 5], [0, 0, 3], [1, 5, 4], [1, 1, 3], [2, 5, 5],
      [2, 3, 7], [0, 3, 3], [1, 2, 6], [2, 7, 2], [0, 2, 2],
      [1, 2, 2], [2, 6, 1], [0, 4, 2], [1, 6, 6], [2, 5, 2],
      [0, 1, 5], [2, 3, 3], [0, 5, 1], [1, 5, 6],
    ];
    for (final tap in taps) {
      final move = Move(
        offerIndex: tap[0],
        tap: Coordinate(row: tap[1], column: tap[2]),
      );
      final outcome = applyWomboCelestialMove(state, move);
      expect(outcome.result, isA<WomboPlayMoveApplied>());
      state = outcome.state;
      moves.add(move);
    }
    expect(state.play.board.status, GameStatus.ended);
    expect(state.play.board.score, 5350);
    expect(state.play.bonusMovesGranted, 1);
    final proof = WomboCompletionProof.verify(
      completionId: 'wombo-shared-7',
      play: state.play,
      moves: moves,
    );
    expect(proof.rulesetId, kWomboSharedRulesetId);
    expect(proof.generatorId, kWomboSharedGeneratorId);
    final kv = MemoryKvStore();
    await WomboCompletionOutbox(kv).record(scope: account, proof: proof);
    final reopened = WomboCompletionOutbox(kv);
    expect(await reopened.pendingXp(account), 20);
    expect(await reopened.pendingXp(other), 0);
    expect((await reopened.records(account)).single.proof.toJson(), proof.toJson());
    var current = true;
    var rejected = 0;
    await reopened.sync(
      scope: account,
      stillCurrent: () => current,
      post: (_) async {
        current = false;
        return const WomboReplayReply(409, {'error': 'WOMBO_SCORE_MISMATCH'});
      },
      onConfirmed: (_) => fail('must not confirm'),
      onRejected: (_) => rejected++,
    );
    expect(rejected, 0);
    expect(await reopened.pendingXp(account), 20);
    current = true;
    await reopened.sync(
      scope: account,
      stillCurrent: () => current,
      post: (_) async => const WomboReplayReply(409, {'error': 'WOMBO_SCORE_MISMATCH'}),
      onConfirmed: (_) => fail('must not confirm'),
      onRejected: (id) {
        expect(id, proof.completionId);
        rejected++;
      },
    );
    expect(rejected, 1);
    expect(await reopened.pendingXp(account), 0);
    expect((await reopened.records(account)).single.state, WomboCompletionState.rejected);
    expect(
      () => WomboCompletionProof.parse({
        ...proof.toJson(),
        'generatorId': kWomboHybridGeneratorId,
      }),
      throwsFormatException,
    );
  });
  test('final obstacle-free Wombo proof survives reopening', () async {
    var state = startFinalPatternWomboCelestialPlay(7);
    final moves = <Move>[];
    const taps = [
      [0, 3, 6],
      [0, 3, 4],
      [0, 1, 5],
      [0, 7, 5],
      [2, 7, 0],
      [0, 2, 1],
      [2, 5, 4],
      [1, 7, 1],
      [0, 5, 5],
      [1, 4, 7],
      [2, 5, 5],
      [2, 0, 1],
      [1, 2, 6],
      [0, 2, 1],
      [0, 5, 1],
      [0, 0, 7],
      [0, 5, 0],
      [2, 7, 3],
      [2, 0, 6],
      [1, 6, 1],
      [1, 4, 1],
      [1, 3, 2],
      [0, 3, 4],
      [1, 1, 0],

    ];
    for (final tap in taps) {
      final move = Move(
        offerIndex: tap[0],
        tap: Coordinate(row: tap[1], column: tap[2]),
      );
      final outcome = applyWomboCelestialMove(state, move);
      expect(outcome.result, isA<WomboPlayMoveApplied>());
      state = outcome.state;
      moves.add(move);
    }
    expect(state.play.board.status, GameStatus.ended);
    expect(state.play.board.blocked, isEmpty);
    expect(state.play.board.score, 29380);
    expect(state.play.bonusMovesGranted, 6);
    final proof = WomboCompletionProof.verify(
      completionId: 'wombo-final-7',
      play: state.play,
      moves: moves,
    );
    expect(proof.rulesetId, kWomboFinalRulesetId);
    expect(proof.generatorId, kWomboFinalGeneratorId);
    final kv = MemoryKvStore();
    await WomboCompletionOutbox(kv).record(scope: account, proof: proof);
    final reopened = WomboCompletionOutbox(kv);
    expect(await reopened.pendingXp(account), 20);
    expect(await reopened.pendingXp(other), 0);
    expect(
      (await reopened.records(account)).single.proof.toJson(),
      proof.toJson(),
    );
    expect(
      () => WomboCompletionProof.parse({
        ...proof.toJson(),
        'generatorId': kWomboSharedGeneratorId,
      }),
      throwsFormatException,
    );
  });
  test('v5 extended Wombo proof survives reopening and retains all 8 bonus moves', () async {
    var state = startFinalPatternWomboCelestialPlay(7, extendedBonus: true);
    final moves = <Move>[];
    const taps = [
      [0, 3, 6],
      [0, 3, 4],
      [0, 1, 5],
      [0, 7, 5],
      [2, 7, 0],
      [0, 2, 1],
      [2, 5, 4],
      [1, 7, 1],
      [0, 5, 5],
      [1, 4, 7],
      [2, 5, 5],
      [2, 0, 1],
      [1, 2, 6],
      [0, 2, 1],
      [0, 5, 1],
      [0, 0, 7],
      [0, 5, 0],
      [2, 7, 3],
      [2, 0, 6],
      [1, 6, 1],
      [1, 4, 1],
      [1, 3, 2],
      [0, 3, 4],
      [1, 1, 0],
      [0, 0, 3],
      [0, 1, 7],

    ];
    for (final tap in taps) {
      final move = Move(
        offerIndex: tap[0],
        tap: Coordinate(row: tap[1], column: tap[2]),
      );
      final outcome = applyWomboCelestialMove(state, move);
      expect(outcome.result, isA<WomboPlayMoveApplied>());
      state = outcome.state;
      moves.add(move);
    }
    expect(state.play.board.status, GameStatus.ended);
    expect(state.play.board.blocked, isEmpty);
    expect(state.play.board.score, 30580);
    expect(state.play.bonusMovesGranted, 8);
    final proof = WomboCompletionProof.verify(
      completionId: 'wombo-extended-7',
      play: state.play,
      moves: moves,
    );
    expect(proof.rulesetId, kWomboExtendedRulesetId);
    expect(proof.generatorId, kWomboFinalGeneratorId);
    final kv = MemoryKvStore();
    await WomboCompletionOutbox(kv).record(scope: account, proof: proof);
    final reopened = WomboCompletionOutbox(kv);
    expect(await reopened.pendingXp(account), 20);
    expect(await reopened.pendingXp(other), 0);
    expect(
      (await reopened.records(account)).single.proof.toJson(),
      proof.toJson(),
    );
    expect(
      () => WomboCompletionProof.parse({
        ...proof.toJson(),
        'generatorId': kWomboSharedGeneratorId,
      }),
      throwsFormatException,
    );
  });
}
