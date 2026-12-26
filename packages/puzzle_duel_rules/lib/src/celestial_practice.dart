part of '../puzzle_duel_rules.dart';

const kCelestialPracticeRules = 'core-001.v2.celestial-flow.candidate.v3';
const kCelestialPracticeGenerator =
    'gen-001.practice.celestial-flow.candidate.v3';
const kSharedPatternCelestialPracticeRules =
    'core-001.v2.celestial-flow.geometric.candidate.v1';
const kSharedPatternCelestialPracticeGenerator =
    'gen-001.practice.celestial-flow.geometric.candidate.v1';
const kFinalPatternCelestialPracticeRules =
    'core-001.v2.celestial-flow.geometric.candidate.v2';
const kFinalPatternCelestialPracticeGenerator =
    'gen-001.practice.celestial-flow.geometric.candidate.v2';
const kCelestialQueueDepth = 4;

/// Legacy profiles identify board geometry, not the candidate display label.
DifficultyProfile celestialPracticeDisplayDifficulty(
  DifficultyProfile profile,
) => switch (profile) {
  DifficultyProfile.easy => DifficultyProfile.hard,
  DifficultyProfile.medium => DifficultyProfile.medium,
  DifficultyProfile.hard => DifficultyProfile.easy,
};

/// The mapping is an involution: display difficulty -> legacy board profile.
DifficultyProfile celestialPracticeBoardProfile(DifficultyProfile difficulty) =>
    celestialPracticeDisplayDifficulty(difficulty);

int celestialPracticeMoveLimit(DifficultyProfile boardProfile) =>
    switch (boardProfile) {
      DifficultyProfile.easy => 15,
      DifficultyProfile.medium => 18,
      DifficultyProfile.hard => 21,
    };

