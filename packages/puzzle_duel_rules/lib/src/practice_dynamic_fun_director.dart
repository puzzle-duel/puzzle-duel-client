part of '../puzzle_duel_rules.dart';

/// Practice Dynamic Fun Director (Phase 1B candidate E).
///
/// Fun First, Mathematics Behind. Preserves A/B/C/D identities unchanged.
const String kPracticeDynamicFunGeneratorV1 =
    'gen-001.practice-combo.dynamic-fun.v1';

const String kPracticeDynamicFunBalanceV1 =
    'practice.combo.dynamic-fun.balance.v1';

/// Ablation modes for simulation / evidence (selection policy only).
enum DynamicFunAblation {
  /// Uniform sampling over remaining permutation-pool inventory.
  uniformPool,

  /// Pool + Color Director (directions uniform within shape).
  poolColor,

  /// Pool + Color Director + Direction Director (no Fun category mixture).
  poolColorDirection,

  /// Full Dynamic Fun Director (default).
  full,
}

/// Difficulty calibration hypotheses (documented; adjustable under new identity).
final class DynamicFunDifficultyParams {
  const DynamicFunDifficultyParams({
    required this.betaMilli,
    required this.epsilonMilli,
    required this.entropyTargetMilli,
  });

  /// Softmax temperature ×1000 (e.g. 2500 → β=2.5).
  final int betaMilli;

  /// Uniform mixture ×1000 (e.g. 200 → ε=0.20).
  final int epsilonMilli;

  /// Normalized entropy target ×1000 (monitoring only).
  final int entropyTargetMilli;

  static const easy = DynamicFunDifficultyParams(
    betaMilli: 2500,
    epsilonMilli: 200,
    entropyTargetMilli: 800,
  );

  static const medium = DynamicFunDifficultyParams(
    betaMilli: 1800,
    epsilonMilli: 300,
    entropyTargetMilli: 850,
  );

  static const hard = DynamicFunDifficultyParams(
    betaMilli: 1200,
    epsilonMilli: 400,
    entropyTargetMilli: 900,
  );

  static DynamicFunDifficultyParams of(DifficultyProfile difficulty) {
    return switch (difficulty) {
      DifficultyProfile.easy => easy,
      DifficultyProfile.medium => medium,
      DifficultyProfile.hard => hard,
    };
  }
}

/// Fun category mixture (initial hypothesis; occupancy may adapt smoothly).
final class DynamicFunCategoryWeights {
  const DynamicFunCategoryWeights({
    required this.action,
    required this.setup,
    required this.surprise,
    required this.freedom,
  });

  final int action;
  final int setup;
  final int surprise;
  final int freedom;

  static const baseline = DynamicFunCategoryWeights(
    action: 30,
    setup: 35,
    surprise: 15,
    freedom: 20,
  );

  int get sum => action + setup + surprise + freedom;

  DynamicFunCategoryWeights normalized() {
    final s = sum;
    if (s <= 0) return baseline;
    return DynamicFunCategoryWeights(
      action: (action * 100) ~/ s,
      setup: (setup * 100) ~/ s,
      surprise: (surprise * 100) ~/ s,
      freedom:
          100 -
          ((action * 100) ~/ s) -
          ((setup * 100) ~/ s) -
          ((surprise * 100) ~/ s),
    );
  }
}

/// Color-level hierarchical mixture (shape distribution).
///
/// Composition is hierarchical with Fun Director piece utilities — color
/// mixture drives P(shape); Fun/Direction utilities drive P(dir|shape) and
/// piece-level U(s). Opportunity is not double-counted: shape mixture uses
/// aggregate strategic/density/rotation features; piece U uses placement
/// outcomes for remaining inventory only.
final class DynamicFunColorWeights {
  const DynamicFunColorWeights({
    required this.strategic,
    required this.rotation,
    required this.density,
    required this.offerDiversity,
    required this.exploration,
  });

  final int strategic;
  final int rotation;
  final int density;
  final int offerDiversity;
  final int exploration;

  static const baseline = DynamicFunColorWeights(
    strategic: 30,
    rotation: 25,
    density: 20,
    offerDiversity: 15,
    exploration: 10,
  );
}

/// Immutable Practice-only supply inventory for candidate E.
final class PracticeDynamicFunSupply {
  PracticeDynamicFunSupply({
    required this.sessionSeed,
    required this.cycleIndex,
    required List<Piece> remainingPool,
    required List<Shape> recentShapes,
    required this.generatedCount,
    this.ablation = DynamicFunAblation.full,
  }) : remainingPool = List<Piece>.unmodifiable(remainingPool),
       recentShapes = List<Shape>.unmodifiable(recentShapes);

  final int sessionSeed;
  final int cycleIndex;
  final List<Piece> remainingPool;
  final List<Shape> recentShapes;
  final int generatedCount;
  final DynamicFunAblation ablation;

  PracticeDynamicFunSupply copyWith({
    int? cycleIndex,
    List<Piece>? remainingPool,
    List<Shape>? recentShapes,
    int? generatedCount,
    DynamicFunAblation? ablation,
  }) {
    return PracticeDynamicFunSupply(
      sessionSeed: sessionSeed,
      cycleIndex: cycleIndex ?? this.cycleIndex,
      remainingPool: remainingPool ?? this.remainingPool,
      recentShapes: recentShapes ?? this.recentShapes,
      generatedCount: generatedCount ?? this.generatedCount,
      ablation: ablation ?? this.ablation,
    );
  }

  Map<String, Object?> toJson() => {
    'sessionSeed': sessionSeed,
    'cycleIndex': cycleIndex,
    'remainingPool': [for (final p in remainingPool) p.toJson()],
    'recentShapes': [for (final s in recentShapes) s.wire],
    'generatedCount': generatedCount,
    'ablation': ablation.name,
  };
}

/// Metrics from one Dynamic Fun replenishment.
final class PracticeDynamicFunReplenishStats {
  const PracticeDynamicFunReplenishStats({
    required this.candidatesEvaluated,
    required this.selectedPoolIndex,
    required this.latencyUs,
    required this.normalizedEntropyMilli,
    required this.fellBackToUniform,
    required this.cycleIndex,
    required this.remainingAfter,
  });

