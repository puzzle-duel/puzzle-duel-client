part of '../../puzzle_duel_rules.dart';

/// Hybrid candidate retains the common Celestial FIFO transport and Wombo's
/// deterministic core. v1 remains available for historical replay.
final class WomboCelestialState {
  WomboCelestialState({
    required this.play,
    required List<List<Piece?>> queue,
    required this.nextRowIndex,
  }) : queue = _freezeCells(queue) {
    if ((play.board.config.rulesetId != kWomboHybridRulesetId &&
            play.board.config.rulesetId != kWomboSharedRulesetId &&
            play.board.config.rulesetId != kWomboFinalRulesetId &&
            play.board.config.rulesetId != kWomboExtendedRulesetId &&
            !play.board.config.usesRefillOffers) ||
        queue.length != kCelestialQueueDepth ||
        queue.any((row) => row.length != play.board.boardSize) ||
        nextRowIndex < queue.length) {
      throw ArgumentError('invalid hybrid Wombo envelope');
    }
  }

  final WomboPlayState play;
  final List<List<Piece?>> queue;
  final int nextRowIndex;
}

/// Same presentation contract used by Practice/Tournament. The authoritative
/// result and exact Wombo group scores are kept alongside the transport events.
final class WomboCelestialMove implements CelestialFlowPresentation {
  WomboCelestialMove({
    required this.result,
    required this.state,
    this.beforeFlow,
    List<CelestialFlowStep<CelestialCell>> flowSteps = const [],
    List<CelestialSeamWave> seamWaves = const [],
  }) : flowSteps = List.unmodifiable(flowSteps),
       seamWaves = List.unmodifiable(seamWaves);

  final WomboPlayMoveResult result;
  final WomboCelestialState state;
  @override
  final MoveApplied? beforeFlow;
  @override
  final List<CelestialFlowStep<CelestialCell>> flowSteps;
  @override
  final List<CelestialSeamWave> seamWaves;

  @override
  GameState get finalBoard => womboPresentationBoard(state.play.board);
}

/// Deterministic repair of a previously valid v1 layout. Preserve density,
/// obstacles, directions and offer stream. Break only newly eligible groups;
/// never pre-score or silently substitute another seed.
List<List<Piece?>> _hybridInitialCells(
  WomboCoreState board,
  WomboRulesetConfig config,
) {
  final cells = _copyCells(board.cells);
  final blocked = {for (final cell in board.blocked) (cell.row, cell.column)};

  bool isNewGroupAt(int row, int column) =>
      scanWomboGroups(cells, config: config).groups.any(
        (group) =>
            group.cells.any((cell) => cell.row == row && cell.column == column),
      );

  while (true) {
    final scan = scanWomboGroups(cells, config: config);
    if (!scan.foundGroup) return cells;
    final group = scan.groups.first;
    var repaired = false;
    for (final cell in group.cells) {
      final original = cells[cell.row][cell.column]!;
      for (final shape in Shape.values) {
        if (shape == original.shape) continue;
        cells[cell.row][cell.column] = Piece(
          shape: shape,
          direction: original.direction,
        );
        if (!isNewGroupAt(cell.row, cell.column)) {
          repaired = true;
          break;
        }
      }
      if (repaired) break;
      cells[cell.row][cell.column] = original;
      // Preserve the exact shape if recoloring cannot safely break the group.
      cells[cell.row][cell.column] = null;
      for (var row = 0; row < cells.length && !repaired; row++) {
        for (var column = 0; column < cells.length; column++) {
          if ((row == cell.row && column == cell.column) ||
              blocked.contains((row, column)) ||
              cells[row][column] != null) {
            continue;
          }
          cells[row][column] = original;
          if (!isNewGroupAt(row, column)) {
            repaired = true;
            break;
          }
          cells[row][column] = null;
        }
      }
      if (repaired) break;
      cells[cell.row][cell.column] = original;
    }
    if (!repaired) throw StateError('hybrid Wombo layout repair failed');
  }
}

