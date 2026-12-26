part of '../../puzzle_duel_rules.dart';

/// Isolated Wombo board. Not a Tournament/Practice [GameState] wire document.
final class WomboCoreState {
  WomboCoreState({
    required List<List<Piece?>> cells,
    required List<Coordinate> blocked,
    required List<OfferSlot> offers,
    required List<Piece> futurePieces,
    required this.turnsUsed,
    required this.score,
    required this.status,
    this.moveLimit,
    WomboRulesetConfig config = WomboRulesetConfig.phase1,
  }) : config = config,
       cells = _freezeCells(cells),
       blocked = List<Coordinate>.unmodifiable(blocked),
       offers = List<OfferSlot>.unmodifiable(offers),
       futurePieces = List<Piece>.unmodifiable(futurePieces) {
    _requireWomboBoard(this.cells, this.blocked, config);
    if (this.offers.length != 3) {
      throw ArgumentError('Wombo keeps the three-offer tray');
    }
    if (turnsUsed < 0 || score < 0) {
      throw ArgumentError('Wombo turns and score must be non-negative');
    }
    if (moveLimit != null && moveLimit! < 1) {
      throw ArgumentError('Configured Wombo move limit must be positive');
    }
  }

  final WomboRulesetConfig config;
  final List<List<Piece?>> cells;
  final List<Coordinate> blocked;
  final List<OfferSlot> offers;
  final List<Piece> futurePieces;
  final int turnsUsed;
  final int score;
  final GameStatus status;

  /// Null means the economy move limit is still unresolved.
  final int? moveLimit;

  int get boardSize => config.boardSize;

  Map<String, Object?> toJson() => {
    'rulesetId': config.rulesetId,
    'rulesetVersion': config.rulesetVersion,
    'boardSize': boardSize,
    'moveLimit': moveLimit,
    'moveLimitStatus': moveLimit == null ? 'unresolved' : 'configured',
    'blocked': [for (final cell in blocked) cell.toJson()],
    'cells': [
      for (final row in cells) [for (final cell in row) cell?.toJson()],
    ],
    'offers': [
      for (final offer in offers)
        offer.pieceOrNull == null ? null : offer.pieceOrNull!.toJson(),
    ],
    'futurePieces': [for (final piece in futurePieces) piece.toJson()],
    'turnsUsed': turnsUsed,
    'score': score,
    'status': status.wire,
  };
}

final class WomboWaveEvent {
  WomboWaveEvent({
    required this.waveIndex,
    required List<WomboMatchGroup> matchedGroups,
    required List<Coordinate> clearedCells,
    required List<MovedPiece> movedPieces,
    required this.scoreDelta,
    required List<List<Piece?>> boardAfterClear,
    required List<List<Piece?>> boardAfterShift,
  }) : matchedGroups = List<WomboMatchGroup>.unmodifiable(matchedGroups),
       clearedCells = List<Coordinate>.unmodifiable(clearedCells),
       movedPieces = List<MovedPiece>.unmodifiable(movedPieces),
       boardAfterClear = _freezeCells(boardAfterClear),
       boardAfterShift = _freezeCells(boardAfterShift);

  final int waveIndex;
  final List<WomboMatchGroup> matchedGroups;
  final List<Coordinate> clearedCells;
  final List<MovedPiece> movedPieces;
  final int scoreDelta;
  final List<List<Piece?>> boardAfterClear;
  final List<List<Piece?>> boardAfterShift;

  Map<String, Object?> toJson() => {
    'waveIndex': waveIndex,
    'matchedGroups': [
      for (final group in matchedGroups)
        {
          'groupId': group.groupId,
          'groupSize': group.groupSize,
          'shape': group.shape.wire,
          'matchedCells': [for (final cell in group.cells) cell.toJson()],
        },
    ],
    'clearedCells': [for (final cell in clearedCells) cell.toJson()],
    'movedPieces': [for (final piece in movedPieces) piece.toJson()],
    'scoreDelta': scoreDelta,
    'boardAfterClear': [
      for (final row in boardAfterClear)
        [for (final cell in row) cell?.toJson()],
    ],
    'boardAfterShift': [
      for (final row in boardAfterShift)
        [for (final cell in row) cell?.toJson()],
    ],
  };
}

sealed class WomboMoveResult {
  const WomboMoveResult();
}

final class WomboMoveApplied extends WomboMoveResult {
  WomboMoveApplied({
    required this.landing,
    required this.turnsUsed,
    required this.scoreDelta,
    required this.waveCount,
    required List<WomboWaveEvent> waves,
    required this.finalState,
  }) : waves = List<WomboWaveEvent>.unmodifiable(waves);