  final int candidatesEvaluated;
  final int selectedPoolIndex;
  final int latencyUs;
  final int normalizedEntropyMilli;
  final bool fellBackToUniform;
  final int cycleIndex;
  final int remainingAfter;
}

/// Result of [generatePracticeDynamicFunChallenge].
sealed class PracticeDynamicFunGenerationResult {
  const PracticeDynamicFunGenerationResult();
}

final class PracticeDynamicFunGenerationFailure
    extends PracticeDynamicFunGenerationResult {
  const PracticeDynamicFunGenerationFailure(this.code);

  final ChallengeGenerationError code;
}

final class PracticeDynamicFunChallenge
    extends PracticeDynamicFunGenerationResult {
  PracticeDynamicFunChallenge({
    required this.seed,
    required this.profile,
    required this.balance,
    required this.state,
    required this.supply,
    required this.generatorVersion,
    required this.balanceLabel,
    required this.candidateAttempts,
    required this.selectedScore,
    required this.candidateIndex,
  });

  final int seed;
  final DifficultyProfile profile;
  final PracticeComboBalanceProfile balance;
  final GameState state;
  final PracticeDynamicFunSupply supply;
  final String generatorVersion;
  final String balanceLabel;
  final int candidateAttempts;
  final int selectedScore;
  final int candidateIndex;
}

/// Authoritative apply + transactional supply update for candidate E.
final class PracticeDynamicFunApplyResult {
  const PracticeDynamicFunApplyResult({
    required this.result,
    required this.supply,
  });

  final MoveResult result;

  /// Unchanged when [result] is not [MoveApplied]; otherwise advanced.
  final PracticeDynamicFunSupply supply;
}

/// Public probability snapshot for owner regression fixtures.
final class PracticeDynamicFunDistribution {
  const PracticeDynamicFunDistribution({
    required this.pieceWeights,
    required this.shapeWeights,
    required this.normalizedEntropyMilli,
    required this.pieces,
  });

  /// Integer weights over [pieces] (sum > 0).
  final List<int> pieceWeights;

  /// Aggregated weights by shape wire.
  final Map<String, int> shapeWeights;

  final int normalizedEntropyMilli;
  final List<Piece> pieces;

  int weightForShape(Shape shape) => shapeWeights[shape.wire] ?? 0;

  double shapeProbability(Shape shape) {
    final total = shapeWeights.values.fold<int>(0, (a, b) => a + b);
    if (total <= 0) return 0;
    return weightForShape(shape) / total;
  }
}

/// Comparability tolerance for board density (absolute stone-count delta).
const int kDynamicFunDensityComparability = 2;

/// Recent-history window for color fatigue (decaying).
const int kDynamicFunFatigueHistory = 8;

/// Quantized feature scale.
const int kDynFunScale = 1000;

PracticeDynamicFunGenerationResult generatePracticeDynamicFunChallenge({
  required DifficultyProfile difficulty,
  required int seed,
  DynamicFunAblation ablation = DynamicFunAblation.full,
  int maxBoardAttempts = 256,
  int maxCandidates = 8,
  int legalProbeBudget = 120,
}) => _generatePracticeDynamicFunWithGeometry(
  difficulty: difficulty,
  seed: seed,
  ablation: ablation,
  maxBoardAttempts: maxBoardAttempts,
  maxCandidates: maxCandidates,
  legalProbeBudget: legalProbeBudget,
  sharedPattern: false,
);

/// Candidate geometry has its own generator identity; no legacy serialization.
PracticeDynamicFunGenerationResult generateSharedPatternPracticeChallenge({
  required DifficultyProfile difficulty,
  required int seed,
  DynamicFunAblation ablation = DynamicFunAblation.full,
  int maxBoardAttempts = 256,
  int maxCandidates = 8,
  int legalProbeBudget = 120,
}) => _generatePracticeDynamicFunWithGeometry(
  difficulty: difficulty,
  seed: seed,
  ablation: ablation,
  maxBoardAttempts: maxBoardAttempts,
  maxCandidates: maxCandidates,
  legalProbeBudget: legalProbeBudget,
  sharedPattern: true,
);

/// New generator epoch: existing density/turn economy, no obstacles.
PracticeDynamicFunGenerationResult generateFinalPatternPracticeChallenge({
  required DifficultyProfile difficulty,
  required int seed,
  DynamicFunAblation ablation = DynamicFunAblation.full,
  int maxBoardAttempts = 256,
  int maxCandidates = 8,
  int legalProbeBudget = 120,
}) => _generatePracticeDynamicFunWithGeometry(
  difficulty: difficulty,
  seed: seed,
  ablation: ablation,
  maxBoardAttempts: maxBoardAttempts,
  maxCandidates: maxCandidates,
  legalProbeBudget: legalProbeBudget,
  sharedPattern: true,
  finalPattern: true,
);

const kFinalPatternPracticeSupplyGenerator =
    'gen-001.practice.dynamic-fun.geometric.candidate.v2';

const kSharedPatternPracticeSupplyGenerator =
    'gen-001.practice.dynamic-fun.geometric.candidate.v1';

PracticeDynamicFunGenerationResult _generatePracticeDynamicFunWithGeometry({
  required DifficultyProfile difficulty,
  required int seed,
  required DynamicFunAblation ablation,
  required int maxBoardAttempts,
  required int maxCandidates,
  required int legalProbeBudget,
  required bool sharedPattern,
  bool finalPattern = false,
}) {
  if (seed < 0 ||
      seed > 4294967295 ||
      maxBoardAttempts < 1 ||
      maxCandidates < 1) {
    return const PracticeDynamicFunGenerationFailure(
      ChallengeGenerationError.invalidConfig,
    );
  }

  final originalBalance = PracticeComboBalanceProfile.of(difficulty);
  final balance = finalPattern
      ? PracticeComboBalanceProfile(
          difficulty: originalBalance.difficulty,
          boardSize: originalBalance.boardSize,
          moveLimit: originalBalance.moveLimit,
          obstacleCount: 0,
          occupiedCount: originalBalance.occupiedCount,
        )
      : originalBalance;
  final best = _generateDynamicFunCore(
    balance: balance,
    seed: seed,
    ablation: ablation,
    rulesVersion: RulesVersion.core001V2,
    maxBoardAttempts: maxBoardAttempts,
    maxCandidates: maxCandidates,
    legalProbeBudget: legalProbeBudget,
    sharedPattern: sharedPattern,
    finalPattern: finalPattern,
  );
  if (best == null) {
    return const PracticeDynamicFunGenerationFailure(
      ChallengeGenerationError.generationExhausted,
    );
  }
  return PracticeDynamicFunChallenge(
    seed: seed,
    profile: difficulty,
    balance: balance,
    state: best.state,
    supply: best.supply,
    generatorVersion: finalPattern
        ? kFinalPatternPracticeSupplyGenerator
        : sharedPattern
        ? kSharedPatternPracticeSupplyGenerator
        : kPracticeDynamicFunGeneratorV1,
    balanceLabel: kPracticeDynamicFunBalanceV1,
    candidateAttempts: best.attempts,
    selectedScore: best.score,
    candidateIndex: best.candidateIndex,
  );
}

