part of '../puzzle_duel_rules.dart';

/// Practice adaptive-supply generator (Phase 1B remediation candidate C).
///
/// Preserves [kPracticeComboGeneratorV1] as the fixed-supply baseline (B).
const String kPracticeAdaptiveGeneratorV1 =
    'gen-001.practice-combo.adaptive.v1';

const String kPracticeAdaptiveBalanceV1 = 'practice.combo.adaptive.balance.v1';

/// Dense + setup-weighted adaptive variant (candidate D).
const String kPracticeAdaptiveDenseGeneratorV1 =
    'gen-001.practice-combo.adaptive-dense.v1';

const String kPracticeAdaptiveDenseBalanceV1 =
    'practice.combo.adaptive-dense.balance.v1';

/// Selection mixture / board density for adaptive Practice.
enum PracticeAdaptiveVariant {
  /// Candidate C: same occupancy as fixed Phase 1B, adaptive replenishment.
  standard,

  /// Candidate D: denser boards + stronger setup weight in replenishment.
  denseSetup,
}

/// Mix weights for non-greedy offer picks (top / 2nd / 3rd), summing to 100.
final class PracticeAdaptiveMix {
  const PracticeAdaptiveMix({
    required this.topWeight,
    required this.secondWeight,
    required this.thirdWeight,
    required this.setupWeight,
  });

  final int topWeight;
  final int secondWeight;
  final int thirdWeight;

  /// Extra score weight for near-match setup potential (0–100 scale).
  final int setupWeight;

  static const standard = PracticeAdaptiveMix(
    topWeight: 50,
    secondWeight: 30,
    thirdWeight: 20,
    setupWeight: 35,
  );

  static const denseSetup = PracticeAdaptiveMix(
    topWeight: 40,
    secondWeight: 35,
    thirdWeight: 25,
    setupWeight: 55,
  );

  static PracticeAdaptiveMix of(PracticeAdaptiveVariant variant) {
    return switch (variant) {
      PracticeAdaptiveVariant.standard => standard,
      PracticeAdaptiveVariant.denseSetup => denseSetup,
    };
  }
}

/// Dense occupancy overlay for candidate D (specials still 0).
final class PracticeAdaptiveDenseProfile {
  const PracticeAdaptiveDenseProfile._();

  static PracticeComboBalanceProfile of(DifficultyProfile difficulty) {
    final base = PracticeComboBalanceProfile.of(difficulty);
    return PracticeComboBalanceProfile(
      difficulty: difficulty,
      boardSize: base.boardSize,
      moveLimit: base.moveLimit,
      obstacleCount: base.obstacleCount,
      occupiedCount: switch (difficulty) {
        DifficultyProfile.easy => 12,
        DifficultyProfile.medium => 17,
        DifficultyProfile.hard => 20,
      },
    );
  }
}

/// Metrics from one adaptive replenishment decision.
final class PracticeAdaptiveReplenishStats {
  const PracticeAdaptiveReplenishStats({
    required this.candidatesEvaluated,
    required this.rejectedZeroLegal,
    required this.selectedRank,
    required this.latencyUs,
    required this.fellBackToUniform,
  });

  final int candidatesEvaluated;
  final int rejectedZeroLegal;
  final int selectedRank;
  final int latencyUs;
  final bool fellBackToUniform;
}

/// Result of [generatePracticeAdaptiveChallenge].
sealed class PracticeAdaptiveGenerationResult {
  const PracticeAdaptiveGenerationResult();
}

final class PracticeAdaptiveGenerationFailure
    extends PracticeAdaptiveGenerationResult {
  const PracticeAdaptiveGenerationFailure(this.code);

  final ChallengeGenerationError code;
}