  final Coordinate landing;
  final int turnsUsed;
  final int scoreDelta;

  /// Wave count for a later bonus-move economy. Thresholds stay unresolved here.
  final int waveCount;
  final List<WomboWaveEvent> waves;
  final WomboCoreState finalState;

  Map<String, Object?> toJson() => {
    'legal': true,
    'landing': landing.toJson(),
    'turnsUsed': turnsUsed,
    'scoreDelta': scoreDelta,
    'waveCount': waveCount,
    'waves': [for (final wave in waves) wave.toJson()],
    'finalState': finalState.toJson(),
  };
}

final class WomboMoveRejected extends WomboMoveResult {
  const WomboMoveRejected({required this.code, required this.state});

  final GameplayRejection code;
  final WomboCoreState state;
}

enum WomboMoveSafety {
  tapOutOfBounds,
  offerUnavailable,
  unresolvedPreMoveGroup,
  resolutionCorrupt,
  waveBoundExceeded,
  repeatedState,
  scoreOverflow,
  invalidFinalState,
}

final class WomboMoveUnsafe extends WomboMoveResult {
  const WomboMoveUnsafe({required this.reason, required this.state});

  final WomboMoveSafety reason;
  final WomboCoreState state;
}

void _requireWomboBoard(
  List<List<Piece?>> cells,
  List<Coordinate> blocked,
  WomboRulesetConfig config,
) {
  if (config.usesFinalPatterns && blocked.isNotEmpty) {
    throw ArgumentError('final Wombo board must not contain obstacles');
  }
  if (config.gravityEnabled ||
      config.diagonalAdjacency ||
      !config.orthogonalAdjacency ||
      cells.length != config.boardHeight) {
    throw ArgumentError('Wombo board must match the versioned ruleset');
  }
  for (final row in cells) {
    if (row.length != config.boardWidth) {
      throw ArgumentError('Wombo board must match the versioned ruleset');
    }
  }
  final issues = _Issues();
  _requireBlockedGeometry(cells, blocked, issues);
  issues.throwIfNeeded();
}

/// Placement adapter. Builds a temporary v2 carrier only to call [applyPlacement].
/// The carrier identity is discarded; Wombo identity stays [kWomboRulesetId].
PlacementResult applyWomboPlacement(WomboCoreState state, Move move) {
  final carrierLimit = state.moveLimit ?? (state.turnsUsed + 1);
  final carrier = GameState._(
    rulesVersion: RulesVersion.core001V2,
    boardSize: state.boardSize,
    moveLimit: carrierLimit < 1 ? 1 : carrierLimit,
    blocked: state.blocked,
    cells: state.cells,
    offers: state.offers,
    futurePieces: state.futurePieces,
    turnsUsed: state.turnsUsed,
    score: state.score,
    status: state.status,
  );
  return applyPlacement(carrier, move);
}

/// Directional shift adapter. Calls the existing simultaneous [applyShift].
ShiftResult applyWomboShift(
  List<List<Piece?>> cells, {
  required List<Coordinate> blocked,
}) {
  return applyShift(cells, blocked: blocked);
}

String _womboFingerprint(List<List<Piece?>> cells) {
  final buffer = StringBuffer();
  for (final row in cells) {
    for (final cell in row) {
      if (cell == null) {
        buffer.write('.');
      } else {
        buffer
          ..write(cell.shape.wire)
          ..write('/')
          ..write(cell.direction.wire);
      }
      buffer.write('|');
    }
  }
  return buffer.toString();
}

List<List<Piece?>> _clearWomboCells(
  List<List<Piece?>> cells,
  List<Coordinate> cleared,
) {
  final after = _copyCells(cells);
  final seen = <String>{};
  for (final cell in cleared) {
    final key = '${cell.row},${cell.column}';
    if (!seen.add(key) || after[cell.row][cell.column] == null) {
      throw StateError('Wombo clear touched a cell twice');
    }
    after[cell.row][cell.column] = null;
  }
  return after;
}