/// Shared candidate search for Practice E and ranked Tournament.
///
/// Highest initial score wins; ties keep the lowest candidate index.
({
  GameState state,
  PracticeDynamicFunSupply supply,
  int attempts,
  int score,
  int candidateIndex,
})?
_generateDynamicFunCore({
  required PracticeComboBalanceProfile balance,
  required int seed,
  required DynamicFunAblation ablation,
  required RulesVersion rulesVersion,
  required int maxBoardAttempts,
  required int maxCandidates,
  required int legalProbeBudget,
  bool sharedPattern = false,
  bool finalPattern = false,
}) {
  final domain = Pcg32()..seed32(_dynFunDomainSeed(seed));
  ({
    GameState state,
    PracticeDynamicFunSupply supply,
    int attempts,
    int score,
    int candidateIndex,
  })?
  best;
  var attempts = 0;

  for (var i = 0; i < maxCandidates && attempts < maxBoardAttempts; i++) {
    final built = _buildDynamicFunCandidate(
      domain: domain,
      balance: balance,
      sessionSeed: seed,
      ablation: ablation,
      rulesVersion: rulesVersion,
      maxAttempts: maxBoardAttempts - attempts,
      sharedPattern: sharedPattern,
      finalPattern: finalPattern,
    );
    attempts += built.attempts;
    final state = built.state;
    final supply = built.supply;
    if (state == null || supply == null) continue;
    final score = _scoreInitialBoard(
      state: state,
      legalProbeBudget: legalProbeBudget,
      probeRng: Pcg32()..seed32(_dynFunProbeSeed(seed, i)),
      sharedPattern: sharedPattern,
      finalPattern: finalPattern,
    );
    if (best == null ||
        score > best.score ||
        (score == best.score && i < best.candidateIndex)) {
      best = (
        state: state,
        supply: supply,
        attempts: attempts,
        score: score,
        candidateIndex: i,
      );
    }
  }
  return best;
}

/// Authoritative Practice move + Dynamic Fun offer replenishment.
///
/// Rejected / unsafe moves leave [supply] unchanged. Only the consumed offer
/// slot may change on success.
PracticeDynamicFunApplyResult applyPracticeDynamicFunMove(
  GameState state,
  Move move, {
  required PracticeDynamicFunSupply supply,
  void Function(PracticeDynamicFunReplenishStats stats)? onReplenishStats,
}) {
  final result = applyMove(state, move);
  if (result is! MoveApplied) {
    return PracticeDynamicFunApplyResult(result: result, supply: supply);
  }

  final applied = result;
  final fillIndex = move.offerIndex;
  final after = applied.finalState;

  for (var i = 0; i < state.offers.length; i++) {
    if (i == fillIndex) continue;
    if (after.offers[i] != state.offers[i]) {
      return PracticeDynamicFunApplyResult(
        result: MoveUnsafe(reason: MoveSafety.invalidFinalState, state: state),
        supply: supply,
      );
    }
  }

  final filled = after.offers[fillIndex];
  if (filled is! OfferLive) {
    // Terminal empty/spent — no replenish; pool unchanged.
    return PracticeDynamicFunApplyResult(result: applied, supply: supply);
  }

  final sw = Stopwatch()..start();
  final selection = _selectDynamicFunPiece(
    settled: after,
    fillOfferIndex: fillIndex,
    supply: supply,
    fp: _platformDfdMath,
  );
  sw.stop();

  onReplenishStats?.call(
    PracticeDynamicFunReplenishStats(
      candidatesEvaluated: selection.evaluated,
      selectedPoolIndex: selection.poolIndex,
      latencyUs: sw.elapsedMicroseconds,
      normalizedEntropyMilli: selection.entropyMilli,
      fellBackToUniform: selection.fellBack,
      cycleIndex: selection.nextSupply.cycleIndex,
      remainingAfter: selection.nextSupply.remainingPool.length,
    ),
  );

  final newOffers = [
    for (var i = 0; i < after.offers.length; i++)
      if (i == fillIndex) OfferLive(selection.piece) else after.offers[i],
  ];

  try {
    final rewritten = GameState._(
      rulesVersion: after.rulesVersion,
      boardSize: after.boardSize,
      moveLimit: after.moveLimit,
      blocked: after.blocked,
      cells: after.cells,
      offers: newOffers,
      futurePieces: after.futurePieces,
      turnsUsed: after.turnsUsed,
      score: after.score,
      status: after.status,
      terminalReason: after.terminalReason,
    );
    _requireResolvedFinal(rewritten);
    return PracticeDynamicFunApplyResult(
      result: MoveApplied(
        landing: applied.landing,
        turnsUsed: applied.turnsUsed,
        scoreDelta: applied.scoreDelta,
        waves: applied.waves,
        finalState: rewritten,
      ),
      supply: selection.nextSupply,
    );
  } on ValidationFailure {
    return PracticeDynamicFunApplyResult(
      result: MoveUnsafe(reason: MoveSafety.invalidFinalState, state: state),
      supply: supply,
    );
  } on StateError {
    return PracticeDynamicFunApplyResult(
      result: MoveUnsafe(reason: MoveSafety.invalidFinalState, state: state),
      supply: supply,
    );
  }
}

