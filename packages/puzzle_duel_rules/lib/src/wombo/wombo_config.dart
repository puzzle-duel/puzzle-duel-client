part of '../../puzzle_duel_rules.dart';

/// Versioned Wombo ruleset identity. Not a [RulesVersion] enum value, so
/// Tournament and Practice parsers keep rejecting this id.
const String kWomboRulesetId = 'core-001.wombo.v1';
const int kWomboRulesetVersion = 1;
const String kWomboGeneratorId = 'gen-001.wombo.v1';

/// Owner UAT hybrid/row-flow candidate; v1 remains a replay-safe historical rule.
const String kWomboHybridRulesetId = 'core-001.wombo.v2';
const int kWomboHybridRulesetVersion = 2;
const String kWomboHybridGeneratorId = 'gen-001.wombo.v2';

/// Shared-geometry candidate; not registered for network replay.
const String kWomboSharedRulesetId = 'core-001.wombo.v3';
const int kWomboSharedRulesetVersion = 3;
const String kWomboSharedGeneratorId = 'gen-001.wombo.v3';

const String kWomboFinalRulesetId = 'core-001.wombo.v4';
const int kWomboFinalRulesetVersion = 4;
const String kWomboFinalGeneratorId = 'gen-001.wombo.v4';

/// Same geometry and generator, extended wave-bonus economy.
const String kWomboExtendedRulesetId = 'core-001.wombo.v5';
const int kWomboExtendedRulesetVersion = 5;

// PZD-79: preserve v5 replay and introduce the non-exhausting Wombo offer source.
const String kWomboRefillRulesetId = 'core-001.wombo.v6';
const int kWomboRefillRulesetVersion = 6;
const String kWomboRefillGeneratorId = 'gen-001.wombo.v5';

/// Explicit unresolved marker. Callers must not treat this as a numeric default.
enum WomboConfigStatus { unresolved, configured }

final class WomboOptionalInt {
  const WomboOptionalInt.unresolved()
    : status = WomboConfigStatus.unresolved,
      value = null;

  const WomboOptionalInt.configured(this.value)
    : status = WomboConfigStatus.configured;

  final WomboConfigStatus status;
  final int? value;

  bool get isUnresolved => status == WomboConfigStatus.unresolved;
}

final class WomboBonusMoveThresholds {
  const WomboBonusMoveThresholds.unresolved()
    : status = WomboConfigStatus.unresolved,
      wave4 = null,
      wave5 = null,
      wave6Plus = null;

  const WomboBonusMoveThresholds.configured({
    required this.wave4,
    required this.wave5,
    required this.wave6Plus,
  }) : status = WomboConfigStatus.configured;

  final WomboConfigStatus status;
  final int? wave4;
  final int? wave5;
  final int? wave6Plus;

  bool get isUnresolved => status == WomboConfigStatus.unresolved;
}

final class WomboGeneratorParameters {
  const WomboGeneratorParameters.unresolved()
    : status = WomboConfigStatus.unresolved,
      obstacleCount = null,
      occupiedCount = null;

  const WomboGeneratorParameters.configured({
    required this.obstacleCount,
    required this.occupiedCount,
  }) : status = WomboConfigStatus.configured;

  final WomboConfigStatus status;
  final int? obstacleCount;
  final int? occupiedCount;

  bool get isUnresolved => status == WomboConfigStatus.unresolved;
}

/// First-balance group score reference. Integer basis points, 10000 = 100%.
final class WomboScoreParameters {
  const WomboScoreParameters({
    required this.cellScore,
    required this.bonusBpBySize,
    required this.bonusBpAtOrAbove8,
  });

  final int cellScore;
  final Map<int, int> bonusBpBySize;
  final int bonusBpAtOrAbove8;

  int bonusBpForSize(int size) {
    if (size >= 8) return bonusBpAtOrAbove8;
    return bonusBpBySize[size] ?? 0;
  }
}

/// Immutable Phase 1 ruleset. Economy fields stay unresolved until owner approval.
final class WomboRulesetConfig {
  const WomboRulesetConfig({
    required this.rulesetId,
    required this.rulesetVersion,
    required this.generatorId,
    required this.boardWidth,
    required this.boardHeight,
    required this.minGroupSize,
    required this.orthogonalAdjacency,
    required this.diagonalAdjacency,
    required this.gravityEnabled,
    required this.multiGroupWave,
    required this.postClearRescan,
    required this.directionalShift,
    required this.score,
    required this.initialMoveCount,
    required this.bonusMoveThresholds,
    required this.generatorParameters,
    this.straightTriples = false,
  });

  /// Phase 1 canonical config. Does not invent move count, bonus moves, or density.
  static const WomboRulesetConfig phase1 = WomboRulesetConfig(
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
    score: WomboScoreParameters(
      cellScore: 100,
      bonusBpBySize: {4: 0, 5: 1000, 6: 2000, 7: 3000},
      bonusBpAtOrAbove8: 4000,
    ),
    initialMoveCount: WomboOptionalInt.unresolved(),
    bonusMoveThresholds: WomboBonusMoveThresholds.unresolved(),
    generatorParameters: WomboGeneratorParameters.unresolved(),
  );

  final String rulesetId;
  final int rulesetVersion;
  final String generatorId;
  final int boardWidth;
  final int boardHeight;
  final int minGroupSize;

  /// Straight horizontal/vertical triples are eligible, not L-shaped triples.
  final bool straightTriples;
  bool get usesFinalPatterns =>
      rulesetId == kWomboFinalRulesetId ||
      rulesetId == kWomboExtendedRulesetId ||
      rulesetId == kWomboRefillRulesetId;
  bool get usesRefillOffers =>
      rulesetId == kWomboRefillRulesetId &&
      rulesetVersion == kWomboRefillRulesetVersion &&
      generatorId == kWomboRefillGeneratorId;
  bool get usesSharedPatterns =>
      rulesetId == kWomboSharedRulesetId || usesFinalPatterns;
  int get minimumClearSize => straightTriples ? 3 : minGroupSize;
  final bool orthogonalAdjacency;
  final bool diagonalAdjacency;
  final bool gravityEnabled;
  final bool multiGroupWave;
  final bool postClearRescan;
  final bool directionalShift;
  final WomboScoreParameters score;
  final WomboOptionalInt initialMoveCount;
  final WomboBonusMoveThresholds bonusMoveThresholds;
  final WomboGeneratorParameters generatorParameters;

  int get boardSize => boardWidth;
}

