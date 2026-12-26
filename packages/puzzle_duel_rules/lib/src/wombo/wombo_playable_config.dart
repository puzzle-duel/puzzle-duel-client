part of '../../puzzle_duel_rules.dart';

/// Candidate generator profile. Not a production lock.
final class WomboGeneratorProfile {
  const WomboGeneratorProfile({
    required this.id,
    required this.obstacleCount,
    required this.occupiedCount,
  });

  final String id;
  final int obstacleCount;
  final int occupiedCount;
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

  static const List<WomboGeneratorProfile> profiles = [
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

  /// Default UAT profile until owner locks generator density.
  static const WomboGeneratorProfile defaultProfile = WomboGeneratorProfile(
    id: 'mid-5-40',
    obstacleCount: 5,
    occupiedCount: 40,
  );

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

  static int bonusMovesForWaves(int waveCount, WomboRulesetConfig config) {
    final thresholds = config.bonusMoveThresholds;
    if (thresholds.isUnresolved || waveCount < 4) return 0;
    if (waveCount == 4) return thresholds.wave4 ?? 0;
    if (waveCount == 5) return thresholds.wave5 ?? 0;
    return thresholds.wave6Plus ?? 0;
  }

  static String comboLevel(int waveCount) {
    if (waveCount >= 6) return 'Durdurulamaz';
    if (waveCount == 5) return 'İnanılmaz';
    if (waveCount == 4) return 'Efsane';
    return 'Normal';
  }
}
