part of '../puzzle_duel_rules.dart';

/// PZD-64 Phase 1C — server-authoritative ranked Dynamic Fun Director.
///
/// Ranked contract = CORE-001.v3 move physics (placement, unique-union clear,
/// simultaneous shift, cascade × wave scoring, terminal derivation) plus
/// Dynamic Fun replenishment of the consumed offer slot only. The selection
/// model is the owner-approved Practice candidate E code path evaluated with
/// [canonicalDfdMath] so Dart and TypeScript agree bit-for-bit.
///
/// Selection inputs are exclusively: subgame seed, pinned identities, settled
/// board, visible offers, turn index, pool inventory/cycle and recent supply
/// history. No player, account, device, wall-clock, latency or client RNG.
const String kTournamentDynamicFunRulesV1 = 'core-001.v3.dynamic-fun.v1';

const String kTournamentDynamicFunGeneratorV1 =
    'gen-001.tournament.dynamic-fun.v1';

const String kTournamentDynamicFunBalanceV1 =
    'tournament.dynamic-fun.balance.v1';

/// Hard cap on persisted cycle index (139-move series never exceeds 13).
const int kTournamentDynamicFunMaxCycle = 64;

/// Ranked Tournament balance (separately versioned from Practice).
final class TournamentDynamicFunBalance {
  const TournamentDynamicFunBalance._({
    required this.difficulty,
    required this.boardSize,
    required this.moveLimit,
    required this.occupiedCount,
    required this.obstacleCount,
  });

  final DifficultyProfile difficulty;
  final int boardSize;
  final int moveLimit;
  final int occupiedCount;
  final int obstacleCount;
  int get offerSlots => 3;
  int get specials => 0;
  int get bonusMoves => 0;

  static const easy = TournamentDynamicFunBalance._(
    difficulty: DifficultyProfile.easy,
    boardSize: 5,
    moveLimit: 25,
    occupiedCount: 10,
    obstacleCount: 1,
  );

  static const medium = TournamentDynamicFunBalance._(
    difficulty: DifficultyProfile.medium,
    boardSize: 6,
    moveLimit: 22,
    occupiedCount: 15,
    obstacleCount: 2,
  );

  static const hard = TournamentDynamicFunBalance._(
    difficulty: DifficultyProfile.hard,
    boardSize: 7,
    moveLimit: 20,
    occupiedCount: 22,
    obstacleCount: 4,
  );

  static TournamentDynamicFunBalance of(DifficultyProfile difficulty) {
    return switch (difficulty) {
      DifficultyProfile.easy => easy,
      DifficultyProfile.medium => medium,
      DifficultyProfile.hard => hard,
    };
  }

  static TournamentDynamicFunBalance? forBoardSize(int boardSize) {
    return switch (boardSize) {
      5 => easy,
      6 => medium,
      7 => hard,
      _ => null,
    };
  }

  PracticeComboBalanceProfile get _profile => PracticeComboBalanceProfile(
    difficulty: difficulty,
    boardSize: boardSize,
    moveLimit: moveLimit,
    obstacleCount: obstacleCount,
    occupiedCount: occupiedCount,
  );
}

/// Fail-closed structural rejection of a ranked Dynamic Fun state envelope.
final class TournamentDynamicFunFormatException implements Exception {
  const TournamentDynamicFunFormatException(this.code);

  final String code;

  @override
  String toString() => 'TournamentDynamicFunFormatException($code)';
}

/// Authoritative ranked state: CORE-001.v3 board + adaptive supply.
///
/// Every field that influences future offers is part of [toJson] and
/// therefore of [tournamentDynamicFunStateHash].
final class TournamentDynamicFunState {
  TournamentDynamicFunState._({
    required this.subgameSeed,
    required this.board,
    required this.cycleIndex,
    required List<Piece> remainingPool,
    required List<Shape> recentShapes,
    required this.generatedCount,
  }) : remainingPool = List<Piece>.unmodifiable(remainingPool),
       recentShapes = List<Shape>.unmodifiable(recentShapes);