WomboCelestialState startWomboCelestialPlay(
  int seed, {
  WomboGeneratorProfile profile = WomboPlayableCandidate.defaultProfile,
}) {
  final base = startWomboPlay(seed, profile: profile);
  final config = WomboPlayableCandidate.hybridRulesetFor(profile);
  final board = WomboCoreState(
    cells: _hybridInitialCells(base.board, config),
    blocked: base.board.blocked,
    offers: base.board.offers,
    futurePieces: base.board.futurePieces,
    turnsUsed: 0,
    score: 0,
    status: GameStatus.inProgress,
    moveLimit: base.board.moveLimit,
    config: config,
  );
  if (!_womboHasLegalPlacement(board)) {
    throw StateError('hybrid Wombo layout has no legal placement');
  }
  return WomboCelestialState(
    play: WomboPlayState(
      seed: seed,
      profile: profile,
      board: board,
      bonusMovesGranted: 0,
      bestWaveCount: 0,
    ),
    queue: [
      for (var index = 0; index < kCelestialQueueDepth; index++)
        generateCelestialFlowRow(
          seed: seed,
          rowIndex: index,
          boardSize: board.boardSize,
        ),
    ],
    nextRowIndex: kCelestialQueueDepth,
  );
}

/// Shared-pattern candidate; explicit identity and generator, no wire activation.
WomboCelestialState startSharedPatternWomboCelestialPlay(
  int seed, {
  WomboGeneratorProfile profile = WomboPlayableCandidate.uatProfile,
}) {
  final generated = generateSharedPatternWomboChallenge(seed, profile: profile);
  return _startGeneratedSharedWombo(seed, profile, generated);
}

/// Explicitly pinned final geometry and obstacle-free generator.
WomboCelestialState startFinalPatternWomboCelestialPlay(
  int seed, {
  bool extendedBonus = false,
}) => _startGeneratedSharedWombo(
  seed,
  WomboPlayableCandidate.finalProfile,
  generateFinalPatternWomboChallenge(seed, extendedBonus: extendedBonus),
);

/// New Wombo epoch: keep the exact v5 start, switch only offer refilling.
WomboCelestialState startRefillWomboCelestialPlay(int seed) {
  final previous = startFinalPatternWomboCelestialPlay(
    seed,
    extendedBonus: true,
  );
  final board = previous.play.board;
  return WomboCelestialState(
    play: WomboPlayState(
      seed: seed,
      profile: previous.play.profile,
      board: WomboCoreState(
        cells: board.cells,
        blocked: board.blocked,
        offers: board.offers,
        futurePieces: board.futurePieces,
        turnsUsed: board.turnsUsed,
        score: board.score,
        status: board.status,
        moveLimit: board.moveLimit,
        config: WomboPlayableCandidate.finalRuleset(refillOffers: true),
      ),
      bonusMovesGranted: previous.play.bonusMovesGranted,
      bestWaveCount: previous.play.bestWaveCount,
    ),
    queue: previous.queue,
    nextRowIndex: previous.nextRowIndex,
  );
}

WomboCoreState _refillWomboBeforeMove(WomboCelestialState state) {
  final board = state.play.board;
  if (!board.config.usesRefillOffers || board.status == GameStatus.ended) {
    return board;
  }
  if (board.turnsUsed < 0 ||
      board.turnsUsed > 9007199254740991 ||
      board.offers.any(
        (slot) => !slot.isSelectable || slot.pieceOrNull == null,
      )) {
    throw StateError('invalid_wombo_refill_state');
  }
  const count = WomboPlayableCandidate.futurePieceCount;
  final remainder = board.turnsUsed % count;
  final expected = board.turnsUsed == 0
      ? count
      : remainder == 0
      ? 0
      : count - remainder;
  if (board.futurePieces.length != expected) {
    throw StateError('invalid_wombo_refill_cursor');
  }
  if (expected != 0) return board;
  return WomboCoreState(
    cells: board.cells,
    blocked: board.blocked,
    offers: board.offers,
    futurePieces: womboRefillBatch(state.play.seed, board.turnsUsed ~/ count),
    turnsUsed: board.turnsUsed,
    score: board.score,
    status: board.status,
    moveLimit: board.moveLimit,
    config: board.config,
  );
}

WomboCelestialState _startGeneratedSharedWombo(
  int seed,
  WomboGeneratorProfile profile,
  WomboGenerationResult generated,
) {
  if (generated is! WomboGenerated) {
    throw StateError('shared Wombo generation failed: $generated');
  }
  final board = generated.challenge.state;
  if (scanWomboGroups(board.cells, config: board.config).foundGroup ||
      !_womboHasLegalPlacement(board)) {
    throw StateError('invalid shared Wombo start');
  }
  return WomboCelestialState(
    play: WomboPlayState(
      seed: seed,
      profile: profile,
      board: board,
      bonusMovesGranted: 0,
      bestWaveCount: 0,
    ),
    queue: [
      for (var index = 0; index < kCelestialQueueDepth; index++)
        generateCelestialFlowRow(
          seed: seed,
          rowIndex: index,
          boardSize: board.boardSize,
        ),
    ],
    nextRowIndex: kCelestialQueueDepth,
  );
}

