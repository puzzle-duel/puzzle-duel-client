import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_completion_outbox.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

WomboCompletionProof naturalProof(String fixture, String id) {
  final v = jsonDecode(File('test/tournament/fixtures/$fixture.json').readAsStringSync()) as Map;
  var state = startRefillWomboCelestialPlay(v['seed'] as int);
  final moves = <Move>[];
  for (final raw in v['moves'] as List) {
    final move = Move(offerIndex: raw['offerIndex'] as int,
      tap: Coordinate(row: raw['tap']['row'] as int, column: raw['tap']['column'] as int));
    final result = applyWomboCelestialMove(state, move);
    expect(result.result, isA<WomboPlayMoveApplied>());
    state = result.state;
    moves.add(move);
  }
  expect(state.play.board.status, GameStatus.ended);
  expect(state.play.board.score, v['score']);
  expect(state.play.bestWaveCount, v['bestWave']);
  return WomboCompletionProof.verify(completionId: id, play: state.play, moves: moves);
}

Map<String, Object?> receipt(WomboCompletionProof p, {int previousXp = 0, int previousRevision = 0}) {
  final delta = p.estimatedXp;
  final next = ProgressionMath.snapshotForXp(previousXp + delta);
  final previous = ProgressionMath.snapshotForXp(previousXp);
  final revision = previousRevision + (delta > 0 ? 1 : 0);
  return {
    'verified': true, 'completionId': p.completionId, 'score': p.score,
    'bonusMoves': p.bonusMoves, 'bestWave': p.bestWave, 'xpDelta': delta,
    'xpGranted': delta > 0,
    'confirmedProfile': {'totalXP': next.totalXp, 'revision': revision,
      'level': next.level, 'frameTier': next.frameTier.wire},
    'progressionAward': delta == 0 ? null : {
      'granted': true, 'sourceType': 'wombo_completion', 'sourceId': p.completionId,
      'ruleVersion': ProgressionRule.version, 'xpDelta': delta,
      'awardedTotalXP': next.totalXp, 'revision': revision,
      'previousLevel': previous.level, 'awardedLevel': next.level,
      'levelsGained': next.level - previous.level, 'frameTier': next.frameTier.wire,
    },
  };
}

/// Simulated transport replies only. Actual PostgreSQL role, replay and reward
/// tests are backend CI gates; this test validates client cursor and fencing.
final class Inbox {
  Inbox(this.proof) : cursor = WomboProofCursor.start(proof.seed);
  final WomboCompletionProof proof;
  WomboProofCursor cursor;
  var requests = 0;
  var dropAckAt = -1;
  var verified = false;
  var corruptReceipt = false;
  final chunks = <Map<String, Object?>>[];
  Future<WomboReplayReply> post(Map<String, Object?> body) async {
    requests++;
    expect(body['completionId'], proof.completionId);
    if (body['kind'] == 'wombo_status_v1') {
      final r = receipt(proof);
      if (corruptReceipt) r['xpDelta'] = proof.estimatedXp + 1;
      return WomboReplayReply(200, {
        ...cursor.toJson(), 'state': verified ? 'verified' : 'pending',
        if (verified) 'receipt': r,
      });
    }
    final seq = body['sequence'] as int;
    if (seq < cursor.sequence) {
      expect(body, chunks[seq]);
      return WomboReplayReply(200, {...cursor.toJson(),
        'state': cursor.turn == proof.moves.length ? 'pending' : 'uploading'});
    }
    final chunk = WomboProofChunk.fromTerminal(
      completionId: proof.completionId, seed: proof.seed, moves: proof.moves,
      score: proof.score, bonusMoves: proof.bonusMoves, cursor: cursor,
    );
    expect(body, chunk.body);
    chunks.add(body);
    cursor = chunk.next;
    if (seq == dropAckAt) {
      dropAckAt = -1;
      throw StateError('transport disappeared after durable acceptance');
    }
    return WomboReplayReply(202, {...cursor.toJson(),
      'state': cursor.turn == proof.moves.length ? 'pending' : 'uploading'});
  }
}

