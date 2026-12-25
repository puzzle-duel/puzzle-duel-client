part of '../puzzle_duel_rules.dart';

/// Wombo Combo mode identity. Isolated from Tournament and Practice profiles.
const String kWomboComboRules = 'core-001.v2';
const String kWomboComboGenerator = 'gen-001.wombo-combo.v1';
const String kWomboComboBalance = 'wombo.combo.balance.v1';

/// Existing Celestial reward-combo thresholds. Do not invent new tiers.
const int kWomboComboEfsane = 4;
const int kWomboComboInanilmaz = 5;
const int kWomboComboDurdurulamaz = 6;

const int kWomboComboBoardSize = 8;
const int kWomboComboBaseMoveLimit = 18;
const int kWomboComboObstacleCount = 5;
const int kWomboComboOccupiedCount = 40;
const int kWomboComboMaxExtraMoves = 6;

/// Tournament official-series XP is 100. Wombo awards 20% with integer math.
const int kWomboComboXpPercent = 20;
const int kWomboComboTournamentXp = 100;

int womboComboXpAward({int tournamentXp = kWomboComboTournamentXp}) {
  return (tournamentXp * kWomboComboXpPercent) ~/ 100;
}

final class WomboComboReward {
  const WomboComboReward({
    required this.tier,
    required this.extraMoves,
    required this.labelTr,
  });

  final int tier;
  final int extraMoves;
  final String labelTr;
}

const List<WomboComboReward> kWomboComboRewards = [
  WomboComboReward(tier: kWomboComboEfsane, extraMoves: 1, labelTr: 'EFSANE'),
  WomboComboReward(
    tier: kWomboComboInanilmaz,
    extraMoves: 2,
    labelTr: 'İNANILMAZ',
  ),
  WomboComboReward(
    tier: kWomboComboDurdurulamaz,
    extraMoves: 3,
    labelTr: 'DURDURULAMAZ',
  ),
];

/// Session-scoped extra-move ledger. Rewards never carry across sessions.
final class WomboComboRewardLedger {
  WomboComboRewardLedger({Set<int>? claimedTiers, this.extraMovesGranted = 0})
    : claimedTiers = {...?claimedTiers};

  final Set<int> claimedTiers;
  int extraMovesGranted;

  List<WomboComboReward> grantForMoveCombo(int comboCount) {
    final granted = <WomboComboReward>[];
    for (final reward in kWomboComboRewards) {
      if (comboCount >= reward.tier && claimedTiers.add(reward.tier)) {
        extraMovesGranted += reward.extraMoves;
        granted.add(reward);
      }
    }
    return granted;
  }
}

final class WomboComboPlayState {
  WomboComboPlayState({required this.celestial, required this.ledger});

  final CelestialPracticeState celestial;
  final WomboComboRewardLedger ledger;

  GameState get board => celestial.board;
}

final class WomboComboChallenge {
  WomboComboChallenge({
    required this.seed,
    required this.play,
    required this.supply,
  });

  final int seed;
  final WomboComboPlayState play;
  final List<Piece> supply;

  GameState get state => play.board;
}

final class WomboComboGenerationFailure {
  const WomboComboGenerationFailure(this.code);
  final ChallengeGenerationError code;
}

sealed class WomboComboGenerationResult {
  const WomboComboGenerationResult();
}

final class WomboComboGenerated extends WomboComboGenerationResult {
  const WomboComboGenerated(this.challenge);
  final WomboComboChallenge challenge;
}

final class WomboComboGenerationFailed extends WomboComboGenerationResult {
  const WomboComboGenerationFailed(this.failure);
  final WomboComboGenerationFailure failure;
}

List<Piece> _womboPlaceholderFuture(int moveLimit, int turnsUsed) {
  final remaining = moveLimit - turnsUsed - 1;
  if (remaining <= 0) return const [];
  return [
    for (var i = 0; i < remaining; i++)
      Piece(shape: _shapes[i % 3], direction: _directions[i % 4]),
  ];
}

