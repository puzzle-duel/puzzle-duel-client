import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_command_queue.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

Map<String, Object?> _fixture(String name) {
  return jsonDecode(File('test/tournament/fixtures/$name').readAsStringSync())
      as Map<String, Object?>;
}

TournamentQueuedCommand _cmd(
  String key, {
  required GameState pre,
  required MoveApplied applied,
  int revision = 1,
}) {
  return TournamentQueuedCommand(
    idempotencyKey: key,
    expectedBoardRevision: revision,
    writerGeneration: 1,
    seriesId: 'series',
    ordinal: 1,
    accountScopeKey: 'player_11111111-1111-4111-8111-111111111111',
    accountEpoch: 1,
    tournamentEpoch: 1,
    body: {
      'commandType': 'move',
      'idempotencyKey': key,
    },
    preState: pre,
    predictedPostState: applied.finalState,
    predictedApplied: applied,
    offerIndex: 0,
    tap: Coordinate(row: 0, column: 2),
    expectedPreStateHash: 'pre',
  );
}

void main() {
  late GameState initial;
  late MoveApplied applied;

  setUp(() {
    final document = _fixture('V3-02-single-wave.json');
    initial = parseGameState(document['initialState']);
    final result = applyMove(
      initial,
      Move(offerIndex: 0, tap: Coordinate(row: 0, column: 2)),
    );
    expect(result, isA<MoveApplied>());
    applied = result as MoveApplied;
  });

  test('queue enforces capacity of 3 including in-flight', () {
    final queue = TournamentCommandQueue(capacity: 3);
    expect(queue.enqueue(_cmd('a', pre: initial, applied: applied)), isTrue);
    expect(
      queue.enqueue(_cmd('b', revision: 2, pre: initial, applied: applied)),
      isTrue,
    );
    expect(
      queue.enqueue(_cmd('c', revision: 3, pre: initial, applied: applied)),
      isTrue,
    );
    expect(
      queue.enqueue(_cmd('d', revision: 4, pre: initial, applied: applied)),
      isFalse,
    );
    expect(queue.isFull, isTrue);
    expect(queue.depth, 3);
  });

  test('FIFO confirm removes head only', () {
    final queue = TournamentCommandQueue(capacity: 3);
    queue.enqueue(_cmd('a', pre: initial, applied: applied));
    queue.enqueue(_cmd('b', revision: 2, pre: initial, applied: applied));
    queue.enqueue(_cmd('c', revision: 3, pre: initial, applied: applied));

    final started = queue.beginDispatch();
    expect(started?.command.idempotencyKey, 'a');
    expect(queue.hasInFlight, isTrue);
    expect(
      queue.confirmHead('a', started!.token)?.idempotencyKey,
      'a',
    );
    expect(queue.head?.idempotencyKey, 'b');
    expect(queue.depth, 2);
  });

  test('fail head drops dependents and does not blind-replay', () {
    final queue = TournamentCommandQueue();
    queue.enqueue(_cmd('a', pre: initial, applied: applied));
    queue.enqueue(_cmd('b', revision: 2, pre: initial, applied: applied));
    final started = queue.beginDispatch()!;
    final dropped = queue.failHeadAndInvalidateDependents('a', started.token);
    expect(dropped.map((c) => c.idempotencyKey), ['a', 'b']);
    expect(queue.isEmpty, isTrue);
    expect(queue.beginDispatch(), isNull);
  });

  test('timeout marks unknown without dropping queue', () {
    final queue = TournamentCommandQueue();
    queue.enqueue(_cmd('a', pre: initial, applied: applied));
    final started = queue.beginDispatch()!;
    expect(
      queue.markHeadUnknown('a', started.token)?.status,
      TournamentCommandStatus.unknown,
    );
    expect(queue.depth, 1);
    expect(queue.hasInFlight, isFalse);
  });

  test('beginDispatch on unknown reports recoveringUnknown', () {
    final queue = TournamentCommandQueue();
    queue.enqueue(_cmd('a', pre: initial, applied: applied));
    final first = queue.beginDispatch()!;
    queue.markHeadUnknown('a', first.token);
    final retry = queue.beginDispatch()!;
    expect(retry.recoveringUnknown, isTrue);
    expect(retry.command.idempotencyKey, 'a');
    expect(retry.token, isNot(first.token));
  });

  test('stale dispatch token cannot mutate queue', () {
    final queue = TournamentCommandQueue();
    queue.enqueue(_cmd('a', pre: initial, applied: applied));
    final started = queue.beginDispatch()!;
    queue.invalidateAll();
    expect(queue.confirmHead('a', started.token), isNull);
    expect(queue.markHeadUnknown('a', started.token), isNull);
    expect(queue.failHeadAndInvalidateDependents('a', started.token), isEmpty);
    queue.endDispatch(started.token); // no-op
    expect(queue.isDispatching, isFalse);
  });

  test('journal persists minimum fields without credentials', () async {
    final kv = MemoryKvStore();
    final journal = TournamentCommandJournal(kv);
    const scope = 'player_11111111-1111-4111-8111-111111111111';
    await journal.writeInFlight(
      accountScopeKey: scope,
      seriesId: 'series',
      ordinal: 1,
      idempotencyKey: 'tap-key',
      expectedBoardRevision: 2,
      writerGeneration: 1,
      offerIndex: 0,
      tapRow: 1,
      tapColumn: 2,
      body: const {
        'commandType': 'move',
        'idempotencyKey': 'tap-key',
      },
    );
    final read = await journal.read(scope);
    expect(read?['idempotencyKey'], 'tap-key');
    expect(read?.containsKey('token'), isFalse);
    expect(read?.containsKey('bearer'), isFalse);
    expect(read?.containsKey('sessionSecret'), isFalse);
    await journal.clear(scope);
    expect(await journal.read(scope), isNull);
  });
}
