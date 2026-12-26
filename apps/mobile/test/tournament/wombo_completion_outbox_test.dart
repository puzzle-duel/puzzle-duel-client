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
}
