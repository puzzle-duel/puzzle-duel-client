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
  WomboComboPlayState({
    required this.board,
    required List<Piece> reserve,
    required this.ledger,
  }) : reserve = List<Piece>.unmodifiable(reserve);

  final GameState board;
  final List<Piece> reserve;
  final WomboComboRewardLedger ledger;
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
    // Visible budget is 18. Reserve holds supply for the six possible extras.
    final future = List<Piece>.unmodifiable(
      supply.sublist(3, kWomboComboBaseMoveLimit + 2),
    );
    final reserve = List<Piece>.unmodifiable(
      supply.sublist(kWomboComboBaseMoveLimit + 2),
    );
    final state = GameState._(
      rulesVersion: RulesVersion.core001V2,
      boardSize: boardSize,
      moveLimit: kWomboComboBaseMoveLimit,
      blocked: board.blocked,
      cells: board.cells,
      offers: offers,
      futurePieces: future,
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
    return WomboComboGenerated(
      WomboComboChallenge(
        seed: seed,
        play: WomboComboPlayState(
          board: state,
          reserve: reserve,
          ledger: WomboComboRewardLedger(),
        ),
        supply: supply,
      ),
    );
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
  });

  final MoveResult result;
  final WomboComboPlayState play;
  final List<WomboComboReward> granted;
}

/// Applies a CORE-001 move, then grants first-time combo extra moves.
WomboComboMoveResult applyWomboComboMove({
  required WomboComboPlayState play,
  required Move move,
}) {
  final applied = applyMove(play.board, move);
  if (applied is! MoveApplied) {
    return WomboComboMoveResult(result: applied, play: play, granted: const []);
  }

  final nextLedger = WomboComboRewardLedger(
    claimedTiers: play.ledger.claimedTiers,
    extraMovesGranted: play.ledger.extraMovesGranted,
  );
  final granted = nextLedger.grantForMoveCombo(applied.comboCount);
  var nextBoard = applied.finalState;
  var reserve = [...play.reserve];
  if (granted.isNotEmpty) {
    final extra = granted.fold<int>(
      0,
      (sum, reward) => sum + reward.extraMoves,
    );
    final grantedPlay = grantWomboComboExtraMoves(
      nextBoard,
      extraMoves: extra,
      reserve: reserve,
    );
    nextBoard = grantedPlay.board;
    reserve = [...grantedPlay.reserve];
  }
  return WomboComboMoveResult(
    result: MoveApplied(
      landing: applied.landing,
      turnsUsed: applied.turnsUsed,
      scoreDelta: applied.scoreDelta,
      waves: applied.waves,
      finalState: nextBoard,
    ),
    play: WomboComboPlayState(
      board: nextBoard,
      reserve: reserve,
      ledger: nextLedger,
    ),
    granted: granted,
  );
}

final class _GrantedBoard {
  const _GrantedBoard({required this.board, required this.reserve});
  final GameState board;
  final List<Piece> reserve;
}

/// Increases the authoritative move budget and reopens a budget-only terminal.
_GrantedBoard grantWomboComboExtraMoves(
  GameState state, {
  required int extraMoves,
  required List<Piece> reserve,
}) {
  if (extraMoves <= 0) {
    return _GrantedBoard(board: state, reserve: reserve);
  }
  final nextLimit = state.moveLimit + extraMoves;
  var offers = [...state.offers];
  var future = [...state.futurePieces];
  final remainingReserve = [...reserve];

  void takeReserve() {
    if (remainingReserve.isEmpty) return;
    future.add(remainingReserve.removeAt(0));
  }

  for (var i = 0; i < extraMoves; i++) {
    takeReserve();
  }
  for (var i = 0; i < offers.length; i++) {
    if (offers[i] is OfferEmpty) {
      if (future.isEmpty) takeReserve();
      if (future.isNotEmpty) {
        offers[i] = OfferLive(future.removeAt(0));
      }
    }
  }

  final boardFull = _emptyPlayable(state.cells, state.blocked) == 0;
  final budgetExhausted = state.turnsUsed >= nextLimit;
  final status = boardFull || budgetExhausted
      ? GameStatus.ended
      : GameStatus.inProgress;
  if (status == GameStatus.inProgress &&
      offers.any((slot) => slot is OfferEmpty)) {
    return _GrantedBoard(board: state, reserve: reserve);
  }
  if (status == GameStatus.ended && state.turnsUsed >= nextLimit) {
    // Keep a legal v2 budget terminal if the grant still cannot continue.
    return _GrantedBoard(
      board: GameState._(
        rulesVersion: state.rulesVersion,
        boardSize: state.boardSize,
        moveLimit: nextLimit,
        blocked: state.blocked,
        cells: state.cells,
        offers: offers,
        futurePieces: const [],
        turnsUsed: state.turnsUsed,
        score: state.score,
        status: GameStatus.ended,
        terminalReason: null,
      ),
      reserve: remainingReserve,
    );
  }
  return _GrantedBoard(
    board: GameState._(
      rulesVersion: state.rulesVersion,
      boardSize: state.boardSize,
      moveLimit: nextLimit,
      blocked: state.blocked,
      cells: state.cells,
      offers: offers,
      futurePieces: future,
      turnsUsed: state.turnsUsed,
      score: state.score,
      status: status,
      terminalReason: null,
    ),
    reserve: remainingReserve,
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
