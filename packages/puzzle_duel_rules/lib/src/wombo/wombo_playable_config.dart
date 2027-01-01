part of '../../puzzle_duel_rules.dart';

/// How a candidate board is laid out. Scatter keeps the Phase 2 algorithm.
enum WomboGeneratorLayout { scatter, nearGroups, chainGroups }

/// Candidate generator profile. Not a production lock.
final class WomboGeneratorProfile {
  const WomboGeneratorProfile({
    required this.id,
    required this.obstacleCount,
    required this.occupiedCount,
    this.layout = WomboGeneratorLayout.scatter,
    this.nearGroupCount = 0,
    this.minCompletingCells = 0,
    this.minOpportunityRegions = 0,
    this.minLegalEmpties = 0,
  });

  final String id;
  final int obstacleCount;
  final int occupiedCount;
  final WomboGeneratorLayout layout;
  final int nearGroupCount;
  final int minCompletingCells;
  final int minOpportunityRegions;
  final int minLegalEmpties;
}

/// Playable candidate values used for simulation and UAT builds.
/// Production [WomboRulesetConfig.phase1] stays unresolved until owner approval.
final class WomboPlayableCandidate {
  const WomboPlayableCandidate._();

  static const int initialMoveCount = 18;
  static const int wave4Bonus = 1;
  static const int wave5Bonus = 2;
  static const int wave6PlusBonus = 3;
  static const int futurePieceCount = 96;
  static const int generationAttempts = 48;

  static const List<WomboGeneratorProfile> baselineProfiles = [
    WomboGeneratorProfile(
      id: 'sparse-4-32',
      obstacleCount: 4,
      occupiedCount: 32,
    ),
    WomboGeneratorProfile(id: 'mid-5-40', obstacleCount: 5, occupiedCount: 40),
    WomboGeneratorProfile(
      id: 'dense-6-44',
      obstacleCount: 6,
      occupiedCount: 44,
    ),
  ];

  /// Opportunity-layout candidates. Occupancy stays below the dense baseline
  /// so the 8×8 board keeps empty placement room.
  static const List<WomboGeneratorProfile> opportunityProfiles = [
    WomboGeneratorProfile(
      id: 'opp-open-3-28',
      obstacleCount: 3,
      occupiedCount: 28,
      layout: WomboGeneratorLayout.nearGroups,
      nearGroupCount: 6,
      minCompletingCells: 5,
      minOpportunityRegions: 3,
      minLegalEmpties: 20,
    ),
    WomboGeneratorProfile(
      id: 'opp-compact-4-32',
      obstacleCount: 4,
      occupiedCount: 32,
      layout: WomboGeneratorLayout.nearGroups,
      nearGroupCount: 7,
      minCompletingCells: 6,
      minOpportunityRegions: 3,
      minLegalEmpties: 18,
    ),
    WomboGeneratorProfile(
      id: 'opp-mid-4-34',
      obstacleCount: 4,
      occupiedCount: 34,
      layout: WomboGeneratorLayout.nearGroups,
      nearGroupCount: 7,
      minCompletingCells: 6,
      minOpportunityRegions: 3,
      minLegalEmpties: 16,
    ),
    WomboGeneratorProfile(
      id: 'opp-balanced-5-36',
      obstacleCount: 5,
      occupiedCount: 36,
      layout: WomboGeneratorLayout.nearGroups,
      nearGroupCount: 8,
      minCompletingCells: 6,
      minOpportunityRegions: 3,
      minLegalEmpties: 14,
    ),
    WomboGeneratorProfile(
      id: 'opp-reserve-4-38',
      obstacleCount: 4,
      occupiedCount: 38,
      layout: WomboGeneratorLayout.nearGroups,
      nearGroupCount: 8,
      minCompletingCells: 6,
      minOpportunityRegions: 3,
      minLegalEmpties: 14,
    ),
    WomboGeneratorProfile(
      id: 'opp-layout-5-40',
      obstacleCount: 5,
      occupiedCount: 40,
      layout: WomboGeneratorLayout.nearGroups,
      nearGroupCount: 8,
      minCompletingCells: 5,
      minOpportunityRegions: 3,
      minLegalEmpties: 12,
    ),
    WomboGeneratorProfile(
      id: 'opp-layout-4-40',
      obstacleCount: 4,
      occupiedCount: 40,
      layout: WomboGeneratorLayout.nearGroups,
      nearGroupCount: 8,
      minCompletingCells: 5,
      minOpportunityRegions: 3,
      minLegalEmpties: 12,
    ),
    WomboGeneratorProfile(
      id: 'opp-layout-5-42',
      obstacleCount: 5,
      occupiedCount: 42,
      layout: WomboGeneratorLayout.nearGroups,
      nearGroupCount: 9,
      minCompletingCells: 5,
      minOpportunityRegions: 2,
      minLegalEmpties: 10,
    ),
  ];