  final int subgameSeed;
  final GameState board;
  final int cycleIndex;
  final List<Piece> remainingPool;
  final List<Shape> recentShapes;
  final int generatedCount;

  TournamentDynamicFunBalance get balance =>
      TournamentDynamicFunBalance.forBoardSize(board.boardSize)!;

  PracticeDynamicFunSupply get _supply => PracticeDynamicFunSupply(
    sessionSeed: subgameSeed,
    cycleIndex: cycleIndex,
    remainingPool: remainingPool,
    recentShapes: recentShapes,
    generatedCount: generatedCount,
  );

  static TournamentDynamicFunState _fromSupply(
    GameState board,
    PracticeDynamicFunSupply supply,
  ) {
    return TournamentDynamicFunState._(
      subgameSeed: supply.sessionSeed,
      board: board,
      cycleIndex: supply.cycleIndex,
      remainingPool: supply.remainingPool,
      recentShapes: supply.recentShapes,
      generatedCount: supply.generatedCount,
    );
  }

  Map<String, Object?> toJson() => {
    'contract': kTournamentDynamicFunRulesV1,
    'generatorVersion': kTournamentDynamicFunGeneratorV1,
    'balanceVersion': kTournamentDynamicFunBalanceV1,
    'mathVersion': kDfdCanonicalMathV1,
    'subgameSeed': subgameSeed,
    'board': board.toJson(),
    'supply': {
      'cycleIndex': cycleIndex,
      'remainingPool': [for (final p in remainingPool) p.toJson()],
      'recentShapes': [for (final s in recentShapes) s.wire],
      'generatedCount': generatedCount,
    },
  };

  @override
  bool operator ==(Object other) =>
      other is TournamentDynamicFunState &&
      canonicalJsonV3(other.toJson()) == canonicalJsonV3(toJson());

  @override
  int get hashCode => canonicalJsonV3(toJson()).hashCode;
}

/// SHA-256 of canonical JSON (ADR-E01 §8 bytes) of the full ranked envelope.
String tournamentDynamicFunStateHash(TournamentDynamicFunState state) =>
    sha256HexOfUtf8(canonicalJsonV3(state.toJson()));

sealed class TournamentDynamicFunGenerationResult {
  const TournamentDynamicFunGenerationResult();
}

final class TournamentDynamicFunGenerationFailure
    extends TournamentDynamicFunGenerationResult {
  const TournamentDynamicFunGenerationFailure(this.code);

  final ChallengeGenerationError code;
}

final class TournamentDynamicFunChallenge
    extends TournamentDynamicFunGenerationResult {
  const TournamentDynamicFunChallenge({
    required this.difficulty,
    required this.state,
    required this.candidateIndex,
    required this.selectedScore,
  });

  final DifficultyProfile difficulty;
  final TournamentDynamicFunState state;
  final int candidateIndex;
  final int selectedScore;
}

/// Shared daily subgame generation. Inputs: difficulty + subgame seed only.
TournamentDynamicFunGenerationResult generateTournamentDynamicFunChallenge({
  required DifficultyProfile difficulty,
  required int subgameSeed,
}) {
  if (subgameSeed < 0 || subgameSeed > 4294967295) {
    return const TournamentDynamicFunGenerationFailure(
      ChallengeGenerationError.invalidConfig,
    );
  }
  final balance = TournamentDynamicFunBalance.of(difficulty);
  final best = _generateDynamicFunCore(
    balance: balance._profile,
    seed: subgameSeed,
    ablation: DynamicFunAblation.full,
    rulesVersion: RulesVersion.core001V3,
    maxBoardAttempts: 256,
    maxCandidates: 8,
    legalProbeBudget: 120,
  );
  if (best == null) {
    return const TournamentDynamicFunGenerationFailure(
      ChallengeGenerationError.generationExhausted,
    );
  }
  return TournamentDynamicFunChallenge(
    difficulty: difficulty,
    state: TournamentDynamicFunState._fromSupply(best.state, best.supply),
    candidateIndex: best.candidateIndex,
    selectedScore: best.score,
  );
}