/// One complete player placement + cascades + group-driven row entry.
/// Every row enters from above and moves obstacles with the board; a seam
/// explosion may earn more rows. Never awards XP or mutates the input.
WomboCelestialMove applyWomboCelestialMove(
  WomboCelestialState state,
  Move move,
) {
  final original = state.play.board;
  final config = original.config;
  WomboCelestialMove unsafe(WomboMoveSafety reason) => WomboCelestialMove(
    result: WomboPlayMoveUnsafe(
      WomboMoveUnsafe(reason: reason, state: original),
    ),
    state: state,
  );
  final WomboCoreState prepared;
  try {
    prepared = _refillWomboBeforeMove(state);
  } on StateError {
    return unsafe(WomboMoveSafety.resolutionCorrupt);
  } on ArgumentError {
    return unsafe(WomboMoveSafety.resolutionCorrupt);
  }
  final base = applyWomboCoreMove(prepared, move);
  final WomboMoveApplied applied;
  switch (base) {
    case WomboMoveRejected():
      return WomboCelestialMove(
        result: WomboPlayMoveRejected(base),
        state: state,
      );
    case WomboMoveUnsafe():
      return WomboCelestialMove(
        result: WomboPlayMoveUnsafe(base),
        state: state,
      );
    case final WomboMoveApplied result:
      applied = result;
  }
  try {
    final after = applied.finalState;
    final size = after.boardSize;
    var blocked = after.blocked;
    var cells = after.cells;
    var queue = state.queue;
    var nextRowIndex = state.nextRowIndex;
    var pending = applied.waves.fold<int>(
      0,
      (sum, wave) => sum + wave.matchedGroups.length,
    );
    var scoreDelta = applied.scoreDelta;
    final waves = [...applied.waves];
    final flowSteps = <CelestialFlowStep<CelestialCell>>[];
    final seamWaves = <CelestialSeamWave>[];

    List<CelestialCell> wrapRow(List<Piece?> row) => [
      for (final piece in row) CelestialCell(piece: piece),
    ];

    while (pending > 0) {
      if (flowSteps.length >= kCelestialMaxRowsPerTurn ||
          flowSteps.length + pending > kCelestialMaxRowsPerTurn) {
        return unsafe(WomboMoveSafety.waveBoundExceeded);
      }
      pending--;
      final blockedKeys = {for (final cell in blocked) (cell.row, cell.column)};
      final transported = advanceCelestialFlow(
        state: CelestialFlowState<CelestialCell>(
          board: [
            for (var row = 0; row < size; row++)
              [
                for (var column = 0; column < size; column++)
                  CelestialCell(
                    piece: cells[row][column],
                    blocked: blockedKeys.contains((row, column)),
                  ),
              ],
          ],
          queue: queue.map(wrapRow).toList(),
          nextRowIndex: nextRowIndex,
        ),
        comboCount: 1,
        rowSource: (index) => wrapRow(
          generateCelestialFlowRow(
            seed: state.play.seed,
            rowIndex: index,
            boardSize: size,
          ),
        ),
      );
      flowSteps.add(transported.steps.single);
      final transportedBoard = transported.state.board;
      blocked = [
        for (var row = 0; row < size; row++)
          for (var column = 0; column < size; column++)
            if (transportedBoard[row][column].blocked)
              Coordinate(row: row, column: column),
      ];
      cells = [
        for (final row in transportedBoard)
          [for (final cell in row) cell.piece],
      ];
      queue = [
        for (final row in transported.state.queue)
          [for (final cell in row) cell.piece],
      ];
      nextRowIndex = transported.state.nextRowIndex;

      // Board-only resolution uses the exact same hybrid matching and shift.
      final seam = resolveWomboBoard(
        cells: cells,
        blocked: blocked,
        config: config,
      );
      for (final local in seam.waves) {
        if (waves.length >= kCelestialMaxWavesPerTurn) {
          return unsafe(WomboMoveSafety.waveBoundExceeded);
        }
        final waveNumber = waves.length + 1;
        final delta = womboWaveScore(
          groups: local.matchedGroups,
          waveIndex: waveNumber,
          config: config,
        );
        var overflow = false;
        scoreDelta = checkedNonNegAdd(
          scoreDelta,
          delta,
          onOverflow: () => overflow = true,
        );
        if (overflow) return unsafe(WomboMoveSafety.scoreOverflow);
        final wave = WomboWaveEvent(
          waveIndex: waveNumber,
          matchedGroups: local.matchedGroups,
          clearedCells: local.clearedCells,
          movedPieces: local.movedPieces,
          scoreDelta: delta,
          boardAfterClear: local.boardAfterClear,
          boardAfterShift: local.boardAfterShift,
        );
        waves.add(wave);
        seamWaves.add(
          CelestialSeamWave(
            MatchClearResult(
              before: cells,
              cleared: wave.clearedCells,
              cells: wave.boardAfterClear,
              matchGroupCount: wave.matchedGroups.length,
            ),
            ShiftResult(
              before: wave.boardAfterClear,
              cells: wave.boardAfterShift,
              moved: wave.movedPieces,
            ),
            _womboFlowReward(wave),
            flowSteps.length,
          ),
        );
        pending += wave.matchedGroups.length;
        cells = wave.boardAfterShift;
      }
      cells = seam.finalState.cells;
    }

    if (scanWomboGroups(cells, config: config).foundGroup) {
      return unsafe(WomboMoveSafety.invalidFinalState);
    }
    var overflow = false;
    final score = checkedNonNegAdd(
      original.score,
      scoreDelta,
      onOverflow: () => overflow = true,
    );
    if (overflow) return unsafe(WomboMoveSafety.scoreOverflow);
    final bonus = WomboPlayableCandidate.bonusMovesForWaves(
      waves.length,
      config,
    );
    final nextLimit = original.moveLimit! + bonus;
    WomboCoreState boardFor(GameStatus status) => WomboCoreState(
      cells: cells,
      blocked: blocked,
      offers: after.offers,
      futurePieces: after.futurePieces,
      turnsUsed: after.turnsUsed,
      score: score,
      status: status,
      moveLimit: nextLimit,
      config: config,
    );
    final probe = boardFor(GameStatus.inProgress);
    final finalBoard =
        after.turnsUsed >= nextLimit || !_womboHasLegalPlacement(probe)
        ? boardFor(GameStatus.ended)
        : probe;
    final play = WomboPlayState(
      seed: state.play.seed,
      profile: state.play.profile,
      board: finalBoard,
      bonusMovesGranted: state.play.bonusMovesGranted + bonus,
      bestWaveCount: math.max(state.play.bestWaveCount, waves.length),
    );
    final outcome = WomboPlayMoveApplied(
      play: play,
      core: WomboMoveApplied(
        landing: applied.landing,
        turnsUsed: applied.turnsUsed,
        scoreDelta: scoreDelta,
        waveCount: waves.length,
        waves: waves,
        finalState: finalBoard,
      ),
      bonusMovesAwarded: bonus,
      comboLevel: WomboPlayableCandidate.comboLevel(waves.length),
    );
    return WomboCelestialMove(
      result: outcome,
      state: WomboCelestialState(
        play: play,
        queue: queue,
        nextRowIndex: nextRowIndex,
      ),
      beforeFlow: MoveApplied(
        landing: applied.landing,
        turnsUsed: applied.turnsUsed,
        scoreDelta: applied.scoreDelta,
        waves: [for (final wave in applied.waves) _womboFlowReward(wave)],
        finalState: womboPresentationBoard(after),
      ),
      flowSteps: flowSteps,
      seamWaves: seamWaves,
    );
  } on ValidationFailure {
    return unsafe(WomboMoveSafety.resolutionCorrupt);
  } on StateError {
    return unsafe(WomboMoveSafety.resolutionCorrupt);
  } on ArgumentError {
    return unsafe(WomboMoveSafety.resolutionCorrupt);
  }
}

WaveResult _womboFlowReward(WomboWaveEvent wave) => WaveResult(
  wave: wave.waveIndex,
  cleared: wave.clearedCells,
  scoreDelta: wave.scoreDelta,
  moved: wave.movedPieces,
  matchGroupCount: wave.matchedGroups.length,
);
