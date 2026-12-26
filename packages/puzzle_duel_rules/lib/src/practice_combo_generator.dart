part of '../puzzle_duel_rules.dart';

/// Practice-only combo-friendly generator identity (Phase 1B).
///
/// Not registered on [GeneratorVersion] so `gen-001.v1` remain byte-stable.
const String kPracticeComboGeneratorV1 = 'gen-001.practice-combo.v1';

/// Practice balance label for record isolation.
const String kPracticeComboBalanceV1 = 'practice.combo.balance.v1';

/// Candidate Practice balance profile (specials/bonus excluded).
final class PracticeComboBalanceProfile {
  const PracticeComboBalanceProfile({
    required this.difficulty,
    required this.boardSize,
    required this.moveLimit,
    required this.obstacleCount,
    required this.occupiedCount,
  });

  final DifficultyProfile difficulty;
  final int boardSize;
  final int moveLimit;
  final int obstacleCount;
  final int occupiedCount;

  static const easy = PracticeComboBalanceProfile(
    difficulty: DifficultyProfile.easy,
    boardSize: 5,
    moveLimit: 25,
    obstacleCount: 1,
    occupiedCount: 10,
  );

  static const medium = PracticeComboBalanceProfile(
    difficulty: DifficultyProfile.medium,
    boardSize: 6,
    moveLimit: 22,
    obstacleCount: 2,
    occupiedCount: 15,
  );

  static const hard = PracticeComboBalanceProfile(
    difficulty: DifficultyProfile.hard,
    boardSize: 7,
    moveLimit: 20,
    obstacleCount: 4,
    occupiedCount: 22,
  );

  static PracticeComboBalanceProfile of(DifficultyProfile difficulty) {
    return switch (difficulty) {
      DifficultyProfile.easy => easy,
      DifficultyProfile.medium => medium,
      DifficultyProfile.hard => hard,
    };
  }
}

/// Result of [generatePracticeComboChallenge].
sealed class PracticeComboGenerationResult {
  const PracticeComboGenerationResult();
}

final class PracticeComboGenerationFailure
    extends PracticeComboGenerationResult {
  const PracticeComboGenerationFailure(this.code);

  final ChallengeGenerationError code;
}

final class PracticeComboChallenge extends PracticeComboGenerationResult {
  PracticeComboChallenge({
    required this.seed,
    required this.profile,
    required this.balance,
    required this.state,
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
  final String generatorVersion;
  final String balanceLabel;
  final int candidateAttempts;
  final int selectedScore;
  final int candidateIndex;
}

/// Deterministic Practice-only board/offer generation without specials.
///
/// Uses authoritative [applyMove] probes to prefer boards with first-move
/// multi-group / multi-wave opportunities. Falls back to the first valid board
/// when no candidate scores above the floor.
PracticeComboGenerationResult generatePracticeComboChallenge({
  required DifficultyProfile difficulty,
  required int seed,
  int maxBoardAttempts = 256,
  int maxCandidates = 8,
  int legalProbeBudget = 120,
}) {
  if (seed < 0 ||
      seed > 4294967295 ||
      maxBoardAttempts < 1 ||
      maxCandidates < 1) {
    return const PracticeComboGenerationFailure(
      ChallengeGenerationError.invalidConfig,
    );
  }
  final balance = PracticeComboBalanceProfile.of(difficulty);
  final domain = Pcg32()..seed32(_practiceDomainSeed(seed));
  PracticeComboChallenge? best;
  var attempts = 0;

  for (var i = 0; i < maxCandidates && attempts < maxBoardAttempts; i++) {
    final built = _buildPracticeCandidate(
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
      probeRng: Pcg32()..seed32(_practiceProbeSeed(seed, i)),
    );
    final challenge = PracticeComboChallenge(
      seed: seed,
      profile: difficulty,
      balance: balance,
      state: state,
      generatorVersion: kPracticeComboGeneratorV1,
      balanceLabel: kPracticeComboBalanceV1,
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
  return const PracticeComboGenerationFailure(
    ChallengeGenerationError.generationExhausted,
  );
}

int _practiceDomainSeed(int seed) {
  // Distinct domain from gen-001.v1 / gen-001.v2 salts.
  return (seed ^ 0xC064B001) & 0xFFFFFFFF;
}

int _practiceProbeSeed(int seed, int candidate) {
  return (seed ^ (0xA11CE ^ (candidate * 0x9E3779B9))) & 0xFFFFFFFF;
}

({GameState? state, int attempts}) _buildPracticeCandidate({
  required Pcg32 domain,
  required PracticeComboBalanceProfile balance,
  required int maxAttempts,
}) {
  var attempts = 0;
  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    attempts += 1;
    final board = _tryBuildBoard(
      rng: domain,
      boardSize: balance.boardSize,
      obstacleCount: balance.obstacleCount,
      occupiedCount: balance.occupiedCount,
    );
    if (board == null) continue;

    final supplyLength = balance.moveLimit + 2;
    final supply = <Piece>[
      for (var index = 0; index < supplyLength; index++) _drawPiece(domain),
    ];
    final offers = List<OfferSlot>.unmodifiable([
      for (final piece in supply.sublist(0, 3)) OfferLive(piece),
    ]);
    final future = List<Piece>.unmodifiable(supply.sublist(3));
    final state = GameState._(
      rulesVersion: RulesVersion.core001V2,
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
    return (state: state, attempts: attempts);
  }
  return (state: null, attempts: attempts);
}

int _scoreInitialBoard({
  required GameState state,
  required int legalProbeBudget,
  required Pcg32 probeRng,
  bool sharedPattern = false,
  bool finalPattern = false,
}) {
  var score = 0;
  var probed = 0;
  var legal = 0;
  var clearAny = 0;
  var combo2 = 0;
  var combo3 = 0;
  var combo5 = 0;
  for (var offer = 0; offer < 3 && probed < legalProbeBudget; offer++) {
    if (!state.offers[offer].isSelectable) continue;
    for (
      var row = 0;
      row < state.boardSize && probed < legalProbeBudget;
      row++
    ) {
      for (
        var col = 0;
        col < state.boardSize && probed < legalProbeBudget;
        col++
      ) {
        final tap = Coordinate(row: row, column: col);
        if (state.blocked.contains(tap)) continue;
        if (state.cells[row][col] != null) continue;
        probed += 1;
        final move = Move(offerIndex: offer, tap: tap);
        final result = finalPattern
            ? applyFinalPatternProbeMove(state, move)
            : sharedPattern
            ? applySharedPatternProbeMove(state, move)
            : applyMove(state, move);
        if (result is! MoveApplied) continue;
        legal += 1;
        if (result.waves.isEmpty) continue;
        clearAny += 1;
        final combo = result.comboCount;
        if (combo >= 2) combo2 += 1;
        if (combo >= 3) combo3 += 1;
        if (combo >= 5) combo5 += 1;
        score +=
            combo * 10 + result.cascadeDepth * 3 + result.scoreDelta ~/ 100;
      }
    }
  }
  // Tiny deterministic jitter so equal boards still pick stably by seed.
  score += probeRng.randBound(3);
  if (legal == 0) return -1000;
  if (clearAny == 0) score -= 50;
  score += combo2 * 20 + combo3 * 40 + combo5 * 80;
  return score;
}