/// Resolves one Wombo move. Does not call [applyMove] or [_resolveCascades].
WomboMoveResult applyWomboCoreMove(WomboCoreState state, Move move) {
  if (scanWomboGroups(state.cells, config: state.config).foundGroup) {
    return WomboMoveUnsafe(
      reason: WomboMoveSafety.unresolvedPreMoveGroup,
      state: state,
    );
  }

  final placement = applyWomboPlacement(state, move);
  switch (placement) {
    case PlacementRejected(:final code):
      return WomboMoveRejected(code: code, state: state);
    case PlacementUnsafe(:final reason):
      return WomboMoveUnsafe(
        reason: switch (reason) {
          PlacementSafety.tapOutOfBounds => WomboMoveSafety.tapOutOfBounds,
          PlacementSafety.offerUnavailable => WomboMoveSafety.offerUnavailable,
          PlacementSafety.integerOverflow => WomboMoveSafety.scoreOverflow,
        },
        state: state,
      );
    case final PlacementApplied applied:
      return _resolveWomboApplied(state, applied);
  }
}

WomboMoveResult _resolveWomboApplied(
  WomboCoreState original,
  PlacementApplied applied,
) {
  final config = original.config;
  var board = _copyCells(applied.cells);
  final occupiedAfterPlacement = _occupiedCount(board);
  final maxWaves = occupiedAfterPlacement ~/ config.minimumClearSize;
  final waves = <WomboWaveEvent>[];
  final seenBoards = <String>{_womboFingerprint(board)};
  var clearedSinceShift = false;
  var scoreDelta = 0;

  WomboMoveUnsafe fail(WomboMoveSafety reason) =>
      WomboMoveUnsafe(reason: reason, state: original);

  while (true) {
    final scan = scanWomboGroups(board, config: config);
    if (scan.foundGroup && !(config.usesSharedPatterns && clearedSinceShift)) {
      if (waves.length >= maxWaves) {
        return fail(WomboMoveSafety.waveBoundExceeded);
      }
      if (scan.clearedCells.length < config.minimumClearSize) {
        return fail(WomboMoveSafety.resolutionCorrupt);
      }
      final before = _occupiedCount(board);
      late final List<List<Piece?>> afterClear;
      try {
        afterClear = _clearWomboCells(board, scan.clearedCells);
      } on StateError {
        return fail(WomboMoveSafety.resolutionCorrupt);
      }
      if (_occupiedCount(afterClear) != before - scan.clearedCells.length) {
        return fail(WomboMoveSafety.resolutionCorrupt);
      }

      // Historical contracts rescan before shifting. Shared geometry shifts
      // after every clear, before considering another eligible group.
      final waveIndex = waves.length + 1;
      late final int waveScore;
      try {
        waveScore = womboWaveScore(
          groups: scan.groups,
          waveIndex: waveIndex,
          config: config,
        );
      } on StateError {
        return fail(WomboMoveSafety.resolutionCorrupt);
      }
      var overflow = false;
      scoreDelta = checkedNonNegAdd(
        scoreDelta,
        waveScore,
        onOverflow: () => overflow = true,
      );
      if (overflow) return fail(WomboMoveSafety.scoreOverflow);

      waves.add(
        WomboWaveEvent(
          waveIndex: waveIndex,
          matchedGroups: scan.groups,
          clearedCells: scan.clearedCells,
          movedPieces: const [],
          scoreDelta: waveScore,
          boardAfterClear: afterClear,
          boardAfterShift: afterClear,
        ),
      );
      board = afterClear;
      clearedSinceShift = true;
      continue;
    }

    if (!clearedSinceShift) break;

    late final ShiftResult shift;
    try {
      shift = applyWomboShift(board, blocked: original.blocked);
    } on ValidationFailure {
      return fail(WomboMoveSafety.resolutionCorrupt);
    } on StateError {
      return fail(WomboMoveSafety.resolutionCorrupt);
    }
    if (_occupiedCount(shift.cells) != _occupiedCount(board)) {
      return fail(WomboMoveSafety.resolutionCorrupt);
    }
    final last = waves.removeLast();
    waves.add(
      WomboWaveEvent(
        waveIndex: last.waveIndex,
        matchedGroups: last.matchedGroups,
        clearedCells: last.clearedCells,
        movedPieces: shift.moved,
        scoreDelta: last.scoreDelta,
        boardAfterClear: last.boardAfterClear,
        boardAfterShift: shift.cells,
      ),
    );
    board = _copyCells(shift.cells);
    clearedSinceShift = false;

    final fingerprint = _womboFingerprint(board);
    final postShift = scanWomboGroups(board, config: config);
    if (!postShift.foundGroup && !seenBoards.add(fingerprint)) {
      return fail(WomboMoveSafety.repeatedState);
    }
    seenBoards.add(fingerprint);
  }

  if (scanWomboGroups(board, config: config).foundGroup) {
    return fail(WomboMoveSafety.invalidFinalState);
  }

  final offers = _copyOfferSlots(original.offers);
  var future = List<Piece>.of(original.futurePieces);
  switch (applied.offerConsumption) {
    case OfferWillReplace(
      :final offerIndex,
      :final replacement,
      :final remainingFuture,
    ):
      offers[offerIndex] = OfferLive(replacement);
      future = List<Piece>.of(remainingFuture);
    case OfferReplacementDeferred(:final offerIndex):
      offers[offerIndex] = const OfferSpent();
      future = <Piece>[];
  }

  var overflow = false;
  final score = checkedNonNegAdd(
    original.score,
    scoreDelta,
    onOverflow: () => overflow = true,
  );
  if (overflow) return fail(WomboMoveSafety.scoreOverflow);

  final budgetEnded =
      original.moveLimit != null && applied.turnsUsed >= original.moveLimit!;
  final probe = WomboCoreState(
    cells: board,
    blocked: original.blocked,
    offers: offers,
    futurePieces: future,
    turnsUsed: applied.turnsUsed,
    score: score,
    status: GameStatus.inProgress,
    moveLimit: original.moveLimit,
    config: config,
  );
  final noLegal = !_womboHasLegalPlacement(probe);
  final ended = budgetEnded || noLegal;

  return WomboMoveApplied(
    landing: applied.landing,
    turnsUsed: applied.turnsUsed,
    scoreDelta: scoreDelta,
    waveCount: waves.length,
    waves: waves,
    finalState: WomboCoreState(
      cells: board,
      blocked: original.blocked,
      offers: offers,
      futurePieces: future,
      turnsUsed: applied.turnsUsed,
      score: score,
      status: ended ? GameStatus.ended : GameStatus.inProgress,
      moveLimit: original.moveLimit,
      config: config,
    ),
  );
}