final class PracticeAdaptiveChallenge extends PracticeAdaptiveGenerationResult {
  PracticeAdaptiveChallenge({
    required this.seed,
    required this.profile,
    required this.balance,
    required this.state,
    required this.generatorVersion,
    required this.balanceLabel,
    required this.variant,
    required this.candidateAttempts,
    required this.selectedScore,
    required this.candidateIndex,
  });

  final int seed;
  final DifficultyProfile profile;
  final PracticeComboBalanceProfile balance;
  final GameState state;
  final String generatorVersion;
  final String balanceLabel;
  final PracticeAdaptiveVariant variant;
  final int candidateAttempts;
  final int selectedScore;
  final int candidateIndex;
}

/// Deterministic initial board for adaptive Practice (fixed placeholders in
/// [GameState.futurePieces]; live replenishment overrides via
/// [applyPracticeAdaptiveMove]).
PracticeAdaptiveGenerationResult generatePracticeAdaptiveChallenge({
  required DifficultyProfile difficulty,
  required int seed,
  PracticeAdaptiveVariant variant = PracticeAdaptiveVariant.standard,
  int maxBoardAttempts = 256,
  int maxCandidates = 8,
  int legalProbeBudget = 120,
}) {
  if (seed < 0 ||
      seed > 4294967295 ||
      maxBoardAttempts < 1 ||
      maxCandidates < 1) {
    return const PracticeAdaptiveGenerationFailure(
      ChallengeGenerationError.invalidConfig,
    );
  }

  final balance = variant == PracticeAdaptiveVariant.denseSetup
      ? PracticeAdaptiveDenseProfile.of(difficulty)
      : PracticeComboBalanceProfile.of(difficulty);
  final domain = Pcg32()..seed32(_adaptiveDomainSeed(seed, variant));
  PracticeAdaptiveChallenge? best;
  var attempts = 0;

  for (var i = 0; i < maxCandidates && attempts < maxBoardAttempts; i++) {
    final built = _buildAdaptiveCandidate(
      domain: domain,
      balance: balance,
      maxAttempts: maxBoardAttempts - attempts,
    );
    attempts += built.attempts;
    final state = built.state;
    if (state == null) continue;
    final score = _scoreInitialBoard(
      state: state,
      legalProbeBudget: legalProbeBudget,
      probeRng: Pcg32()..seed32(_adaptiveProbeSeed(seed, i, variant)),
    );
    final challenge = PracticeAdaptiveChallenge(
      seed: seed,
      profile: difficulty,
      balance: balance,
      state: state,
      generatorVersion: variant == PracticeAdaptiveVariant.denseSetup
          ? kPracticeAdaptiveDenseGeneratorV1
          : kPracticeAdaptiveGeneratorV1,
      balanceLabel: variant == PracticeAdaptiveVariant.denseSetup
          ? kPracticeAdaptiveDenseBalanceV1
          : kPracticeAdaptiveBalanceV1,
      variant: variant,
      candidateAttempts: attempts,
      selectedScore: score,
      candidateIndex: i,
    );
    if (best == null ||
        score > best.selectedScore ||
        (score == best.selectedScore && i < best.candidateIndex)) {
      best = challenge;
    }
  }

  if (best != null) return best;
  return const PracticeAdaptiveGenerationFailure(
    ChallengeGenerationError.generationExhausted,
  );
}

