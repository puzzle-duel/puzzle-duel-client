import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_award_receipt.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';

/// Client mirror of backend PZD-63↔PZD-64 compatibility contract.
void main() {
  test('locks progression-001.v1 identity and +100 series XP', () {
    expect(ProgressionRule.version, 'progression-001.v1');
    expect(ProgressionRule.xpPerOfficialSeries, 100);
  });

  test('level thresholds are score/combo independent', () {
    expect(ProgressionMath.thresholdXp(50), 7252);
    expect(ProgressionMath.thresholdXp(100), 17250);
    expect(ProgressionMath.thresholdXp(1000), 197250);
    expect(ProgressionMath.levelForXp(17250), 100);
    expect(ProgressionMath.levelForXp(197250), 1000);
  });

  test('frame tiers derive from level only (not score noise)', () {
    expect(ProgressionMath.frameTierForLevel(100), ProfileFrameTier.legendary);
    expect(ProgressionMath.frameTierForLevel(1000), ProfileFrameTier.infinity);
    final snap = ProgressionMath.snapshotForXp(0);
    expect(snap.level, 1);
    expect(snap.frameTier, ProfileFrameTier.neutral);
  });

  test('server award receipt ignores hypothetical gameplay score fields', () {
    final receipt = ProgressionAwardReceipt.tryParse({
      'granted': true,
      'sourceType': 'official_series',
      'sourceId': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      'xpDelta': 100,
      'previousLevel': 1,
      'awardedLevel': 2,
      'levelsGained': 1,
      'awardedTotalXP': 100,
      'frameTier': 'neutral',
      'revision': 1,
      'ruleVersion': 'progression-001.v1',
      // PZD-64-shaped noise — parser must not require or consume these.
      'clientReportedScore': 999999,
      'comboWaveCount': 5,
      'rulesetVersion': 'gameplay-2.0.v4',
      'specialStoneTypes': ['joker', 'bomb'],
    });
    expect(receipt, isNotNull);
    expect(receipt!.xpDelta, 100);
    expect(receipt.awardedTotalXP, 100);
    expect(receipt.revision, 1);
    expect(receipt.ruleVersion, 'progression-001.v1');

    final rejected = ProgressionAwardReceipt.tryParse({
      'granted': true,
      'sourceType': 'official_series',
      'sourceId': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      'xpDelta': 999, // non-canonical
      'previousLevel': 1,
      'awardedLevel': 2,
      'levelsGained': 1,
      'awardedTotalXP': 999,
      'frameTier': 'neutral',
      'revision': 1,
      'ruleVersion': 'progression-001.v1',
    });
    expect(rejected, isNull);
  });
}
