part of '../puzzle_duel_rules.dart';

const kCelestialPracticeRules = 'core-001.v2.celestial-flow.candidate.v1';
const kCelestialPracticeGenerator = 'gen-001.practice.celestial-flow.candidate.v1';
const kCelestialQueueDepth = 4;

/// Initial obstacles move with the row and expire when they exit.
final class CelestialCell {
  const CelestialCell({this.piece, this.blocked = false})
    : assert(!blocked || piece == null);

  final Piece? piece;
  final bool blocked;

  Map<String, Object?> toJson() => {
    'piece': piece?.toJson(),
    'blocked': blocked,
  };
}

/// Candidate-only envelope. Never serialize as a historical Practice record.
final class CelestialPracticeState {
  CelestialPracticeState._({
    required this.board,
    required this.supply,
    required this.queueSeed,
    required List<List<Piece?>> queue,
    required this.nextRowIndex,
  }) : queue = _freezeCells(queue);

  final GameState board;
  final PracticeDynamicFunSupply supply;
  final int queueSeed;
  final List<List<Piece?>> queue;
  final int nextRowIndex;

  Map<String, Object?> toJson() => {
    'rules': kCelestialPracticeRules,
    'generator': kCelestialPracticeGenerator,
    'board': board.toJson(),
    'supply': supply.toJson(),
    'queueSeed': queueSeed,
    'queue': [
      for (final row in queue) [for (final p in row) p?.toJson()],
    ],
    'nextRowIndex': nextRowIndex,
  };
}

/// Start an isolated candidate from an already generated Practice E challenge.
CelestialPracticeState startCelestialPractice(PracticeDynamicFunChallenge c) {
  if (c.state.rulesVersion != RulesVersion.core001V2 ||
      c.generatorVersion != kPracticeDynamicFunGeneratorV1 ||
      c.seed != c.supply.sessionSeed) {
    throw ArgumentError('expected a pinned Practice E challenge');
  }
  _requireResolvedFinal(c.state);
  return CelestialPracticeState._(
    board: c.state,
    supply: c.supply,
    queueSeed: c.seed,
    queue: [
      for (var i = 0; i < kCelestialQueueDepth; i++)
        generateCelestialFlowRow(
          seed: c.seed,
          rowIndex: i,
          boardSize: c.state.boardSize,
        ),
    ],
    nextRowIndex: kCelestialQueueDepth,
  );
}

/// Unscored environmental clear, distinct from the player's scored waves.
final class CelestialSeamWave {
  const CelestialSeamWave(this.match, this.shift);
  final MatchClearResult match;
  final ShiftResult shift;
}

final class CelestialPracticeMove {
  CelestialPracticeMove({
    required this.result,
    required this.state,
    this.beforeFlow,
    List<CelestialFlowStep<CelestialCell>> flowSteps = const [],
    List<CelestialSeamWave> seamWaves = const [],
  }) : flowSteps = List.unmodifiable(flowSteps),
       seamWaves = List.unmodifiable(seamWaves);

  final MoveResult result;
  final CelestialPracticeState state;
  /// Original player cascade result for the existing presentation pipeline.
  final MoveApplied? beforeFlow;
  final List<CelestialFlowStep<CelestialCell>> flowSteps;
  final List<CelestialSeamWave> seamWaves;
}