/// Starting layout identity deliberately excludes the seed, offers and score.
String celestialPracticeInitialBoardFingerprint(GameState state) =>
    sha256HexOfUtf8(
      canonicalJsonV3({
        'cells': [
          for (final row in state.cells)
            [for (final piece in row) piece?.toJson()],
        ],
        'blocked': [for (final cell in state.blocked) cell.toJson()],
      }),
    );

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
    this.rulesId = kCelestialPracticeRules,
  }) : queue = _freezeCells(queue);

  final GameState board;
  final PracticeDynamicFunSupply supply;
  final int queueSeed;
  final List<List<Piece?>> queue;
  final int nextRowIndex;
  final String rulesId;
  bool get usesFinalPatterns =>
      rulesId == kFinalPatternCelestialPracticeRules;
  bool get usesSharedPatterns =>
      rulesId == kSharedPatternCelestialPracticeRules || usesFinalPatterns;

  Map<String, Object?> toJson() => {
    'rules': rulesId,
    'generator': usesFinalPatterns
        ? kFinalPatternCelestialPracticeGenerator
        : usesSharedPatterns
        ? kSharedPatternCelestialPracticeGenerator
        : kCelestialPracticeGenerator,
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
CelestialPracticeState startCelestialPractice(PracticeDynamicFunChallenge c) =>
    _startCelestialPracticeWithGeometry(c, sharedPattern: false);

/// Offline start with explicit candidate identity and geometry-aware supply.
CelestialPracticeState startSharedPatternCelestialPractice(
  PracticeDynamicFunChallenge c,
) => _startCelestialPracticeWithGeometry(c, sharedPattern: true);

CelestialPracticeState startFinalPatternCelestialPractice(
  PracticeDynamicFunChallenge c,
) => _startCelestialPracticeWithGeometry(
  c,
  sharedPattern: true,
  finalPattern: true,
);

CelestialPracticeState _startCelestialPracticeWithGeometry(
  PracticeDynamicFunChallenge c, {
  required bool sharedPattern,
  bool finalPattern = false,
}) {
  final expectedGenerator = finalPattern
      ? kFinalPatternPracticeSupplyGenerator
      : sharedPattern
      ? kSharedPatternPracticeSupplyGenerator
      : kPracticeDynamicFunGeneratorV1;
  if (c.state.rulesVersion != RulesVersion.core001V2 ||
      c.generatorVersion != expectedGenerator ||
      c.seed != c.supply.sessionSeed) {
    throw ArgumentError('expected a pinned Practice E challenge');
  }
  final initial = c.state;
  if (initial.boardSize != c.profile.boardSize ||
      initial.turnsUsed != 0 ||
      initial.status != GameStatus.inProgress) {
    throw ArgumentError('expected a fresh board matching its profile');
  }
  final limit = celestialPracticeMoveLimit(c.profile);
  // Preserve generated cells/offers/inventory; only the placeholder budget
  // changes. Adaptive fills still come from the existing supply director.
  final board = GameState._(
    rulesVersion: initial.rulesVersion,
    boardSize: initial.boardSize,
    moveLimit: limit,
    blocked: initial.blocked,
    cells: initial.cells,
    offers: initial.offers,
    futurePieces: [
      for (var i = 0; i < limit - 1; i++)
        Piece(shape: _shapes[i % 3], direction: _directions[i % 4]),
    ],
    turnsUsed: 0,
    score: initial.score,
    status: initial.status,
    terminalReason: null,
  );
  _requireResolvedFinal(
    board,
    sharedPattern: sharedPattern,
    finalPattern: finalPattern,
  );
  return CelestialPracticeState._(
    rulesId: finalPattern
        ? kFinalPatternCelestialPracticeRules
        : sharedPattern
        ? kSharedPatternCelestialPracticeRules
        : kCelestialPracticeRules,
    board: board,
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

/// Tutorial / fixture entry: pin an already legal board onto the same
/// celestial envelope used by Practice. Does not change match, score, or
/// flow rules. Production Practice continues to use [startCelestialPractice].
CelestialPracticeState startPinnedCelestialPractice({
  required GameState board,
  required PracticeDynamicFunSupply supply,
  required int queueSeed,
}) => _startPinnedCelestialPractice(
  board: board,
  supply: supply,
  queueSeed: queueSeed,
  sharedPattern: false,
);

/// Explicitly pin the real tutorial to the new Practice geometry.
CelestialPracticeState startSharedPatternPinnedCelestialPractice({
  required GameState board,
  required PracticeDynamicFunSupply supply,
  required int queueSeed,
}) => _startPinnedCelestialPractice(
  board: board,
  supply: supply,
  queueSeed: queueSeed,
  sharedPattern: true,
);

/// Tutorial fixture entry for the final obstacle-free epoch.
CelestialPracticeState startFinalPatternPinnedCelestialPractice({
  required GameState board,
  required PracticeDynamicFunSupply supply,
  required int queueSeed,
}) => _startPinnedCelestialPractice(
  board: board,
  supply: supply,
  queueSeed: queueSeed,
  sharedPattern: true,
  finalPattern: true,
);

CelestialPracticeState _startPinnedCelestialPractice({
  required GameState board,
  required PracticeDynamicFunSupply supply,
  required int queueSeed,
  required bool sharedPattern,
  bool finalPattern = false,
}) {
  if (board.rulesVersion != RulesVersion.core001V2 ||
      board.turnsUsed != 0 ||
      board.status != GameStatus.inProgress ||
      supply.sessionSeed != queueSeed) {
    throw ArgumentError('expected a fresh pinned celestial tutorial board');
  }
  _requireResolvedFinal(
    board,
    sharedPattern: sharedPattern,
    finalPattern: finalPattern,
  );
  return CelestialPracticeState._(
    rulesId: finalPattern
        ? kFinalPatternCelestialPracticeRules
        : sharedPattern
        ? kSharedPatternCelestialPracticeRules
        : kCelestialPracticeRules,
    board: board,
    supply: supply,
    queueSeed: queueSeed,
    queue: [
      for (var i = 0; i < kCelestialQueueDepth; i++)
        generateCelestialFlowRow(
          seed: queueSeed,
          rowIndex: i,
          boardSize: board.boardSize,
        ),
    ],
    nextRowIndex: kCelestialQueueDepth,
  );
}

/// Scored recursive wave after a specific FIFO row entry.
final class CelestialSeamWave {
  const CelestialSeamWave(this.match, this.shift, this.reward, this.rowNumber);
  final MatchClearResult match;
  final ShiftResult shift;
  final WaveResult reward;
  final int rowNumber;
}

/// Shared renderer contract. Contains no generator/supply authority.
abstract interface class CelestialFlowPresentation {
  MoveApplied? get beforeFlow;
  List<CelestialFlowStep<CelestialCell>> get flowSteps;
  List<CelestialSeamWave> get seamWaves;
  GameState get finalBoard;
}

final class CelestialPracticeMove implements CelestialFlowPresentation {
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
  @override
  GameState get finalBoard => state.board;

  /// Original player cascade result for the existing presentation pipeline.
  @override
  final MoveApplied? beforeFlow;
  @override
  final List<CelestialFlowStep<CelestialCell>> flowSteps;
  @override
  final List<CelestialSeamWave> seamWaves;
}

/// Complete candidate turn, with no mutation of the input envelope.
/// Not connected to GameSession, storage or ranked gameplay.
CelestialPracticeMove applyCelestialPracticeMove(
  CelestialPracticeState state,
  Move move,
) {
  final original = state.board;
  final sharedPattern = state.usesSharedPatterns;
  final finalPattern = state.usesFinalPatterns;
  final base = finalPattern
      ? applyFinalPatternProbeMove(original, move)
      : sharedPattern
      ? applySharedPatternProbeMove(original, move)
      : applyMove(original, move);
  if (base is! MoveApplied) {
    return CelestialPracticeMove(result: base, state: state);
  }

  CelestialPracticeMove unsafe([
    MoveSafety reason = MoveSafety.invalidFinalState,
  ]) => CelestialPracticeMove(
    result: MoveUnsafe(reason: reason, state: original),
    state: state,
  );

  try {
    final after = base.finalState;
    final size = after.boardSize;
    var blocked = after.blocked;
    var cells = after.cells;
    var queue = state.queue;
    var nextRowIndex = state.nextRowIndex;
    var pending = base.comboCount;
    var scoreDelta = base.scoreDelta;
    final waves = [...base.waves];
    final flowSteps = <CelestialFlowStep<CelestialCell>>[];
    final seamWaves = <CelestialSeamWave>[];
    List<CelestialCell> wrapRow(List<Piece?> row) => [
      for (final piece in row) CelestialCell(piece: piece),
    ];
    while (pending > 0) {
      if (flowSteps.length >= kCelestialMaxRowsPerTurn ||
          flowSteps.length + pending > kCelestialMaxRowsPerTurn) {
        return unsafe(MoveSafety.cascadeBoundExceeded);
      }
      pending--;
      final blockedKeys = {for (final cell in blocked) (cell.row, cell.column)};
      final transported = advanceCelestialFlow(
        state: CelestialFlowState<CelestialCell>(
          board: [
            for (var r = 0; r < size; r++)
              [
                for (var c = 0; c < size; c++)
                  CelestialCell(
                    piece: cells[r][c],
                    blocked: blockedKeys.contains((r, c)),
                  ),
              ],
          ],
          queue: queue.map(wrapRow).toList(),
          nextRowIndex: nextRowIndex,
        ),
        comboCount: 1,
        rowSource: (index) => wrapRow(
          generateCelestialFlowRow(
            seed: state.queueSeed,
            rowIndex: index,
            boardSize: size,
          ),
        ),
      );
      flowSteps.add(transported.steps.single);
      final transportedBoard = transported.state.board;
      blocked = [
        for (var r = 0; r < size; r++)
          for (var c = 0; c < size; c++)
            if (transportedBoard[r][c].blocked) Coordinate(row: r, column: c),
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
      final maxSeamWaves = _occupiedCount(cells) ~/ 3;
      var localWaves = 0;
      while (true) {
        final match = finalPattern
            ? clearSharedPatternMatchesV2(cells)
            : sharedPattern
            ? clearSharedPatternMatches(cells)
            : clearMatches(cells);
        if (!match.foundMatch) break;
        if (waves.length >= kCelestialMaxWavesPerTurn ||
            localWaves >= maxSeamWaves ||
            match.uniqueClearedCount < 3 ||
            match.matchGroupCount < 1) {
          return unsafe(MoveSafety.cascadeBoundExceeded);
        }
        final beforeCount = _occupiedCount(cells);
        final shift = applyShift(match.cells, blocked: blocked);
        if (_occupiedCount(shift.cells) !=
            beforeCount - match.uniqueClearedCount) {
          return unsafe();
        }
        final waveNumber = waves.length + 1;
        final delta = match.uniqueClearedCount * 100 * waveNumber;
        final reward = WaveResult(
          wave: waveNumber,
          cleared: match.cleared,
          scoreDelta: delta,
          moved: shift.moved,
          matchGroupCount: match.matchGroupCount,
        );
        waves.add(reward);
        seamWaves.add(
          CelestialSeamWave(match, shift, reward, flowSteps.length),
        );
        scoreDelta += delta;
        pending += match.matchGroupCount;
        localWaves++;
        cells = shift.cells;
      }
    }

    // Practice E uses v2: exhausted move budget or no playable cells.
    final status =
        after.turnsUsed >= after.moveLimit ||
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
      score: original.score + scoreDelta,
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
        sharedPattern: sharedPattern,
        finalPattern: finalPattern,
      );
      offers[move.offerIndex] = OfferLive(selection.piece);
      supply = selection.nextSupply;
    }
    final finalBoard = build(offers);
    _requireResolvedFinal(
      finalBoard,
      sharedPattern: sharedPattern,
      finalPattern: finalPattern,
    );
    final next = CelestialPracticeState._(
      rulesId: state.rulesId,
      board: finalBoard,
      supply: supply,
      queueSeed: state.queueSeed,
      queue: queue,
      nextRowIndex: nextRowIndex,
    );
    return CelestialPracticeMove(
      result: MoveApplied(
        landing: base.landing,
        turnsUsed: base.turnsUsed,
        scoreDelta: scoreDelta,
        waves: waves,
        finalState: finalBoard,
      ),
      state: next,
      beforeFlow: base,
      flowSteps: flowSteps,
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