/// One authoritative ranked transition.
final class TournamentDynamicFunApplyResult {
  const TournamentDynamicFunApplyResult({
    required this.result,
    required this.state,
    this.replenished,
  });

  /// Board-level outcome. On success [MoveApplied.finalState] already holds
  /// the replenished offer and the terminal status derived from it.
  final MoveResult result;

  /// Unchanged unless [result] is [MoveApplied].
  final TournamentDynamicFunState state;

  /// Piece written into the consumed slot, when the stream had budget left.
  final Piece? replenished;
}

/// Resolve placement → match groups → clear/shift waves → score → terminal,
/// then replenish only the consumed offer and advance pool/history.
///
/// Rejected or unsafe moves leave pool, history and board unchanged.
TournamentDynamicFunApplyResult applyTournamentDynamicFunMove(
  TournamentDynamicFunState state,
  Move move,
) {
  final board = state.board;
  final result = applyMove(board, move);
  if (result is! MoveApplied) {
    return TournamentDynamicFunApplyResult(result: result, state: state);
  }
  MoveUnsafe unsafe() =>
      MoveUnsafe(reason: MoveSafety.invalidFinalState, state: board);

  final fillIndex = move.offerIndex;
  final after = result.finalState;
  for (var i = 0; i < board.offers.length; i++) {
    if (i == fillIndex) continue;
    if (after.offers[i] != board.offers[i]) {
      return TournamentDynamicFunApplyResult(result: unsafe(), state: state);
    }
  }

  final filled = after.offers[fillIndex];
  if (filled is! OfferLive) {
    return TournamentDynamicFunApplyResult(
      result: result,
      state: TournamentDynamicFunState._(
        subgameSeed: state.subgameSeed,
        board: after,
        cycleIndex: state.cycleIndex,
        remainingPool: state.remainingPool,
        recentShapes: state.recentShapes,
        generatedCount: state.generatedCount,
      ),
    );
  }

  final selection = _selectDynamicFunPiece(
    settled: after,
    fillOfferIndex: fillIndex,
    supply: state._supply,
    fp: canonicalDfdMath,
  );
  final offers = [
    for (var i = 0; i < after.offers.length; i++)
      if (i == fillIndex) OfferLive(selection.piece) else after.offers[i],
  ];
  final provisional = GameState._(
    rulesVersion: after.rulesVersion,
    boardSize: after.boardSize,
    moveLimit: after.moveLimit,
    blocked: after.blocked,
    cells: after.cells,
    offers: offers,
    futurePieces: after.futurePieces,
    turnsUsed: after.turnsUsed,
    score: after.score,
    status: GameStatus.inProgress,
    terminalReason: null,
  );
  final terminal = deriveTerminalExpectation(
    turnsUsed: after.turnsUsed,
    moveLimit: after.moveLimit,
    candidate: provisional,
  );
  if (terminal.status != after.status ||
      terminal.reason != after.terminalReason) {
    return TournamentDynamicFunApplyResult(result: unsafe(), state: state);
  }
  try {
    final rewritten = GameState._(
      rulesVersion: after.rulesVersion,
      boardSize: after.boardSize,
      moveLimit: after.moveLimit,
      blocked: after.blocked,
      cells: after.cells,
      offers: offers,
      futurePieces: after.futurePieces,
      turnsUsed: after.turnsUsed,
      score: after.score,
      status: terminal.status,
      terminalReason: terminal.reason,
    );
    _requireResolvedFinal(rewritten);
    return TournamentDynamicFunApplyResult(
      result: MoveApplied(
        landing: result.landing,
        turnsUsed: result.turnsUsed,
        scoreDelta: result.scoreDelta,
        waves: result.waves,
        finalState: rewritten,
      ),
      state: TournamentDynamicFunState._fromSupply(
        rewritten,
        selection.nextSupply,
      ),
      replenished: selection.piece,
    );
  } on ValidationFailure {
    return TournamentDynamicFunApplyResult(result: unsafe(), state: state);
  } on StateError {
    return TournamentDynamicFunApplyResult(result: unsafe(), state: state);
  }
}