/// Authoritative Practice move + adaptive offer replenishment.
///
/// Uses [applyMove] for placement/cascade/score, then replaces **only** the
/// consumed offer slot using a bounded deterministic policy over the settled
/// board. Simulation and gameplay must both call this for adaptive identities.
MoveResult applyPracticeAdaptiveMove(
  GameState state,
  Move move, {
  required int sessionSeed,
  PracticeAdaptiveVariant variant = PracticeAdaptiveVariant.standard,
  void Function(PracticeAdaptiveReplenishStats stats)? onReplenishStats,
}) {
  final result = applyMove(state, move);
  if (result is! MoveApplied) return result;

  final applied = result;
  final fillIndex = move.offerIndex;
  final after = applied.finalState;

  // Preserve untouched offer slots.
  for (var i = 0; i < state.offers.length; i++) {
    if (i == fillIndex) continue;
    if (after.offers[i] != state.offers[i]) {
      return MoveUnsafe(reason: MoveSafety.invalidFinalState, state: state);
    }
  }

  final filled = after.offers[fillIndex];
  if (filled is! OfferLive) {
    // Terminal empty/spent — no adaptive fill.
    return applied;
  }

  final sw = Stopwatch()..start();
  final selection = _selectAdaptivePiece(
    settled: after,
    fillOfferIndex: fillIndex,
    sessionSeed: sessionSeed,
    mix: PracticeAdaptiveMix.of(variant),
    difficulty: _difficultyFromBoard(after),
  );
  sw.stop();

  onReplenishStats?.call(
    PracticeAdaptiveReplenishStats(
      candidatesEvaluated: selection.evaluated,
      rejectedZeroLegal: selection.rejected,
      selectedRank: selection.rank,
      latencyUs: sw.elapsedMicroseconds,
      fellBackToUniform: selection.fellBack,
    ),
  );

  if (selection.piece == filled.piece) {
    return applied;
  }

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
    return MoveApplied(
      landing: applied.landing,
      turnsUsed: applied.turnsUsed,
      scoreDelta: applied.scoreDelta,
      waves: applied.waves,
      finalState: rewritten,
    );
  } on ValidationFailure {
    return MoveUnsafe(reason: MoveSafety.invalidFinalState, state: state);
  } on StateError {
    return MoveUnsafe(reason: MoveSafety.invalidFinalState, state: state);
  }
}

int _adaptiveDomainSeed(int seed, PracticeAdaptiveVariant variant) {
  final salt = variant == PracticeAdaptiveVariant.denseSetup
      ? 0xAD64DE01
      : 0xAD64C001;
  return (seed ^ salt) & 0xFFFFFFFF;
}

int _adaptiveProbeSeed(
  int seed,
  int candidate,
  PracticeAdaptiveVariant variant,
) {
  final salt = variant == PracticeAdaptiveVariant.denseSetup ? 0xDE50 : 0xC0B0;
  return (seed ^ (salt ^ (candidate * 0x9E3779B9))) & 0xFFFFFFFF;
}

({GameState? state, int attempts}) _buildAdaptiveCandidate({
  required Pcg32 domain,
  required PracticeComboBalanceProfile balance,
  required int maxAttempts,
}) {
  // Same board/supply construction as fixed Practice combo, distinct domain.
  return _buildPracticeCandidate(
    domain: domain,
    balance: balance,
    maxAttempts: maxAttempts,
  );
}

DifficultyProfile _difficultyFromBoard(GameState state) {
  return switch (state.boardSize) {
    5 => DifficultyProfile.easy,
    6 => DifficultyProfile.medium,
    _ => DifficultyProfile.hard,
  };
}

final class _AdaptivePick {
  const _AdaptivePick({
    required this.piece,
    required this.rank,
    required this.evaluated,
    required this.rejected,
    required this.fellBack,
  });

  final Piece piece;
  final int rank;
  final int evaluated;
  final int rejected;
  final bool fellBack;
}