/// Exposed for owner probability-distribution regressions.
PracticeDynamicFunDistribution computePracticeDynamicFunDistribution({
  required GameState settled,
  required PracticeDynamicFunSupply supply,
  required int fillOfferIndex,
}) {
  final ready = _ensurePoolInventory(supply);
  final catalog = ready.remainingPool;
  if (catalog.isEmpty) {
    return const PracticeDynamicFunDistribution(
      pieceWeights: [],
      shapeWeights: {},
      normalizedEntropyMilli: 0,
      pieces: [],
    );
  }
  if (catalog.length == 1) {
    return PracticeDynamicFunDistribution(
      pieceWeights: const [1],
      shapeWeights: {catalog.first.shape.wire: 1},
      normalizedEntropyMilli: 0,
      pieces: catalog,
    );
  }

  final features = [
    for (final piece in catalog)
      _evaluatePieceFeatures(
        settled: settled,
        fillOfferIndex: fillOfferIndex,
        piece: piece,
        supply: ready,
        fp: _platformDfdMath,
      ),
  ];
  final weights = _computeSelectionWeights(
    settled: settled,
    supply: ready,
    features: features,
    fp: _platformDfdMath,
  );
  final shapeWeights = <String, int>{};
  for (var i = 0; i < catalog.length; i++) {
    final wire = catalog[i].shape.wire;
    shapeWeights[wire] = (shapeWeights[wire] ?? 0) + weights.weights[i];
  }
  return PracticeDynamicFunDistribution(
    pieceWeights: weights.weights,
    shapeWeights: shapeWeights,
    normalizedEntropyMilli: weights.entropyMilli,
    pieces: catalog,
  );
}

/// Builds one complete 12-piece permutation pool (test / evidence helper).
List<Piece> buildDynamicFunPermutationPool({
  required int sessionSeed,
  required int cycleIndex,
}) {
  return _buildPermutationPool(sessionSeed, cycleIndex);
}

// ---------------------------------------------------------------------------
// Internal construction
// ---------------------------------------------------------------------------

int _dynFunDomainSeed(int seed) => (seed ^ 0xDF64E001) & 0xFFFFFFFF;

int _dynFunProbeSeed(int seed, int candidate) =>
    (seed ^ (0xDF50 ^ (candidate * 0x9E3779B9))) & 0xFFFFFFFF;

int _dynFunPoolSeed(int sessionSeed, int cycleIndex) =>
    (sessionSeed ^ 0xDF900101 ^ (cycleIndex * 0x9E3779B9)) & 0xFFFFFFFF;

int _dynFunSampleSeed({
  required int sessionSeed,
  required int turnsUsed,
  required int offerIndex,
  required int generatedCount,
}) {
  return (sessionSeed ^
          0xDF5A3700 ^
          (turnsUsed * 0x9E3779B9) ^
          (offerIndex * 0x85EBCA6B) ^
          (generatedCount * 0xC2B2AE35)) &
      0xFFFFFFFF;
}

List<Piece> _regularCatalog12() {
  return [
    for (final shape in _shapes)
      for (final direction in _directions)
        Piece(shape: shape, direction: direction),
  ];
}

List<Piece> _buildPermutationPool(int sessionSeed, int cycleIndex) {
  final pool = List<Piece>.from(_regularCatalog12());
  final rng = Pcg32()..seed32(_dynFunPoolSeed(sessionSeed, cycleIndex));
  for (var i = pool.length - 1; i > 0; i--) {
    final j = rng.randBound(i + 1);
    final tmp = pool[i];
    pool[i] = pool[j];
    pool[j] = tmp;
  }
  // Invariant: every complete pool contains each unique piece once.
  assert(pool.length == 12);
  assert(
    {for (final p in pool) '${p.shape.wire}/${p.direction.wire}'}.length == 12,
  );
  return pool;
}

PracticeDynamicFunSupply _ensurePoolInventory(PracticeDynamicFunSupply supply) {
  if (supply.remainingPool.isNotEmpty) return supply;
  final nextCycle = supply.cycleIndex + 1;
  return supply.copyWith(
    cycleIndex: nextCycle,
    remainingPool: _buildPermutationPool(supply.sessionSeed, nextCycle),
  );
}

({GameState? state, PracticeDynamicFunSupply? supply, int attempts})
_buildDynamicFunCandidate({
  required Pcg32 domain,
  required PracticeComboBalanceProfile balance,
  required int sessionSeed,
  required DynamicFunAblation ablation,
  required RulesVersion rulesVersion,
  required int maxAttempts,
  bool sharedPattern = false,
  bool finalPattern = false,
}) {
  var attempts = 0;
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    attempts += 1;
    final board = _tryBuildBoard(
      rng: domain,
      boardSize: balance.boardSize,
      obstacleCount: balance.obstacleCount,
      occupiedCount: balance.occupiedCount,
      sharedPattern: sharedPattern,
      finalPattern: finalPattern,
    );
    if (board == null) continue;

    // Initial three offers + remaining pool share one supply sequence.
    var cycle = 0;
    var pool = _buildPermutationPool(sessionSeed, cycle);
    final recent = <Shape>[];
    final initial = <Piece>[];
    for (var slot = 0; slot < 3; slot++) {
      if (pool.isEmpty) {
        cycle += 1;
        pool = _buildPermutationPool(sessionSeed, cycle);
      }
      // Prefer diverse initial colors without fixed order guarantee.
      final pick = _pickInitialOffer(
        pool: pool,
        recent: recent,
        sessionSeed: sessionSeed,
        slot: slot,
      );
      initial.add(pick.piece);
      pool = pick.remaining;
      recent.add(pick.piece.shape);
    }

    final supplyLength = balance.moveLimit + 2;
    // Placeholders preserve exact base supply budget; live fills override.
    final placeholders = <Piece>[
      for (var i = 0; i < supplyLength - 3; i++)
        Piece(shape: _shapes[i % 3], direction: _directions[i % 4]),
    ];
    final offers = List<OfferSlot>.unmodifiable([
      for (final piece in initial) OfferLive(piece),
    ]);
    final future = List<Piece>.unmodifiable(placeholders);
    final state = GameState._(
      rulesVersion: rulesVersion,
      boardSize: balance.boardSize,
      moveLimit: balance.moveLimit,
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
    if (state.offers.length != 3 ||
        state.offers.any((OfferSlot slot) => slot is! OfferLive)) {
      continue;
    }
    if (state.futurePieces.length != balance.moveLimit - 1) continue;

    final supply = PracticeDynamicFunSupply(
      sessionSeed: sessionSeed,
      cycleIndex: cycle,
      remainingPool: pool,
      recentShapes: recent,
      generatedCount: 3,
      ablation: ablation,
    );
    return (state: state, supply: supply, attempts: attempts);
  }
  return (state: null, supply: null, attempts: attempts);
}