/// Wire trace for one accepted ranked move (presentation + audit).
Map<String, Object?> tournamentDynamicFunMoveTrace(
  TournamentDynamicFunApplyResult outcome,
) {
  final applied = outcome.result;
  if (applied is! MoveApplied) {
    throw StateError('trace requires an applied move');
  }
  return {
    'landing': applied.landing.toJson(),
    'scoreDelta': applied.scoreDelta,
    'waves': [
      for (final w in applied.waves)
        {
          'wave': w.wave,
          'cleared': [for (final c in w.cleared) c.toJson()],
          'scoreDelta': w.scoreDelta,
          'matchGroupCount': w.matchGroupCount,
        },
    ],
    'comboCount': applied.comboCount,
    'cumulativeComboByWave': applied.cumulativeComboByWave,
    'replenished': outcome.replenished?.toJson(),
  };
}

final class TournamentDynamicFunReplay {
  const TournamentDynamicFunReplay({
    required this.finalState,
    required this.stateHash,
    required this.steps,
  });

  final TournamentDynamicFunState finalState;
  final String stateHash;
  final List<TournamentDynamicFunApplyResult> steps;
}

/// Replays ordered accepted moves from a pinned initial envelope.
///
/// Throws [TournamentDynamicFunFormatException] on any rejected/unsafe move,
/// post-terminal move or budget overrun.
TournamentDynamicFunReplay replayTournamentDynamicFun({
  required Object? initialState,
  required List<Move> moves,
}) {
  var state = parseTournamentDynamicFunState(initialState, initial: true);
  final steps = <TournamentDynamicFunApplyResult>[];
  if (moves.length > state.board.moveLimit) {
    throw const TournamentDynamicFunFormatException(
      'replay_move_limit_exceeded',
    );
  }
  for (final move in moves) {
    if (state.board.status != GameStatus.inProgress) {
      throw const TournamentDynamicFunFormatException('post_terminal_move');
    }
    final outcome = applyTournamentDynamicFunMove(state, move);
    if (outcome.result is! MoveApplied) {
      throw TournamentDynamicFunFormatException(
        outcome.result is MoveRejected ? 'move_rejected' : 'move_unsafe',
      );
    }
    steps.add(outcome);
    state = outcome.state;
  }
  return TournamentDynamicFunReplay(
    finalState: state,
    stateHash: tournamentDynamicFunStateHash(state),
    steps: List.unmodifiable(steps),
  );
}

const _envelopeKeys = {
  'contract',
  'generatorVersion',
  'balanceVersion',
  'mathVersion',
  'subgameSeed',
  'board',
  'supply',
};

const _supplyKeys = {
  'cycleIndex',
  'remainingPool',
  'recentShapes',
  'generatedCount',
};

List<Piece> _tournamentPlaceholders(int moveLimit) => [
  for (var i = 0; i < moveLimit - 1; i++)
    Piece(shape: _shapes[i % 3], direction: _directions[i % 4]),
];