_AdaptivePick _selectAdaptivePiece({
  required GameState settled,
  required int fillOfferIndex,
  required int sessionSeed,
  required PracticeAdaptiveMix mix,
  required DifficultyProfile difficulty,
}) {
  final catalog = _regularCatalog();
  final scored = <({Piece piece, int score, int key})>[];
  var rejected = 0;

  for (var i = 0; i < catalog.length; i++) {
    final piece = catalog[i];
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

    final quality = _scoreOfferCandidate(
      probe: probe,
      offerIndex: fillOfferIndex,
      mix: mix,
    );
    if (quality.legal == 0) {
      rejected += 1;
      continue;
    }
    scored.add((piece: piece, score: quality.score, key: i));
  }

  if (scored.isEmpty) {
    // Deterministic uniform fallback among catalog.
    final rng = Pcg32()
      ..seed32(
        _replenishRngSeed(sessionSeed, settled.turnsUsed, fillOfferIndex),
      );
    final piece = catalog[rng.randBound(catalog.length)];
    return _AdaptivePick(
      piece: piece,
      rank: 0,
      evaluated: catalog.length,
      rejected: rejected,
      fellBack: true,
    );
  }

  scored.sort((a, b) {
    final byScore = b.score.compareTo(a.score);
    if (byScore != 0) return byScore;
    return a.key.compareTo(b.key);
  });

  final rng = Pcg32()
    ..seed32(_replenishRngSeed(sessionSeed, settled.turnsUsed, fillOfferIndex));
  final occ = _occupiedRegular(settled);
  final cells = settled.boardSize * settled.boardSize;
  final sparse = occ * 2 < cells;
  final early = settled.turnsUsed * 3 < settled.moveLimit;
  // Early+dense: diversify away from pure greed so mid-game density survives.
  // Sparse/late: prefer top combo-capable stones to restore opportunities.
  var top = mix.topWeight;
  var second = mix.secondWeight;
  var third = mix.thirdWeight;
  if (early && !sparse) {
    top -= 15;
    second += 8;
    third += 7;
  } else if (sparse) {
    top += 15;
    second -= 8;
    third -= 7;
  }
  top = switch (difficulty) {
    DifficultyProfile.easy => top + 8,
    DifficultyProfile.medium => top,
    DifficultyProfile.hard => top - 8,
  };
  top = top.clamp(20, 80);
  second = second.clamp(10, 50);
  third = (100 - top - second).clamp(5, 50);
  final roll = rng.randBound(top + second + third);
  var rank = 0;
  if (roll >= top && scored.length > 1) rank = 1;
  if (roll >= top + second && scored.length > 2) rank = 2;
  return _AdaptivePick(
    piece: scored[rank].piece,
    rank: rank,
    evaluated: catalog.length,
    rejected: rejected,
    fellBack: false,
  );
}

int _replenishRngSeed(int sessionSeed, int turnsUsed, int offerIndex) {
  return (sessionSeed ^
          0xA0715E00 ^
          (turnsUsed * 0x9E3779B9) ^
          (offerIndex * 0x85EBCA6B)) &
      0xFFFFFFFF;
}

List<Piece> _regularCatalog() {
  return [
    for (final shape in _shapes)
      for (final direction in _directions)
        Piece(shape: shape, direction: direction),
  ];
}

({int score, int legal}) _scoreOfferCandidate({
  required GameState probe,
  required int offerIndex,
  required PracticeAdaptiveMix mix,
}) {
  var legal = 0;
  var bestImmediate = 0;
  var bestSetup = 0;
  var clearCount = 0;
  var combo2Slots = 0;
  var combo3Slots = 0;
  var bestCombo = 0;

  for (var row = 0; row < probe.boardSize; row++) {
    for (var col = 0; col < probe.boardSize; col++) {
      if (probe.blocked.any((b) => b.row == row && b.column == col)) continue;
      if (probe.cells[row][col] != null) continue;
      final result = applyMove(
        probe,
        Move(
          offerIndex: offerIndex,
          tap: Coordinate(row: row, column: col),
        ),
      );
      if (result is! MoveApplied) continue;
      legal += 1;
      final immediate =
          result.comboCount * 120 +
          result.cascadeDepth * 30 +
          result.scoreDelta ~/ 40;
      if (immediate > bestImmediate) bestImmediate = immediate;
      if (result.comboCount > bestCombo) bestCombo = result.comboCount;
      if (result.comboCount >= 1) clearCount += 1;
      if (result.comboCount >= 2) combo2Slots += 1;
      if (result.comboCount >= 3) combo3Slots += 1;
      final setup = _setupPotential(before: probe, after: result.finalState);
      if (setup > bestSetup) bestSetup = setup;
    }
  }

  if (legal == 0) return (score: -1000, legal: 0);

  final occ = _occupiedRegular(probe);
  final cells = probe.boardSize * probe.boardSize;
  final sparse = occ * 2 < cells;
  // Sparse boards: prioritize stones that restore multi-group / cascade chances.
  final restore = sparse
      ? combo2Slots * 80 + combo3Slots * 120 + bestCombo * 60
      : combo2Slots * 40 + combo3Slots * 60 + bestCombo * 30;
  final score =
      bestImmediate +
      (bestSetup * mix.setupWeight) ~/ 8 +
      clearCount * 4 +
      restore +
      legal;
  return (score: score, legal: legal);
}