  /// Chain-preview candidates. Same occupancy band as the readable mid board,
  /// with first-move cascade scoring instead of isolated 3-group completions.
  static const List<WomboGeneratorProfile> chainProfiles = [
    WomboGeneratorProfile(
      id: 'chain-4-36',
      obstacleCount: 4,
      occupiedCount: 36,
      layout: WomboGeneratorLayout.chainGroups,
      nearGroupCount: 7,
      minCompletingCells: 6,
      minOpportunityRegions: 3,
      minLegalEmpties: 16,
    ),
    WomboGeneratorProfile(
      id: 'chain-5-38',
      obstacleCount: 5,
      occupiedCount: 38,
      layout: WomboGeneratorLayout.chainGroups,
      nearGroupCount: 8,
      minCompletingCells: 6,
      minOpportunityRegions: 3,
      minLegalEmpties: 14,
    ),
    WomboGeneratorProfile(
      id: 'chain-4-40',
      obstacleCount: 4,
      occupiedCount: 40,
      layout: WomboGeneratorLayout.chainGroups,
      nearGroupCount: 8,
      minCompletingCells: 5,
      minOpportunityRegions: 3,
      minLegalEmpties: 12,
    ),
    WomboGeneratorProfile(
      id: 'chain-5-40',
      obstacleCount: 5,
      occupiedCount: 40,
      layout: WomboGeneratorLayout.chainGroups,
      nearGroupCount: 8,
      minCompletingCells: 5,
      minOpportunityRegions: 3,
      minLegalEmpties: 12,
    ),
    uatProfile,
    WomboGeneratorProfile(
      id: 'chain-5-42',
      obstacleCount: 5,
      occupiedCount: 42,
      layout: WomboGeneratorLayout.chainGroups,
      nearGroupCount: 9,
      minCompletingCells: 5,
      minOpportunityRegions: 2,
      minLegalEmpties: 10,
    ),
  ];

  static const List<WomboGeneratorProfile> profiles = [
    ...baselineProfiles,
    ...opportunityProfiles,
    ...chainProfiles,
  ];

  /// Owner-approved staging UAT candidate; not a production economy lock.
  static const WomboGeneratorProfile uatProfile = WomboGeneratorProfile(
    id: 'chain-4-42',
    obstacleCount: 4,
    occupiedCount: 42,
    layout: WomboGeneratorLayout.chainGroups,
    nearGroupCount: 8,
    minCompletingCells: 5,
    minOpportunityRegions: 2,
    minLegalEmpties: 10,
  );

  /// New obstacle-free profile, retaining the accepted 42-stone economy.
  static const WomboGeneratorProfile finalProfile = WomboGeneratorProfile(
    id: 'chain-0-42',
    obstacleCount: 0,
    occupiedCount: 42,
    layout: WomboGeneratorLayout.chainGroups,
    nearGroupCount: 8,
    minCompletingCells: 5,
    minOpportunityRegions: 2,
    minLegalEmpties: 10,
  );

  /// Stable baseline for historic fixtures and non-UAT callers.
  static const WomboGeneratorProfile defaultProfile = WomboGeneratorProfile(
    id: 'mid-5-40',
    obstacleCount: 5,
    occupiedCount: 40,
  );

  static WomboGeneratorProfile? profileById(String id) {
    for (final profile in profiles) {
      if (profile.id == id) return profile;
    }
    return null;
  }

  static WomboRulesetConfig rulesetFor(WomboGeneratorProfile profile) {
    return WomboRulesetConfig(
      rulesetId: kWomboRulesetId,
      rulesetVersion: kWomboRulesetVersion,
      generatorId: kWomboGeneratorId,
      boardWidth: 8,
      boardHeight: 8,
      minGroupSize: 4,
      orthogonalAdjacency: true,
      diagonalAdjacency: false,
      gravityEnabled: false,
      multiGroupWave: true,
      postClearRescan: true,
      directionalShift: true,
      score: WomboRulesetConfig.phase1.score,
      initialMoveCount: const WomboOptionalInt.configured(initialMoveCount),
      bonusMoveThresholds: const WomboBonusMoveThresholds.configured(
        wave4: wave4Bonus,
        wave5: wave5Bonus,
        wave6Plus: wave6PlusBonus,
      ),
      generatorParameters: WomboGeneratorParameters.configured(
        obstacleCount: profile.obstacleCount,
        occupiedCount: profile.occupiedCount,
      ),
    );
  }