({Piece piece, List<Piece> remaining}) _pickInitialOffer({
  required List<Piece> pool,
  required List<Shape> recent,
  required int sessionSeed,
  required int slot,
}) {
  if (pool.length == 1) {
    return (piece: pool.first, remaining: const <Piece>[]);
  }
  final rng = Pcg32()
    ..seed32(
      (sessionSeed ^ 0xDF111700 ^ (slot * 0x9E3779B9) ^ (pool.length * 17)) &
          0xFFFFFFFF,
    );
  final present = {for (final s in recent) s};
  final preferred = <int>[];
  final other = <int>[];
  for (var i = 0; i < pool.length; i++) {
    if (!present.contains(pool[i].shape)) {
      preferred.add(i);
    } else {
      other.add(i);
    }
  }
  final bag = preferred.isNotEmpty ? preferred : other;
  // Soft preference: 70% preferred when available, else uniform over bag.
  final usePreferred = preferred.isNotEmpty && rng.randBound(10) < 7;
  final choices = usePreferred ? preferred : bag;
  final idx = choices[rng.randBound(choices.length)];
  final piece = pool[idx];
  final remaining = <Piece>[
    for (var i = 0; i < pool.length; i++)
      if (i != idx) pool[i],
  ];
  return (piece: piece, remaining: remaining);
}

// ---------------------------------------------------------------------------
// Selection
// ---------------------------------------------------------------------------

final class _DynFunPick {
  const _DynFunPick({
    required this.piece,
    required this.poolIndex,
    required this.evaluated,
    required this.fellBack,
    required this.entropyMilli,
    required this.nextSupply,
  });

  final Piece piece;
  final int poolIndex;
  final int evaluated;
  final bool fellBack;
  final int entropyMilli;
  final PracticeDynamicFunSupply nextSupply;
}

_DynFunPick _selectDynamicFunPiece({
  required GameState settled,
  required int fillOfferIndex,
  required PracticeDynamicFunSupply supply,
  required DfdMath fp,
  bool sharedPattern = false,
  bool finalPattern = false,
}) {
  final ready = _ensurePoolInventory(supply);
  final catalog = ready.remainingPool;
  if (catalog.isEmpty) {
    // Should not happen after ensure; uniform catalog fallback.
    final fallback = _regularCatalog12();
    final rng = Pcg32()
      ..seed32(
        _dynFunSampleSeed(
          sessionSeed: ready.sessionSeed,
          turnsUsed: settled.turnsUsed,
          offerIndex: fillOfferIndex,
          generatedCount: ready.generatedCount,
        ),
      );
    final piece = fallback[rng.randBound(fallback.length)];
    return _DynFunPick(
      piece: piece,
      poolIndex: 0,
      evaluated: 0,
      fellBack: true,
      entropyMilli: 0,
      nextSupply: ready.copyWith(
        recentShapes: _pushRecent(ready.recentShapes, piece.shape),
        generatedCount: ready.generatedCount + 1,
      ),
    );
  }

  if (catalog.length == 1) {
    final piece = catalog.first;
    return _DynFunPick(
      piece: piece,
      poolIndex: 0,
      evaluated: 1,
      fellBack: false,
      entropyMilli: 0,
      nextSupply: ready.copyWith(
        remainingPool: const [],
        recentShapes: _pushRecent(ready.recentShapes, piece.shape),
        generatedCount: ready.generatedCount + 1,
      ),
    );
  }

  final features = [
    for (final piece in catalog)
      _evaluatePieceFeatures(
        settled: settled,
        fillOfferIndex: fillOfferIndex,
        piece: piece,
        supply: ready,
        fp: fp,
        sharedPattern: sharedPattern,
        finalPattern: finalPattern,
      ),
  ];

  final weights = _computeSelectionWeights(
    settled: settled,
    supply: ready,
    features: features,
    fp: fp,
  );

  final rng = Pcg32()
    ..seed32(
      _dynFunSampleSeed(
        sessionSeed: ready.sessionSeed,
        turnsUsed: settled.turnsUsed,
        offerIndex: fillOfferIndex,
        generatedCount: ready.generatedCount,
      ),
    );
  final idx = _sampleWeighted(weights.weights, rng);
  final piece = catalog[idx];
  final remaining = <Piece>[
    for (var i = 0; i < catalog.length; i++)
      if (i != idx) catalog[i],
  ];
  return _DynFunPick(
    piece: piece,
    poolIndex: idx,
    evaluated: catalog.length,
    fellBack: weights.fellBack,
    entropyMilli: weights.entropyMilli,
    nextSupply: ready.copyWith(
      remainingPool: remaining,
      recentShapes: _pushRecent(ready.recentShapes, piece.shape),
      generatedCount: ready.generatedCount + 1,
    ),
  );
}

List<Shape> _pushRecent(List<Shape> recent, Shape shape) {
  final next = [...recent, shape];
  if (next.length <= kDynamicFunFatigueHistory) return next;
  return next.sublist(next.length - kDynamicFunFatigueHistory);
}

final class _PieceFeatures {
  const _PieceFeatures({
    required this.piece,
    required this.legal,
    required this.actionValue,
    required this.setupValue,
    required this.directionalValue,
    required this.strategicChoiceValue,
    required this.boardPotential,
    required this.immediateClear,
    required this.comboUtility,
    required this.cascadeUtility,
    required this.altPlacements,
  });

  final Piece piece;
  final int legal;
  final int actionValue;
  final int setupValue;
  final int directionalValue;
  final int strategicChoiceValue;
  final int boardPotential;
  final bool immediateClear;
  final int comboUtility;
  final int cascadeUtility;
  final int altPlacements;
}