CelestialPracticeState pinWomboCelestialPractice({
  required GameState board,
  required int seed,
}) {
  final pinnedBoard = GameState._(
    rulesVersion: board.rulesVersion,
    boardSize: board.boardSize,
    moveLimit: board.moveLimit,
    blocked: board.blocked,
    cells: board.cells,
    offers: board.offers,
    futurePieces: _womboPlaceholderFuture(board.moveLimit, board.turnsUsed),
    turnsUsed: board.turnsUsed,
    score: board.score,
    status: board.status,
    terminalReason: board.terminalReason,
  );
  final supply = PracticeDynamicFunSupply(
    sessionSeed: seed,
    cycleIndex: 0,
    remainingPool: buildDynamicFunPermutationPool(
      sessionSeed: seed,
      cycleIndex: 0,
    ),
    recentShapes: const [],
    generatedCount: 0,
  );
  return startPinnedCelestialPractice(
    board: pinnedBoard,
    supply: supply,
    queueSeed: seed,
  );
}

/// Deterministic 8×8 board using the accepted gen-001 PCG32 draw order.
/// Tournament/Practice generators stay unchanged.
WomboComboGenerationResult generateWomboComboChallenge(
  int seed, {
  int maxAttempts = defaultMaxGenerationAttempts,
}) {
  if (seed < 0 || seed > 4294967295 || maxAttempts < 1) {
    return const WomboComboGenerationFailed(
      WomboComboGenerationFailure(ChallengeGenerationError.invalidConfig),
    );
  }

  const boardSize = kWomboComboBoardSize;
  const obstacleCount = kWomboComboObstacleCount;
  const occupiedCount = kWomboComboOccupiedCount;
  const playLimit = kWomboComboBaseMoveLimit + kWomboComboMaxExtraMoves;

  final rng = Pcg32()..seed32(seed);
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    final board = _tryBuildBoard(
      rng: rng,
      boardSize: boardSize,
      obstacleCount: obstacleCount,
      occupiedCount: occupiedCount,
    );
    if (board == null) continue;

    final supply = <Piece>[
      for (var index = 0; index < playLimit + 2; index++) _drawPiece(rng),
    ];
    final offers = List<OfferSlot>.unmodifiable([
      for (final piece in supply.sublist(0, 3)) OfferLive(piece),
    ]);
    final state = GameState._(
      rulesVersion: RulesVersion.core001V2,
      boardSize: boardSize,
      moveLimit: kWomboComboBaseMoveLimit,
      blocked: board.blocked,
      cells: board.cells,
      offers: offers,
      futurePieces: _womboPlaceholderFuture(kWomboComboBaseMoveLimit, 0),
      turnsUsed: 0,
      score: 0,
      status: GameStatus.inProgress,
      terminalReason: null,
    );
    try {
      final parsed = parseInitialGameState(state.toJson());
      if (parsed != state) continue;
    } on ValidationFailure {
      continue;
    }
    if (_emptyPlayable(state.cells, state.blocked) < 1) continue;
    try {
      final celestial = pinWomboCelestialPractice(board: state, seed: seed);
      return WomboComboGenerated(
        WomboComboChallenge(
          seed: seed,
          play: WomboComboPlayState(
            celestial: celestial,
            ledger: WomboComboRewardLedger(),
          ),
          supply: supply,
        ),
      );
    } on ArgumentError {
      continue;
    }
  }
  return const WomboComboGenerationFailed(
    WomboComboGenerationFailure(ChallengeGenerationError.generationExhausted),
  );
}

final class WomboComboMoveResult {
  const WomboComboMoveResult({
    required this.result,
    required this.play,
    required this.granted,
    this.celestialMove,
  });

  final MoveResult result;
  final WomboComboPlayState play;
  final List<WomboComboReward> granted;
  final CelestialPracticeMove? celestialMove;
}