  /// New owner-approved hybrid mechanics. The historical candidate is unchanged.
  static WomboRulesetConfig hybridRulesetFor(WomboGeneratorProfile profile) {
    final base = rulesetFor(profile);
    return WomboRulesetConfig(
      rulesetId: kWomboHybridRulesetId,
      rulesetVersion: kWomboHybridRulesetVersion,
      generatorId: kWomboHybridGeneratorId,
      boardWidth: base.boardWidth,
      boardHeight: base.boardHeight,
      minGroupSize: base.minGroupSize,
      orthogonalAdjacency: base.orthogonalAdjacency,
      diagonalAdjacency: base.diagonalAdjacency,
      gravityEnabled: base.gravityEnabled,
      multiGroupWave: base.multiGroupWave,
      postClearRescan: base.postClearRescan,
      directionalShift: base.directionalShift,
      score: base.score,
      initialMoveCount: base.initialMoveCount,
      bonusMoveThresholds: base.bonusMoveThresholds,
      generatorParameters: base.generatorParameters,
      straightTriples: true,
    );
  }

  /// Candidate retains Wombo economy, not the old unrestricted components.
  static WomboRulesetConfig sharedRulesetFor(WomboGeneratorProfile profile) {
    final base = rulesetFor(profile);
    return WomboRulesetConfig(
      rulesetId: kWomboSharedRulesetId,
      rulesetVersion: kWomboSharedRulesetVersion,
      generatorId: kWomboSharedGeneratorId,
      boardWidth: base.boardWidth,
      boardHeight: base.boardHeight,
      minGroupSize: base.minGroupSize,
      orthogonalAdjacency: base.orthogonalAdjacency,
      diagonalAdjacency: base.diagonalAdjacency,
      gravityEnabled: base.gravityEnabled,
      multiGroupWave: base.multiGroupWave,
      postClearRescan: false,
      directionalShift: base.directionalShift,
      score: base.score,
      initialMoveCount: base.initialMoveCount,
      bonusMoveThresholds: base.bonusMoveThresholds,
      generatorParameters: base.generatorParameters,
      straightTriples: true,
    );
  }

  static WomboRulesetConfig finalRuleset({
    bool extendedBonus = false,
    bool refillOffers = false,
  }) {
    final base = sharedRulesetFor(finalProfile);
    return WomboRulesetConfig(
      rulesetId: refillOffers
          ? kWomboRefillRulesetId
          : extendedBonus
          ? kWomboExtendedRulesetId
          : kWomboFinalRulesetId,
      rulesetVersion: refillOffers
          ? kWomboRefillRulesetVersion
          : extendedBonus
          ? kWomboExtendedRulesetVersion
          : kWomboFinalRulesetVersion,
      generatorId: refillOffers
          ? kWomboRefillGeneratorId
          : kWomboFinalGeneratorId,
      boardWidth: base.boardWidth,
      boardHeight: base.boardHeight,
      minGroupSize: base.minGroupSize,
      orthogonalAdjacency: base.orthogonalAdjacency,
      diagonalAdjacency: base.diagonalAdjacency,
      gravityEnabled: base.gravityEnabled,
      multiGroupWave: base.multiGroupWave,
      postClearRescan: false,
      directionalShift: base.directionalShift,
      score: base.score,
      initialMoveCount: base.initialMoveCount,
      bonusMoveThresholds: base.bonusMoveThresholds,
      generatorParameters: base.generatorParameters,
      straightTriples: true,
    );
  }

  static int bonusMovesForWaves(int waveCount, WomboRulesetConfig config) {
    final thresholds = config.bonusMoveThresholds;
    if (thresholds.isUnresolved || waveCount < 4) return 0;
    if (waveCount == 4) return thresholds.wave4 ?? 0;
    if (waveCount == 5) return thresholds.wave5 ?? 0;
    return (thresholds.wave6Plus ?? 0) +
        (config.rulesetId == kWomboExtendedRulesetId || config.usesRefillOffers
            ? waveCount - 6
            : 0);
  }

  static String comboLevel(int waveCount) {
    if (waveCount >= 6) return 'Durdurulamaz';
    if (waveCount == 5) return 'İnanılmaz';
    if (waveCount == 4) return 'Efsane';
    return 'Normal';
  }
}