_PieceFeatures _evaluatePieceFeatures({
  required GameState settled,
  required int fillOfferIndex,
  required Piece piece,
  required PracticeDynamicFunSupply supply,
  required DfdMath fp,
  bool sharedPattern = false,
  bool finalPattern = false,
}) {
  final probeOffers = [
    for (var o = 0; o < settled.offers.length; o++)
      if (o == fillOfferIndex) OfferLive(piece) else settled.offers[o],
  ];
  final probe = GameState._(
    rulesVersion: settled.rulesVersion,
    boardSize: settled.boardSize,
    moveLimit: settled.moveLimit,
    blocked: settled.blocked,
    cells: settled.cells,
    offers: probeOffers,
    futurePieces: settled.futurePieces,
    turnsUsed: settled.turnsUsed,
    score: settled.score,
    status: GameStatus.inProgress,
    terminalReason: null,
  );

  var legal = 0;
  var clearSlots = 0;
  var combo2 = 0;
  var combo3 = 0;
  var bestCombo = 0;
  var bestCascade = 0;
  var bestImmediate = 0;
  var bestSetup = 0;
  var crossColor = 0;
  var meaningful = 0;

  for (var row = 0; row < probe.boardSize; row++) {
    for (var col = 0; col < probe.boardSize; col++) {
      if (probe.blocked.any((b) => b.row == row && b.column == col)) continue;
      if (probe.cells[row][col] != null) continue;
      final move = Move(
        offerIndex: fillOfferIndex,
        tap: Coordinate(row: row, column: col),
      );
      final result = finalPattern
          ? applyFinalPatternProbeMove(probe, move)
          : sharedPattern
          ? applySharedPatternProbeMove(probe, move)
          : applyMove(probe, move);
      if (result is! MoveApplied) continue;
      legal += 1;
      final combo = result.comboCount;
      // Generator-only capped log utility; does not alter displayed combo.
      final g = _cappedComboUtilityMilli(combo, fp);
      final immediate = g + result.cascadeDepth * 80 + result.scoreDelta ~/ 80;
      if (immediate > bestImmediate) bestImmediate = immediate;
      if (combo > bestCombo) bestCombo = combo;
      if (result.cascadeDepth > bestCascade) bestCascade = result.cascadeDepth;
      if (combo >= 1) {
        clearSlots += 1;
        meaningful += 1;
      }
      if (combo >= 2) combo2 += 1;
      if (combo >= 3) combo3 += 1;
      if (result.cascadeDepth >= 2) crossColor += 1;
      final setup = _setupPotential(before: probe, after: result.finalState);
      if (setup > bestSetup) bestSetup = setup;
      if (setup >= 4 && combo == 0) meaningful += 1;
    }
  }

  final action = _clampMilli(
    clearSlots * 40 + combo2 * 80 + combo3 * 120 + bestImmediate ~/ 2,
  );
  final setup = _clampMilli(
    bestSetup * 35 + (legal > 0 && clearSlots == 0 ? 120 : 0),
  );
  final directional = _clampMilli(
    bestCascade * 150 + crossColor * 100 + combo2 * 40,
  );
  final choice = _clampMilli(meaningful * 60 + legal * 8);
  final boardPotential = _clampMilli(
    _shapeBoardPotential(settled, piece.shape) + legal * 5,
  );

  return _PieceFeatures(
    piece: piece,
    legal: legal,
    actionValue: action,
    setupValue: setup,
    directionalValue: directional,
    strategicChoiceValue: choice,
    boardPotential: boardPotential,
    immediateClear: clearSlots > 0,
    comboUtility: _cappedComboUtilityMilli(bestCombo, fp),
    cascadeUtility: _clampMilli(bestCascade * 200),
    altPlacements: meaningful,
  );
}

int _cappedComboUtilityMilli(int k, DfdMath fp) {
  final capped = k < 0 ? 0 : (k > 5 ? 5 : k);
  // g(k) = ln(1+min(k,5)) / ln(6) → milli
  return fp.comboUtilityMilli(capped);
}

int _shapeBoardPotential(GameState state, Shape shape) {
  final counts = _shapeCounts(state);
  final playable = state.boardSize * state.boardSize - state.blocked.length;
  final n = counts[shape] ?? 0;
  // Density contribution — not proof of a match.
  final density = playable <= 0 ? 0 : (n * kDynFunScale) ~/ playable;
  final near = _nearMatchScore(state, shape);
  return _clampMilli(density ~/ 2 + near);
}

Map<Shape, int> _shapeCounts(GameState state) {
  final counts = <Shape, int>{for (final s in _shapes) s: 0};
  for (final row in state.cells) {
    for (final cell in row) {
      if (cell != null) {
        counts[cell.shape] = (counts[cell.shape] ?? 0) + 1;
      }
    }
  }
  return counts;
}

int _nearMatchScore(GameState state, Shape shape) {
  final cells = state.cells;
  final size = state.boardSize;
  var score = 0;
  for (var row = 0; row < size; row++) {
    for (var col = 0; col < size - 1; col++) {
      final a = cells[row][col];
      final b = cells[row][col + 1];
      if (a?.shape == shape && b?.shape == shape) {
        if (col > 0 && cells[row][col - 1] == null) score += 3;
        if (col + 2 < size && cells[row][col + 2] == null) score += 3;
        score += 1;
      }
    }
  }
  for (var col = 0; col < size; col++) {
    for (var row = 0; row < size - 1; row++) {
      final a = cells[row][col];
      final b = cells[row + 1][col];
      if (a?.shape == shape && b?.shape == shape) {
        if (row > 0 && cells[row - 1][col] == null) score += 3;
        if (row + 2 < size && cells[row + 2][col] == null) score += 3;
        score += 1;
      }
    }
  }
  return score * 20;
}

int _occupiedRegularCount(GameState state) {
  var n = 0;
  for (final row in state.cells) {
    for (final cell in row) {
      if (cell != null) n += 1;
    }
  }
  return n;
}

double _occupancyRatio(GameState state) {
  final playable = state.boardSize * state.boardSize - state.blocked.length;
  if (playable <= 0) return 0;
  return _occupiedRegularCount(state) / playable;
}

DynamicFunCategoryWeights _adaptCategoryWeights(GameState settled) {
  final occ = _occupancyRatio(settled);
  var action = DynamicFunCategoryWeights.baseline.action;
  var setup = DynamicFunCategoryWeights.baseline.setup;
  var surprise = DynamicFunCategoryWeights.baseline.surprise;
  var freedom = DynamicFunCategoryWeights.baseline.freedom;
  if (occ < 0.35) {
    // Sparse: rebuild / setup.
    setup += 12;
    action -= 6;
    freedom += 2;
    surprise -= 4;
  } else if (occ > 0.65) {
    // Crowded: clear / recover space.
    action += 12;
    setup -= 8;
    surprise += 2;
    freedom -= 4;
  }
  return DynamicFunCategoryWeights(
    action: action.clamp(5, 60),
    setup: setup.clamp(5, 60),
    surprise: surprise.clamp(5, 40),
    freedom: freedom.clamp(5, 40),
  ).normalized();
}

