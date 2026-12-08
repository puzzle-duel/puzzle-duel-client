/// core-001.v4 move resolution: place → wild match → special closure → shift.
library;

import 'bonus.dart';
import 'effects.dart';
import 'failure.dart';
import 'match.dart';
import 'placement.dart';
import 'shift.dart';
import 'types.dart';

final class V4WaveResult {
  V4WaveResult({
    required this.wave,
    required List<V4Coord> cleared,
    required List<V4Activation> activations,
    required List<V4MovedPiece> moved,
    required this.scoreDelta,
    required this.hasMultiplier,
  }) : cleared = List<V4Coord>.unmodifiable(cleared),
       activations = List<V4Activation>.unmodifiable(activations),
       moved = List<V4MovedPiece>.unmodifiable(moved);

  final int wave;
  final List<V4Coord> cleared;
  final List<V4Activation> activations;
  final List<V4MovedPiece> moved;
  final int scoreDelta;
  final bool hasMultiplier;
}

sealed class V4MoveResult {
  const V4MoveResult();
}

final class V4MoveRejected extends V4MoveResult {
  const V4MoveRejected(this.code, this.state);
  final V4GameplayRejection code;
  final V4GameState state;
}

final class V4MoveUnsafe extends V4MoveResult {
  const V4MoveUnsafe(this.reason, this.state);
  final V4MoveSafety reason;
  final V4GameState state;
}

final class V4MoveApplied extends V4MoveResult {
  V4MoveApplied({
    required this.before,
    required this.finalState,
    required List<V4WaveResult> waves,
    required this.bonusGrantedThisMove,
    required this.landing,
  }) : waves = List<V4WaveResult>.unmodifiable(waves);

  final V4GameState before;
  final V4GameState finalState;
  final List<V4WaveResult> waves;
  final int bonusGrantedThisMove;
  final V4Coord landing;
}