/// Applies the shared celestial Practice turn, then grants first-time extras.
WomboComboMoveResult applyWomboComboMove({
  required WomboComboPlayState play,
  required Move move,
}) {
  final celestialMove = applyCelestialPracticeMove(play.celestial, move);
  final applied = celestialMove.result;
  if (applied is! MoveApplied) {
    return WomboComboMoveResult(
      result: applied,
      play: play,
      granted: const [],
      celestialMove: celestialMove,
    );
  }

  final nextLedger = WomboComboRewardLedger(
    claimedTiers: play.ledger.claimedTiers,
    extraMovesGranted: play.ledger.extraMovesGranted,
  );
  final granted = nextLedger.grantForMoveCombo(applied.comboCount);
  var nextCelestial = celestialMove.state;
  if (granted.isNotEmpty) {
    final extra = granted.fold<int>(
      0,
      (sum, reward) => sum + reward.extraMoves,
    );
    nextCelestial = grantWomboComboExtraMoves(nextCelestial, extraMoves: extra);
  }
  final nextPlay = WomboComboPlayState(
    celestial: nextCelestial,
    ledger: nextLedger,
  );
  final grantedMove = CelestialPracticeMove(
    result: MoveApplied(
      landing: applied.landing,
      turnsUsed: applied.turnsUsed,
      scoreDelta: applied.scoreDelta,
      waves: applied.waves,
      finalState: nextCelestial.board,
    ),
    state: nextCelestial,
    beforeFlow: celestialMove.beforeFlow,
    flowSteps: celestialMove.flowSteps,
    seamWaves: celestialMove.seamWaves,
  );
  return WomboComboMoveResult(
    result: grantedMove.result,
    play: nextPlay,
    granted: granted,
    celestialMove: grantedMove,
  );
}

/// Increases the authoritative move budget and reopens a budget-only terminal.
CelestialPracticeState grantWomboComboExtraMoves(
  CelestialPracticeState state, {
  required int extraMoves,
}) {
  if (extraMoves <= 0) return state;
  final board = state.board;
  final nextLimit = board.moveLimit + extraMoves;
  var offers = [...board.offers];
  var supply = state.supply;
  final boardFull = _emptyPlayable(board.cells, board.blocked) == 0;
  final budgetExhausted = board.turnsUsed >= nextLimit;
  final ended = boardFull || budgetExhausted;

  GameState build(
    List<OfferSlot> slots,
    GameStatus status,
    List<Piece> future,
  ) {
    return GameState._(
      rulesVersion: board.rulesVersion,
      boardSize: board.boardSize,
      moveLimit: nextLimit,
      blocked: board.blocked,
      cells: board.cells,
      offers: slots,
      futurePieces: future,
      turnsUsed: board.turnsUsed,
      score: board.score,
      status: status,
      terminalReason: null,
    );
  }

  if (!ended) {
    for (var i = 0; i < offers.length; i++) {
      if (offers[i] is! OfferEmpty) continue;
      offers[i] = const OfferLive(
        Piece(shape: Shape.circle, direction: Direction.up),
      );
      final probe = build(
        offers,
        GameStatus.inProgress,
        _womboPlaceholderFuture(nextLimit, board.turnsUsed),
      );
      final selection = _selectDynamicFunPiece(
        settled: probe,
        fillOfferIndex: i,
        supply: supply,
        fp: _platformDfdMath,
      );
      offers[i] = OfferLive(selection.piece);
      supply = selection.nextSupply;
    }
  }

  final nextBoard = build(
    offers,
    ended ? GameStatus.ended : GameStatus.inProgress,
    ended && budgetExhausted
        ? const []
        : _womboPlaceholderFuture(nextLimit, board.turnsUsed),
  );
  _requireResolvedFinal(nextBoard);
  return CelestialPracticeState._(
    board: nextBoard,
    supply: supply,
    queueSeed: state.queueSeed,
    queue: state.queue,
    nextRowIndex: state.nextRowIndex,
  );
}

final class WomboComboReplayResult {
  const WomboComboReplayResult({
    required this.ok,
    required this.play,
    required this.score,
    this.error,
  });

  final bool ok;
  final WomboComboPlayState? play;
  final int score;
  final String? error;
}

WomboComboReplayResult replayWomboComboMoves({
  required int seed,
  required List<Move> moves,
}) {
  final generated = generateWomboComboChallenge(seed);
  if (generated is! WomboComboGenerated) {
    return WomboComboReplayResult(
      ok: false,
      play: null,
      score: 0,
      error: 'generation_failed',
    );
  }
  var play = generated.challenge.play;
  for (final move in moves) {
    if (play.board.status == GameStatus.ended) {
      return WomboComboReplayResult(
        ok: false,
        play: play,
        score: play.board.score,
        error: 'move_after_terminal',
      );
    }
    final applied = applyWomboComboMove(play: play, move: move);
    if (applied.result is! MoveApplied) {
      return WomboComboReplayResult(
        ok: false,
        play: play,
        score: play.board.score,
        error: 'illegal_move',
      );
    }
    play = applied.play;
  }
  return WomboComboReplayResult(ok: true, play: play, score: play.board.score);
}
