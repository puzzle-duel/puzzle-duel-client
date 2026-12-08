/// Authoritative v4 replay over an accepted move ledger.
library;

import 'resolution.dart';
import 'types.dart';

const int kV4ReplayHardMoveCeiling = 10_000;

sealed class V4ReplayResult {
  const V4ReplayResult();
}

final class V4ReplayOk extends V4ReplayResult {
  const V4ReplayOk(this.finalState, this.applied);
  final V4GameState finalState;
  final List<V4MoveApplied> applied;
}

final class V4ReplayFail extends V4ReplayResult {
  const V4ReplayFail(this.reason, this.state);
  final String reason;
  final V4GameState state;
}

/// Replays [moves] from [initial]. Stops fail-closed on first rejection/unsafe.
V4ReplayResult replayV4({
  required V4GameState initial,
  required List<V4Move> moves,
}) {
  if (moves.length > kV4ReplayHardMoveCeiling) {
    return V4ReplayFail('replay_move_limit_exceeded', initial);
  }
  var state = initial;
  final applied = <V4MoveApplied>[];
  for (final move in moves) {
    final result = applyMoveV4(state, move);
    switch (result) {
      case V4MoveApplied():
        applied.add(result);
        state = result.finalState;
      case V4MoveRejected(:final code):
        return V4ReplayFail(code.name, state);
      case V4MoveUnsafe(:final reason):
        return V4ReplayFail(reason.name, state);
    }
  }
  return V4ReplayOk(state, List.unmodifiable(applied));
}