/// Complete candidate turn, with no mutation of the input envelope.
/// Not connected to GameSession, storage or ranked gameplay.
CelestialPracticeMove applyCelestialPracticeMove(
  CelestialPracticeState state,
  Move move,
) {
  final original = state.board;
  final base = applyMove(original, move);
  if (base is! MoveApplied) {
    return CelestialPracticeMove(result: base, state: state);
  }

  CelestialPracticeMove unsafe() => CelestialPracticeMove(
    result: MoveUnsafe(reason: MoveSafety.invalidFinalState, state: original),
    state: state,
  );

  try {
    final after = base.finalState;
    final size = after.boardSize;
    final blockedKeys = {
      for (final cell in after.blocked) (cell.row, cell.column),
    };
    List<CelestialCell> wrapRow(List<Piece?> row) => [
      for (final piece in row) CelestialCell(piece: piece),
    ];
    final transported = advanceCelestialFlow(
      state: CelestialFlowState<CelestialCell>(
        board: [
          for (var r = 0; r < size; r++)
            [
              for (var c = 0; c < size; c++)
                CelestialCell(
                  piece: after.cells[r][c],
                  blocked: blockedKeys.contains((r, c)),
                ),
            ],
        ],
        queue: state.queue.map(wrapRow).toList(),
        nextRowIndex: state.nextRowIndex,
      ),
      comboCount: base.comboCount,
      rowSource: (index) => wrapRow(
        generateCelestialFlowRow(
          seed: state.queueSeed,
          rowIndex: index,
          boardSize: size,
        ),
      ),
    );

    final transportedBoard = transported.state.board;
    final blocked = [
      for (var r = 0; r < size; r++)
        for (var c = 0; c < size; c++)
          if (transportedBoard[r][c].blocked)
            Coordinate(row: r, column: c),
    ];
    var cells = [
      for (final row in transportedBoard) [for (final cell in row) cell.piece],
    ];
    final seamWaves = <CelestialSeamWave>[];
    final maxSeamWaves = _occupiedCount(cells) ~/ 3;
    while (true) {
      final match = clearMatches(cells);
      if (!match.foundMatch) break;
      if (seamWaves.length >= maxSeamWaves ||
          match.uniqueClearedCount < 3) {
        return unsafe();
      }
      final beforeCount = _occupiedCount(cells);
      final shift = applyShift(match.cells, blocked: blocked);
      if (_occupiedCount(shift.cells) !=
          beforeCount - match.uniqueClearedCount) {
        return unsafe();
      }
      seamWaves.add(CelestialSeamWave(match, shift));
      cells = shift.cells;
    }

    // Practice E uses v2: exhausted move budget or no playable cells.
    final status = after.turnsUsed >= after.moveLimit ||
            _emptyPlayable(cells, blocked) == 0
        ? GameStatus.ended
        : GameStatus.inProgress;
    GameState build(List<OfferSlot> offers) => GameState._(
      rulesVersion: after.rulesVersion,
      boardSize: size,
      moveLimit: after.moveLimit,
      blocked: blocked,
      cells: cells,
      offers: offers,
      futurePieces: after.futurePieces,
      turnsUsed: after.turnsUsed,
      score: after.score,
      status: status,
      terminalReason: null,
    );

    final offers = after.offers.toList();
    var supply = state.supply;
    if (offers[move.offerIndex] is OfferLive) {
      final selection = _selectDynamicFunPiece(
        settled: build(offers),
        fillOfferIndex: move.offerIndex,
        supply: supply,
        fp: _platformDfdMath,
      );
      offers[move.offerIndex] = OfferLive(selection.piece);
      supply = selection.nextSupply;
    }
    final finalBoard = build(offers);
    _requireResolvedFinal(finalBoard);
    final next = CelestialPracticeState._(
      board: finalBoard,
      supply: supply,
      queueSeed: state.queueSeed,
      queue: [
        for (final row in transported.state.queue)
          [for (final cell in row) cell.piece],
      ],
      nextRowIndex: transported.state.nextRowIndex,
    );
    return CelestialPracticeMove(
      result: MoveApplied(
        landing: base.landing,
        turnsUsed: base.turnsUsed,
        scoreDelta: base.scoreDelta,
        waves: base.waves,
        finalState: finalBoard,
      ),
      state: next,
      beforeFlow: base,
      flowSteps: transported.steps,
      seamWaves: seamWaves,
    );
  } on ValidationFailure {
    return unsafe();
  } on StateError {
    return unsafe();
  } on ArgumentError {
    return unsafe();
  }
}