bool _womboHasLegalPlacement(WomboCoreState state) {
  for (var offerIndex = 0; offerIndex < state.offers.length; offerIndex++) {
    final slot = state.offers[offerIndex];
    final piece = slot.pieceOrNull;
    if (!slot.isSelectable || piece == null) continue;
    for (var row = 0; row < state.boardSize; row++) {
      for (var column = 0; column < state.boardSize; column++) {
        if (canPlaceAt(
          boardSize: state.boardSize,
          cells: state.cells,
          blocked: state.blocked,
          piece: piece,
          tap: Coordinate._(row, column),
        )) {
          return true;
        }
      }
    }
  }
  return false;
}

/// Board-only resolution. The input may already contain Wombo groups.
/// Used by tests and later generators. Does not place a piece.
WomboMoveApplied resolveWomboBoard({
  required List<List<Piece?>> cells,
  required List<Coordinate> blocked,
  WomboRulesetConfig config = WomboRulesetConfig.phase1,
}) {
  final offers = const [
    OfferLive(Piece(shape: Shape.circle, direction: Direction.up)),
    OfferLive(Piece(shape: Shape.diamond, direction: Direction.up)),
    OfferLive(Piece(shape: Shape.triangle, direction: Direction.up)),
  ];
  final state = WomboCoreState(
    cells: _stableOrEmptyCarrier(cells, blocked, config),
    blocked: blocked,
    offers: offers,
    futurePieces: const [],
    turnsUsed: 0,
    score: 0,
    status: GameStatus.inProgress,
    config: config,
  );
  final applied = PlacementApplied(
    before: GameState._(
      rulesVersion: RulesVersion.core001V2,
      boardSize: config.boardSize,
      moveLimit: 1,
      blocked: blocked,
      cells: state.cells,
      offers: offers,
      futurePieces: const [],
      turnsUsed: 0,
      score: 0,
      status: GameStatus.inProgress,
    ),
    placedPiece: offers.first.pieceOrNull!,
    landing: Coordinate._(0, 0),
    offerIndex: 0,
    cells: cells,
    turnsUsed: 1,
    score: 0,
    offerConsumption: const OfferReplacementDeferred(offerIndex: 0),
  );
  final result = _resolveWomboApplied(state, applied);
  if (result is! WomboMoveApplied) {
    throw StateError('Wombo board resolution failed closed: $result');
  }
  return result;
}

/// Carrier cells for board-only resolution. The wave loop reads
/// [PlacementApplied.cells], so the carrier only needs valid geometry.
List<List<Piece?>> _stableOrEmptyCarrier(
  List<List<Piece?>> cells,
  List<Coordinate> blocked,
  WomboRulesetConfig config,
) {
  _requireWomboBoard(cells, blocked, config);
  return [
    for (var row = 0; row < config.boardHeight; row++)
      [for (var column = 0; column < config.boardWidth; column++) null],
  ];
}