int _occupiedRegular(GameState state) {
  var n = 0;
  for (final row in state.cells) {
    for (final cell in row) {
      if (cell != null) n += 1;
    }
  }
  return n;
}

/// Near-match / directional setup heuristic on the settled board (no hidden
/// future supply). Counts shape runs of length 2 and empty extensions.
int _setupPotential({required GameState before, required GameState after}) {
  final cells = after.cells;
  final size = after.boardSize;
  var score = 0;
  // Horizontal pairs.
  for (var row = 0; row < size; row++) {
    for (var col = 0; col < size - 1; col++) {
      final a = cells[row][col];
      final b = cells[row][col + 1];
      if (a == null || b == null || a.shape != b.shape) continue;
      // Extension empties.
      if (col > 0 && cells[row][col - 1] == null) score += 2;
      if (col + 2 < size && cells[row][col + 2] == null) score += 2;
      // Length-2 only (not already a match of 3+).
      final leftMore =
          col > 0 &&
          cells[row][col - 1] != null &&
          cells[row][col - 1]!.shape == a.shape;
      final rightMore =
          col + 2 < size &&
          cells[row][col + 2] != null &&
          cells[row][col + 2]!.shape == a.shape;
      if (!leftMore && !rightMore) score += 1;
    }
  }
  // Vertical pairs.
  for (var col = 0; col < size; col++) {
    for (var row = 0; row < size - 1; row++) {
      final a = cells[row][col];
      final b = cells[row + 1][col];
      if (a == null || b == null || a.shape != b.shape) continue;
      if (row > 0 && cells[row - 1][col] == null) score += 2;
      if (row + 2 < size && cells[row + 2][col] == null) score += 2;
      final upMore =
          row > 0 &&
          cells[row - 1][col] != null &&
          cells[row - 1][col]!.shape == a.shape;
      final downMore =
          row + 2 < size &&
          cells[row + 2][col] != null &&
          cells[row + 2][col]!.shape == a.shape;
      if (!upMore && !downMore) score += 1;
    }
  }
  // Reward keeping playable empties vs dead full boards.
  final empty = _emptyPlayable(after.cells, after.blocked);
  if (empty >= 3) score += 1;
  // Slight preference for improving over the pre-move near-match density.
  final beforePairs = _pairCount(before.cells);
  final afterPairs = _pairCount(after.cells);
  if (afterPairs > beforePairs) score += 3;
  return score;
}

int _pairCount(List<List<Piece?>> cells) {
  final size = cells.length;
  var n = 0;
  for (var row = 0; row < size; row++) {
    for (var col = 0; col < size - 1; col++) {
      final a = cells[row][col];
      final b = cells[row][col + 1];
      if (a != null && b != null && a.shape == b.shape) n += 1;
    }
  }
  for (var col = 0; col < size; col++) {
    for (var row = 0; row < size - 1; row++) {
      final a = cells[row][col];
      final b = cells[row + 1][col];
      if (a != null && b != null && a.shape == b.shape) n += 1;
    }
  }
  return n;
}