int _recentRepetitionCostMilli(Shape shape, List<Shape> recent, DfdMath fp) {
  if (recent.isEmpty) return 0;
  var cost = 0.0;
  var norm = 0.0;
  for (var age = 0; age < recent.length; age++) {
    final shapeAt = recent[recent.length - 1 - age];
    final w = fp.fatigueWeight(age);
    norm += w;
    if (shapeAt == shape) cost += w;
  }
  if (norm <= 0) return 0;
  return _clampMilli(((cost / norm) * kDynFunScale).round());
}

Map<Shape, int> _colorUtilities({
  required GameState settled,
  required PracticeDynamicFunSupply supply,
  required List<_PieceFeatures> features,
  required DfdMath fp,
}) {
  final counts = _shapeCounts(settled);
  final playable = math.max(
    1,
    settled.boardSize * settled.boardSize - settled.blocked.length,
  );
  final offerShapes = <Shape>{
    for (final o in settled.offers)
      if (o is OfferLive) o.piece.shape,
  };
  final cw = DynamicFunColorWeights.baseline;

  // Aggregate strategic opportunity per shape from remaining inventory.
  final strategic = <Shape, int>{for (final s in _shapes) s: 0};
  final available = <Shape>{};
  for (final f in features) {
    available.add(f.piece.shape);
    final s = f.piece.shape;
    final v = (f.actionValue + f.setupValue + f.strategicChoiceValue) ~/ 3;
    if (v > (strategic[s] ?? 0)) strategic[s] = v;
  }

  final utils = <Shape, int>{};
  for (final shape in _shapes) {
    if (!available.contains(shape)) {
      utils[shape] = 0;
      continue;
    }
    final dens = ((counts[shape] ?? 0) * kDynFunScale) ~/ playable;
    final fatigue = _recentRepetitionCostMilli(shape, supply.recentShapes, fp);
    final underrep = kDynFunScale - fatigue;
    final offerDiv = offerShapes.contains(shape) ? 200 : 800;
    final exploration = 500; // flat stochastic slot; softmax adds ε

    // Soft rotation: when densities comparable and both strategic, boost underrep.
    var rotationBoost = underrep;
    for (final other in _shapes) {
      if (other == shape || !available.contains(other)) continue;
      final dSelf = counts[shape] ?? 0;
      final dOther = counts[other] ?? 0;
      if ((dSelf - dOther).abs() <= kDynamicFunDensityComparability) {
        final sSelf = strategic[shape] ?? 0;
        final sOther = strategic[other] ?? 0;
        if (sSelf >= 80 && sOther >= 80) {
          // Comparable opportunity → prefer recently underrepresented.
          if (fatigue >
              _recentRepetitionCostMilli(other, supply.recentShapes, fp)) {
            rotationBoost = (rotationBoost * 6) ~/ 5;
          }
        }
      }
    }

    final u =
        (cw.strategic * (strategic[shape] ?? 0) +
            cw.rotation * rotationBoost +
            cw.density * dens +
            cw.offerDiversity * offerDiv +
            cw.exploration * exploration) ~/
        100;
    utils[shape] = _clampMilli(u);
  }
  return utils;
}

({List<int> weights, int entropyMilli, bool fellBack})
_computeSelectionWeights({
  required GameState settled,
  required PracticeDynamicFunSupply supply,
  required List<_PieceFeatures> features,
  required DfdMath fp,
}) {
  final n = features.length;
  if (n == 0) {
    return (weights: const <int>[], entropyMilli: 0, fellBack: true);
  }
  if (n == 1) {
    return (weights: const [1], entropyMilli: 0, fellBack: false);
  }

  final difficulty = switch (settled.boardSize) {
    5 => DifficultyProfile.easy,
    6 => DifficultyProfile.medium,
    _ => DifficultyProfile.hard,
  };
  final baseParams = DynamicFunDifficultyParams.of(difficulty);

  switch (supply.ablation) {
    case DynamicFunAblation.uniformPool:
      final w = List<int>.filled(n, 1);
      return (
        weights: w,
        entropyMilli: _normalizedEntropyMilli(w, fp),
        fellBack: false,
      );
    case DynamicFunAblation.poolColor:
      return _weightsWithEntropySoftening(
        settled: settled,
        supply: supply,
        features: features,
        params: baseParams,
        directionAware: false,
        funAware: false,
        fp: fp,
      );
    case DynamicFunAblation.poolColorDirection:
      return _weightsWithEntropySoftening(
        settled: settled,
        supply: supply,
        features: features,
        params: baseParams,
        directionAware: true,
        funAware: false,
        fp: fp,
      );
    case DynamicFunAblation.full:
      return _weightsWithEntropySoftening(
        settled: settled,
        supply: supply,
        features: features,
        params: baseParams,
        directionAware: true,
        funAware: true,
        fp: fp,
      );
  }
}

({List<int> weights, int entropyMilli, bool fellBack})
_weightsWithEntropySoftening({
  required GameState settled,
  required PracticeDynamicFunSupply supply,
  required List<_PieceFeatures> features,
  required DynamicFunDifficultyParams params,
  required bool directionAware,
  required bool funAware,
  required DfdMath fp,
}) {
  final first = _hierarchicalColorWeights(
    settled: settled,
    supply: supply,
    features: features,
    params: params,
    directionAware: directionAware,
    funAware: funAware,
    fp: fp,
  );
  final softer = _maybeSoftenBeta(params, first.entropyMilli);
  if (identical(softer, params) || softer.betaMilli == params.betaMilli) {
    return first;
  }
  return _hierarchicalColorWeights(
    settled: settled,
    supply: supply,
    features: features,
    params: softer,
    directionAware: directionAware,
    funAware: funAware,
    fp: fp,
  );
}

