/// Validation and move-safety codes for core-001.v4 only.
library;

enum V4ValidationCode {
  missingField,
  unexpectedProperty,
  unknownRulesVersion,
  malformedBoard,
  malformedCoordinate,
  blockedOutOfRange,
  duplicateBlocked,
  blockedNotRowMajor,
  blockedCellOccupied,
  malformedPiece,
  malformedShape,
  malformedDirection,
  malformedAxis,
  malformedKind,
  malformedOffers,
  illegalTurnCount,
  malformedScore,
  inconsistentStatus,
  unresolvedInitialMatch,
  malformedMove,
  illegalOfferIndex,
  malformedOfferSlot,
  inconsistentTerminalReason,
  spentWithFuturePieces,
  integerOutOfRange,
  bonusInvariant,
}

class V4ValidationFailure implements Exception {
  V4ValidationFailure(Iterable<V4ValidationCode> codes)
    : codes = List<V4ValidationCode>.unmodifiable({...codes});

  final List<V4ValidationCode> codes;

  @override
  String toString() => 'V4ValidationFailure(${codes.join(', ')})';
}

enum V4GameplayRejection { blockedTap, occupiedTap, gameEnded }

enum V4MoveSafety {
  tapOutOfBounds,
  offerUnavailable,
  unresolvedPreMoveMatch,
  cascadeCorrupt,
  cascadeBoundExceeded,
  invalidShiftGeometry,
  invalidFinalState,
  scoreOverflow,
  integerOverflow,
  rulesVersionMismatch,
}

class V4Issues {
  final List<V4ValidationCode> codes = [];

  void add(V4ValidationCode code) {
    if (!codes.contains(code)) codes.add(code);
  }

  bool get isEmpty => codes.isEmpty;

  void throwIfNeeded() {
    if (codes.isNotEmpty) throw V4ValidationFailure(codes);
  }
}
