part of '../../puzzle_duel_rules.dart';

/// Integer group score: cellScore * size * waveIndex * (10000 + bonusBp) / 10000.
/// The Phase 1 bonus table divides evenly, so the quotient is exact.
int womboGroupScore({
  required int groupSize,
  required int waveIndex,
  WomboRulesetConfig config = WomboRulesetConfig.phase1,
}) {
  if (groupSize < config.minimumClearSize || waveIndex < 1) {
    throw ArgumentError('Wombo group score requires a scoring group and wave');
  }
  final bonusBp = config.score.bonusBpForSize(groupSize);
  final product =
      config.score.cellScore * groupSize * waveIndex * (10000 + bonusBp);
  if (product % 10000 != 0) {
    throw StateError('Wombo score is not an integer for this bonus table');
  }
  return product ~/ 10000;
}

int womboWaveScore({
  required List<WomboMatchGroup> groups,
  required int waveIndex,
  WomboRulesetConfig config = WomboRulesetConfig.phase1,
}) {
  final seen = <String>{};
  var total = 0;
  for (final group in groups) {
    for (final cell in group.cells) {
      if (!seen.add('${cell.row},${cell.column}')) {
        throw StateError('Wombo wave score double-counted a cell');
      }
    }
    total += womboGroupScore(
      groupSize: group.groupSize,
      waveIndex: waveIndex,
      config: config,
    );
  }
  return total;
}