V4MoveResult applyMoveV4(V4GameState state, V4Move move) {
  if (state.rulesVersion != kCore001V4) {
    return V4MoveUnsafe(V4MoveSafety.rulesVersionMismatch, state);
  }

  // Pre-move unresolved match (wild-aware).
  if (findMatchesV4(state.cells).isNotEmpty) {
    return V4MoveUnsafe(V4MoveSafety.unresolvedPreMoveMatch, state);
  }

  final placed = applyPlacementV4(state: state, move: move);
  switch (placed) {
    case V4PlacementRejected(:final code):
      return V4MoveRejected(code, state);
    case V4PlacementUnsafe(:final reason):
      return V4MoveUnsafe(reason, state);
    case V4PlacementApplied():
      break;
  }
  final placement = placed as V4PlacementApplied;

  var board = copyCells(placement.cells);
  final waves = <V4WaveResult>[];
  final initialOccupied = occupiedCount(board);
  final maxWaves = initialOccupied ~/ 3;

  while (true) {
    final matches = findMatchesV4(board);
    if (matches.isEmpty) break;
    if (waves.length >= maxWaves) {
      return V4MoveUnsafe(V4MoveSafety.cascadeBoundExceeded, state);
    }

    final snapshot = copyCells(board);
    final closure = resolveSpecialClosure(
      snapshot: snapshot,
      matchCells: matches,
      blocked: state.blocked,
    );
    if (closure.cleared.length < 3) {
      return V4MoveUnsafe(V4MoveSafety.cascadeCorrupt, state);
    }

    final beforeOcc = occupiedCount(board);
    final afterClear = copyCells(board);
    for (final c in closure.cleared) {
      if (afterClear[c.row][c.column] == null) {
        return V4MoveUnsafe(V4MoveSafety.cascadeCorrupt, state);
      }
      afterClear[c.row][c.column] = null;
    }
    if (occupiedCount(afterClear) != beforeOcc - closure.cleared.length) {
      return V4MoveUnsafe(V4MoveSafety.cascadeCorrupt, state);
    }

    late final V4ShiftResult shift;
    try {
      shift = applyShiftV4(afterClear, blocked: state.blocked);
    } catch (_) {
      return V4MoveUnsafe(V4MoveSafety.invalidShiftGeometry, state);
    }
    if (occupiedCount(shift.cells) != beforeOcc - closure.cleared.length) {
      return V4MoveUnsafe(V4MoveSafety.cascadeCorrupt, state);
    }

    final waveIndex = waves.length + 1;
    final mult = closure.hasMultiplier ? 2 : 1;
    final scoreDelta = closure.cleared.length * 100 * waveIndex * mult;
    waves.add(
      V4WaveResult(
        wave: waveIndex,
        cleared: closure.cleared,
        activations: closure.activations,
        moved: shift.moved,
        scoreDelta: scoreDelta,
        hasMultiplier: closure.hasMultiplier,
      ),
    );
    board = copyCells(shift.cells);
  }

  var totalScore = state.score;
  for (final w in waves) {
    totalScore += w.scoreDelta;
  }

  final bonus = grantBonus(
    waveCount: waves.length,
    bonusCap: state.bonusCap,
    bonusGranted: state.bonusGranted,
  );
  final newBonusGranted = state.bonusGranted + bonus;
  final effectiveLimit = state.baseMoveLimit + newBonusGranted;
  final turnsUsed = state.turnsUsed + 1;

  final offers = List<V4OfferSlot>.from(state.offers);
  final future = List<V4Piece>.from(placement.remainingFuture);
  if (turnsUsed >= effectiveLimit) {
    offers[placement.offerIndex] = const V4OfferSpent();
    // Retain unused reserve in futurePieces without exposing new offer.
  } else if (placement.replaced) {
    // Consumed slot already advanced future in placement; put next into slot.
    // placement.remainingFuture is post-pop; the popped piece should fill slot.
    // Re-read: placement pops future[0] as replacement when non-empty.
    // We need that replacement piece in the slot.
    final originalFuture = state.futurePieces;
    if (originalFuture.isNotEmpty) {
      offers[placement.offerIndex] = V4OfferLive(originalFuture.first);
    } else {
      offers[placement.offerIndex] = const V4OfferSpent();
    }
  } else {
    offers[placement.offerIndex] = const V4OfferSpent();
  }

  var status = V4GameStatus.inProgress;
  V4TerminalReason? terminal;
  if (turnsUsed >= effectiveLimit) {
    status = V4GameStatus.ended;
    terminal = V4TerminalReason.moveLimitReached;
  } else if (!_hasLegalMove(board, state.blocked, offers, state.boardSize)) {
    status = V4GameStatus.ended;
    terminal = V4TerminalReason.noLegalMoves;
  }

  final finalState = V4GameState(
    boardSize: state.boardSize,
    baseMoveLimit: state.baseMoveLimit,
    bonusCap: state.bonusCap,
    bonusGranted: newBonusGranted,
    blocked: state.blocked,
    cells: board,
    offers: offers,
    futurePieces: turnsUsed >= effectiveLimit ? state.futurePieces : future,
    turnsUsed: turnsUsed,
    score: totalScore,
    status: status,
    terminalReason: terminal,
  );

  return V4MoveApplied(
    before: state,
    finalState: finalState,
    waves: waves,
    bonusGrantedThisMove: bonus,
    landing: placement.landing,
  );
}

bool _hasLegalMove(
  List<List<V4Piece?>> cells,
  List<V4Coord> blocked,
  List<V4OfferSlot> offers,
  int boardSize,
) {
  final obstacles = blockedKeySet(blocked);
  var anyOffer = false;
  for (final o in offers) {
    if (o.isSelectable) anyOffer = true;
  }
  if (!anyOffer) return false;
  for (var r = 0; r < boardSize; r++) {
    for (var c = 0; c < boardSize; c++) {
      if (obstacles.contains('$r,$c')) continue;
      if (cells[r][c] == null) return true;
    }
  }
  return false;
}
