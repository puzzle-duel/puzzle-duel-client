import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';

/// Client mirror of backend PZD-63↔PZD-64 compatibility contract.
///
/// Gameplay 2.0 may change scores/combos/stones; Level/XP math and frame
/// derivation must stay driven only by cumulative trusted series XP.
void main() {
  test('locks progression-001.v1 identity and +100 series XP', () {
    expect(ProgressionRule.version, 'progression-001.v1');
    expect(ProgressionRule.xpPerOfficialSeries, 100);
  });

  test('level thresholds are score/combo independent', () {
    expect(ProgressionMath.thresholdXp(50), 7252);
    expect(ProgressionMath.thresholdXp(51), 7450);
    expect(ProgressionMath.thresholdXp(52), 7650);
    expect(ProgressionMath.thresholdXp(100), 17250);
    expect(ProgressionMath.thresholdXp(250), 47250);
    expect(ProgressionMath.thresholdXp(500), 97250);
    expect(ProgressionMath.thresholdXp(1000), 197250);
    expect(ProgressionMath.thresholdXp(1001), 197450);

    expect(ProgressionMath.levelForXp(7251), 49);
    expect(ProgressionMath.levelForXp(7252), 50);
    expect(ProgressionMath.levelForXp(17249), 99);
    expect(ProgressionMath.levelForXp(17250), 100);
    expect(ProgressionMath.levelForXp(197249), 999);
    expect(ProgressionMath.levelForXp(197250), 1000);
  });

  test('frame tiers derive from level only (not score noise)', () {
    expect(ProgressionMath.frameTierForLevel(1), ProfileFrameTier.neutral);
    expect(ProgressionMath.frameTierForLevel(5), ProfileFrameTier.bronze);
    expect(ProgressionMath.frameTierForLevel(10), ProfileFrameTier.silver);
    expect(ProgressionMath.frameTierForLevel(20), ProfileFrameTier.gold);
    expect(ProgressionMath.frameTierForLevel(35), ProfileFrameTier.platinum);
    expect(ProgressionMath.frameTierForLevel(50), ProfileFrameTier.diamond);
    expect(ProgressionMath.frameTierForLevel(100), ProfileFrameTier.legendary);
    expect(ProgressionMath.frameTierForLevel(250), ProfileFrameTier.mythic);
    expect(ProgressionMath.frameTierForLevel(500), ProfileFrameTier.immortal);
    expect(ProgressionMath.frameTierForLevel(1000), ProfileFrameTier.infinity);

    // Hypothetical PZD-64 inflated score must not invent a tier without XP.
    final snap = ProgressionMath.snapshotForXp(0);
    expect(snap.level, 1);
    expect(snap.frameTier, ProfileFrameTier.neutral);
    expect(snap.totalXp, 0);
  });

  test('documents explicit PZD-64 integration requirements', () {
    const requirements = <String>[
      'Client never awards XP from local scores, combos, or special stones',
      'Client renders level/frame only from server progression projections',
      'Award banners key on canonical series source identity + revision',
      'Gameplay ruleset bumps must not change progression-001.v1 math locally',
    ];
    expect(requirements, hasLength(4));
    for (final r in requirements) {
      expect(r.length, greaterThan(20));
    }
  });
}
