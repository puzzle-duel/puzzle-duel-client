/// Combo bonus-move grants for core-001.v4.
library;

/// Returns requested grant from completed wave count (not cumulative 1+2+3).
int requestedBonusForWaves(int waveCount) {
  if (waveCount >= 5) return 3;
  if (waveCount == 4) return 2;
  if (waveCount == 3) return 1;
  return 0;
}

int grantBonus({
  required int waveCount,
  required int bonusCap,
  required int bonusGranted,
}) {
  final requested = requestedBonusForWaves(waveCount);
  final remaining = bonusCap - bonusGranted;
  if (remaining <= 0) return 0;
  return requested < remaining ? requested : remaining;
}