({List<int> weights, int entropyMilli, bool fellBack})
_hierarchicalColorWeights({
  required GameState settled,
  required PracticeDynamicFunSupply supply,
  required List<_PieceFeatures> features,
  required DynamicFunDifficultyParams params,
  required bool directionAware,
  required bool funAware,
  required DfdMath fp,
}) {
  final n = features.length;
  final colorU = _colorUtilities(
    settled: settled,
    supply: supply,
    features: features,
    fp: fp,
  );
  final cats = _adaptCategoryWeights(settled);

  // Softmax over shapes present in remaining pool.
  final shapeList = <Shape>[
    for (final s in _shapes)
      if (features.any((f) => f.piece.shape == s)) s,
  ];
  final shapeScores = <int>[for (final s in shapeList) colorU[s] ?? 0];
  var shapeP = _softmaxMilli(shapeScores, params.betaMilli, fp);

  // Piece utilities.
  final pieceU = <int>[];
  for (final f in features) {
    if (!funAware && !directionAware) {
      pieceU.add(500);
      continue;
    }
    if (!funAware && directionAware) {
      pieceU.add(
        _clampMilli(
          (f.directionalValue * 40 +
                  f.actionValue * 30 +
                  f.setupValue * 20 +
                  f.strategicChoiceValue * 10) ~/
              100,
        ),
      );
      continue;
    }
    // Full Fun Director mixture.
    final diversity =
        kDynFunScale -
        _recentRepetitionCostMilli(f.piece.shape, supply.recentShapes, fp);
    final u =
        (cats.action * f.actionValue +
            cats.setup * f.setupValue +
            cats.surprise * f.directionalValue +
            cats.freedom * 400 +
            15 * diversity +
            10 * f.strategicChoiceValue +
            8 * f.boardPotential -
            20 *
                _recentRepetitionCostMilli(
                  f.piece.shape,
                  supply.recentShapes,
                  fp,
                )) ~/
        100;
    pieceU.add(_clampMilli(u));
  }

  // Conditional direction probs within shape, then joint.
  final joint = List<int>.filled(n, 0);
  for (final shape in shapeList) {
    final idxs = <int>[
      for (var i = 0; i < n; i++)
        if (features[i].piece.shape == shape) i,
    ];
    final shapeIndex = shapeList.indexOf(shape);
    final pShape = shapeP[shapeIndex];
    if (idxs.isEmpty) continue;
    List<int> dirP;
    if (!directionAware && !funAware) {
      dirP = List<int>.filled(idxs.length, kDynFunScale ~/ idxs.length);
      // Fix remainder.
      var sum = dirP.fold<int>(0, (a, b) => a + b);
      dirP[0] += kDynFunScale - sum;
    } else {
      final scores = [for (final i in idxs) pieceU[i]];
      dirP = _softmaxMilli(scores, params.betaMilli, fp);
    }
    for (var j = 0; j < idxs.length; j++) {
      joint[idxs[j]] = (pShape * dirP[j]) ~/ kDynFunScale;
    }
  }

  // Epsilon-uniform over remaining pool.
  final eps = params.epsilonMilli;
  final uniform = kDynFunScale ~/ n;
  var mixed = <int>[
    for (var i = 0; i < n; i++)
      (((kDynFunScale - eps) * joint[i]) ~/ kDynFunScale) +
          ((eps * uniform) ~/ kDynFunScale),
  ];
  // Ensure every remaining piece has nonzero weight.
  for (var i = 0; i < n; i++) {
    if (mixed[i] < 1) mixed[i] = 1;
  }

  // Entropy concentration control: soften beta at most once (bounded).
  final entropy = _normalizedEntropyMilli(mixed, fp);
  return (weights: mixed, entropyMilli: entropy, fellBack: false);
}

/// Softens beta when normalized entropy is far below target (bounded).
DynamicFunDifficultyParams _maybeSoftenBeta(
  DynamicFunDifficultyParams params,
  int entropyMilli,
) {
  if (entropyMilli >= params.entropyTargetMilli - 150) return params;
  if (params.betaMilli <= 800) return params;
  return DynamicFunDifficultyParams(
    betaMilli: (params.betaMilli * 3) ~/ 4,
    epsilonMilli: params.epsilonMilli,
    entropyTargetMilli: params.entropyTargetMilli,
  );
}

List<int> _softmaxMilli(List<int> scores, int betaMilli, DfdMath fp) {
  if (scores.isEmpty) return const [];
  if (scores.length == 1) return [kDynFunScale];
  final beta = betaMilli / kDynFunScale;
  // Stabilize: subtract max score.
  var maxS = scores.first;
  for (final s in scores) {
    if (s > maxS) maxS = s;
  }
  final exps = <double>[
    for (final s in scores) fp.exp(beta * ((s - maxS) / kDynFunScale)),
  ];
  var sum = 0.0;
  for (final e in exps) {
    sum += e;
  }
  if (sum <= 0) {
    return List<int>.filled(scores.length, kDynFunScale ~/ scores.length);
  }
  final out = <int>[
    for (final e in exps) math.max(1, ((e / sum) * kDynFunScale).round()),
  ];
  // Renormalize to exact kDynFunScale.
  var total = out.fold<int>(0, (a, b) => a + b);
  final drift = kDynFunScale - total;
  out[0] = (out[0] + drift).clamp(1, kDynFunScale);
  return out;
}

int _normalizedEntropyMilli(List<int> weights, DfdMath fp) {
  final n = weights.length;
  if (n <= 1) return 0;
  final total = weights.fold<int>(0, (a, b) => a + b);
  if (total <= 0) return 0;
  var h = 0.0;
  for (final w in weights) {
    if (w <= 0) continue;
    final p = w / total;
    h -= p * (fp.log(p) / math.ln2);
  }
  final hMax = fp.log(n.toDouble()) / math.ln2;
  if (hMax <= 0) return 0;
  return _clampMilli(((h / hMax) * kDynFunScale).round());
}

int _sampleWeighted(List<int> weights, Pcg32 rng) {
  final total = weights.fold<int>(0, (a, b) => a + b);
  if (total <= 0) return rng.randBound(weights.length);
  var roll = rng.randBound(total);
  for (var i = 0; i < weights.length; i++) {
    roll -= weights[i];
    if (roll < 0) return i;
  }
  return weights.length - 1;
}

int _clampMilli(int v) {
  if (v < 0) return 0;
  if (v > kDynFunScale) return kDynFunScale;
  return v;
}