void main() {
  final account = PracticeIdentityScope.tryPlayer('12345678-1234-4123-8123-123456789012')!;
  final other = PracticeIdentityScope.tryPlayer('12345678-1234-4123-8123-123456789013')!;

  test('v6 natural game uploads chunks, lost ACK resumes same bytes and never replays on receipt read', () async {
    final proof = naturalProof('natural-terminal-vector', 'wombo-v6-ack');
    expect(proof.estimatedXp, 2);
    final kv = MemoryKvStore();
    await WomboCompletionOutbox(kv).record(scope: account, proof: proof);
    final inbox = Inbox(proof)..dropAckAt = 1;
    var confirmed = 0;
    Future<void> sync(WomboCompletionOutbox outbox) => outbox.sync(
      scope: account, stillCurrent: () => true, post: inbox.post,
      onConfirmed: (r) {expect(WomboConfirmation.fromValidatedReceipt(r).xpDelta, 2); confirmed++;},
    );
    await sync(WomboCompletionOutbox(kv));
    expect(inbox.chunks.length, 2);
    expect(await WomboCompletionOutbox(kv).hasPending(account), true);
    expect(await WomboCompletionOutbox(kv).pendingXp(other), 0);
    await sync(WomboCompletionOutbox(kv));
    expect(inbox.chunks.length, 2); // exact duplicate, not a second logical game
    expect(confirmed, 0);
    inbox.verified = true;
    inbox.corruptReceipt = true;
    await sync(WomboCompletionOutbox(kv));
    expect(confirmed, 0);
    inbox.corruptReceipt = false;
    await sync(WomboCompletionOutbox(kv));
    expect(confirmed, 1);
    expect(await WomboCompletionOutbox(kv).hasPending(account), false);
    final count = inbox.requests;
    await sync(WomboCompletionOutbox(kv));
    expect(inbox.requests, count);
  });

  test('natural zero XP is pending even with zero pending sum and confirms with no ledger award', () async {
    final proof = naturalProof('zero-xp-terminal-vector', 'wombo-v6-zero');
    expect(proof.score, 0);
    expect(proof.estimatedXp, 0);
    final kv = MemoryKvStore();
    final outbox = WomboCompletionOutbox(kv);
    await outbox.record(scope: account, proof: proof);
    expect(await outbox.pendingXp(account), 0);
    expect(await outbox.hasPending(account), true);
    final inbox = Inbox(proof)..verified = true;
    WomboConfirmation? result;
    await outbox.sync(scope: account, stillCurrent: () => true, post: inbox.post,
      onConfirmed: (r) => result = WomboConfirmation.fromValidatedReceipt(r));
    expect(result!.xpDelta, 0);
    expect(result!.totalXP, 0);
    expect(result!.revision, 0);
    expect(await outbox.hasPending(account), false);
    expect((await WomboCompletionOutbox(kv).records(account)).single.state,
      WomboCompletionState.confirmed);
  });

  test('expired partial upload resumes from root without rejection or XP loss', () async {
    final proof = naturalProof('natural-terminal-vector', 'wombo-v6-expiry');
    final kv = MemoryKvStore();
    final first = WomboCompletionOutbox(kv);
    await first.record(scope: account, proof: proof);
    final inbox = Inbox(proof);
    Future<void> sync(WomboCompletionOutbox outbox, WomboReplayPost post, void Function(Map<String, Object?>) onConfirmed) =>
        outbox.sync(scope: account, stillCurrent: () => true, post: post, onConfirmed: onConfirmed);
    await sync(first, (body) async {
      if (body['sequence'] == 1) return const WomboReplayReply(503, {});
      return inbox.post(body);
    }, (_) => fail('Partial proof confirmed'));
    expect(inbox.cursor.sequence, 1);
    final restarted = WomboCompletionOutbox(kv);
    await sync(restarted, (body) async {
      if (body['kind'] == 'wombo_status_v1') return const WomboReplayReply(404, {});
      expect(body['sequence'], 1);
      return const WomboReplayReply(409, {'error': 'IDEMPOTENCY_PAYLOAD_CONFLICT'});
    }, (_) => fail('Expired proof confirmed'));
    expect(await restarted.hasPending(account), true);
    await sync(restarted, (body) async {
      expect(body['sequence'], 0);
      return const WomboReplayReply(429, {'error': 'WOMBO_QUEUE_BUSY'});
    }, (_) => fail('Backpressure confirmed'));
    final freshInbox = Inbox(proof)..verified = true;
    var confirmed = 0;
    await sync(WomboCompletionOutbox(kv), freshInbox.post, (_) => confirmed++);
    expect(freshInbox.chunks.first['sequence'], 0);
    expect(confirmed, 1);
    expect(await restarted.hasPending(account), false);
  });

  test('account switch on delayed chunk acknowledgment cannot update another account', () async {
    final proof = naturalProof('natural-terminal-vector', 'wombo-v6-fence');
    final kv = MemoryKvStore();
    final outbox = WomboCompletionOutbox(kv);
    await outbox.record(scope: account, proof: proof);
    final inbox = Inbox(proof);
    var active = true;
    await outbox.sync(scope: account, stillCurrent: () => active,
      post: (body) async {
        final reply = await inbox.post(body);
        active = false;
        return reply;
      }, onConfirmed: (_) => fail('Stale account confirmed'));
    expect(await outbox.hasPending(account), true);
    expect(await outbox.records(other), isEmpty);
    active = true;
    inbox.verified = true;
    var confirmed = false;
    await outbox.sync(scope: account, stillCurrent: () => active, post: inbox.post,
      onConfirmed: (_) => confirmed = true);
    expect(confirmed, true);
    expect(await outbox.records(other), isEmpty);
  });
}
