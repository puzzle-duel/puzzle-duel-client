/// Directional placement for v4 pieces (same geometry as legacy).
library;

import 'failure.dart';
import 'types.dart';

sealed class V4PlacementResult {
  const V4PlacementResult();
}

final class V4PlacementRejected extends V4PlacementResult {
  const V4PlacementRejected(this.code);
  final V4GameplayRejection code;
}

final class V4PlacementUnsafe extends V4PlacementResult {
  const V4PlacementUnsafe(this.reason);
  final V4MoveSafety reason;
}

final class V4PlacementApplied extends V4PlacementResult {
  V4PlacementApplied({
    required this.landing,
    required this.offerIndex,
    required this.placedPiece,
    required List<List<V4Piece?>> cells,
    required List<V4Piece> remainingFuture,
    required this.replaced,
  }) : cells = List<List<V4Piece?>>.unmodifiable([
         for (final row in cells) List<V4Piece?>.unmodifiable(row),
       ]),
       remainingFuture = List<V4Piece>.unmodifiable(remainingFuture);

  final V4Coord landing;
  final int offerIndex;
  final V4Piece placedPiece;
  final List<List<V4Piece?>> cells;
  final List<V4Piece> remainingFuture;
  final bool replaced;
}

V4PlacementResult applyPlacementV4({
  required V4GameState state,
  required V4Move move,
}) {
  if (state.status == V4GameStatus.ended) {
    return const V4PlacementRejected(V4GameplayRejection.gameEnded);
  }
  if (move.offerIndex < 0 || move.offerIndex > 2) {
    return const V4PlacementUnsafe(V4MoveSafety.offerUnavailable);
  }
  if (!inBounds(move.row, move.col, state.boardSize)) {
    return const V4PlacementUnsafe(V4MoveSafety.tapOutOfBounds);
  }

  final offer = state.offers[move.offerIndex];
  final piece = offer.pieceOrNull;
  if (piece == null || !offer.isSelectable) {
    return const V4PlacementUnsafe(V4MoveSafety.offerUnavailable);
  }

  final obstacles = blockedKeySet(state.blocked);
  final tapKey = '${move.row},${move.col}';
  if (obstacles.contains(tapKey)) {
    return const V4PlacementRejected(V4GameplayRejection.blockedTap);
  }
  if (state.cells[move.row][move.col] != null) {
    return const V4PlacementRejected(V4GameplayRejection.occupiedTap);
  }

  final (dr, dc) = piece.direction.delta;
  final fr = move.row + dr;
  final fc = move.col + dc;
  late final int lr;
  late final int lc;
  if (inBounds(fr, fc, state.boardSize) &&
      !obstacles.contains('$fr,$fc') &&
      state.cells[fr][fc] == null) {
    lr = fr;
    lc = fc;
  } else {
    lr = move.row;
    lc = move.col;
  }

  final cells = copyCells(state.cells);
  cells[lr][lc] = piece;

  final future = List<V4Piece>.from(state.futurePieces);
  final replaced = future.isNotEmpty;
  if (replaced) {
    future.removeAt(0);
  }

  return V4PlacementApplied(
    landing: V4Coord(lr, lc),
    offerIndex: move.offerIndex,
    placedPiece: piece,
    cells: cells,
    remainingFuture: future,
    replaced: replaced,
  );
}