/// Closed-schema parse of a ranked envelope. Provenance is never proven by
/// parsing; only replay from a server-pinned initial state is authoritative.
TournamentDynamicFunState parseTournamentDynamicFunState(
  Object? json, {
  bool initial = false,
}) {
  Never fail(String code) => throw TournamentDynamicFunFormatException(code);

  if (json is! Map) fail('malformed_envelope');
  for (final key in json.keys) {
    if (key is! String || !_envelopeKeys.contains(key)) {
      fail('unknown_envelope_field');
    }
  }
  if (json.length != _envelopeKeys.length) fail('missing_envelope_field');
  if (json['contract'] != kTournamentDynamicFunRulesV1) {
    fail('contract_mismatch');
  }
  if (json['generatorVersion'] != kTournamentDynamicFunGeneratorV1) {
    fail('generator_mismatch');
  }
  if (json['balanceVersion'] != kTournamentDynamicFunBalanceV1) {
    fail('balance_mismatch');
  }
  if (json['mathVersion'] != kDfdCanonicalMathV1) fail('math_mismatch');
  final seed = json['subgameSeed'];
  if (seed is! int || seed < 0 || seed > 4294967295) fail('invalid_seed');

  late final GameState board;
  try {
    board = initial
        ? parseInitialGameState(json['board'])
        : parseGameState(json['board']);
  } on ValidationFailure {
    fail('invalid_board');
  }
  if (board.rulesVersion != RulesVersion.core001V3)
    fail('board_rules_mismatch');
  final balance = TournamentDynamicFunBalance.forBoardSize(board.boardSize);
  if (balance == null ||
      board.moveLimit != balance.moveLimit ||
      board.blocked.length != balance.obstacleCount) {
    fail('balance_profile_mismatch');
  }
  final placeholders = _tournamentPlaceholders(board.moveLimit);
  final consumed = board.turnsUsed < placeholders.length
      ? board.turnsUsed
      : placeholders.length;
  final expectedFuture = placeholders.sublist(consumed);
  if (board.futurePieces.length != expectedFuture.length) {
    fail('future_budget_mismatch');
  }
  for (var i = 0; i < expectedFuture.length; i++) {
    if (board.futurePieces[i] != expectedFuture[i]) {
      fail('future_placeholder_mismatch');
    }
  }

  final supply = json['supply'];
  if (supply is! Map) fail('malformed_supply');
  for (final key in supply.keys) {
    if (key is! String || !_supplyKeys.contains(key)) {
      fail('unknown_supply_field');
    }
  }
  if (supply.length != _supplyKeys.length) fail('missing_supply_field');
  final cycle = supply['cycleIndex'];
  final generated = supply['generatedCount'];
  final poolRaw = supply['remainingPool'];
  final recentRaw = supply['recentShapes'];
  if (cycle is! int || cycle < 0 || cycle > kTournamentDynamicFunMaxCycle) {
    fail('invalid_cycle');
  }
  if (generated is! int) fail('invalid_generated_count');
  if (poolRaw is! List || poolRaw.length > 12) fail('invalid_pool');
  if (recentRaw is! List) fail('invalid_recent');

  final pool = <Piece>[];
  for (final raw in poolRaw) {
    if (raw is! Map ||
        raw.length != 2 ||
        !raw.containsKey('shape') ||
        !raw.containsKey('direction')) {
      fail('invalid_pool_piece');
    }
    final shape = Shape.tryParse(raw['shape']);
    final direction = Direction.tryParse(raw['direction']);
    if (shape == null || direction == null) fail('invalid_pool_piece');
    pool.add(Piece(shape: shape, direction: direction));
  }
  final permutation = _buildPermutationPool(seed, cycle);
  var cursor = 0;
  for (final piece in pool) {
    while (cursor < permutation.length && permutation[cursor] != piece) {
      cursor += 1;
    }
    if (cursor >= permutation.length) fail('pool_not_cycle_subsequence');
    cursor += 1;
  }
  if (generated != 12 * cycle + 12 - pool.length) {
    fail('pool_accounting_mismatch');
  }
  final replenishments = board.turnsUsed < board.moveLimit - 1
      ? board.turnsUsed
      : board.moveLimit - 1;
  if (generated != 3 + replenishments) fail('generated_count_mismatch');

  final recent = <Shape>[];
  for (final raw in recentRaw) {
    final shape = Shape.tryParse(raw);
    if (shape == null) fail('invalid_recent_shape');
    recent.add(shape);
  }
  final expectedRecent = generated < kDynamicFunFatigueHistory
      ? generated
      : kDynamicFunFatigueHistory;
  if (recent.length != expectedRecent) fail('recent_history_length_mismatch');

  return TournamentDynamicFunState._(
    subgameSeed: seed,
    board: board,
    cycleIndex: cycle,
    remainingPool: pool,
    recentShapes: recent,
    generatedCount: generated,
  );
}
