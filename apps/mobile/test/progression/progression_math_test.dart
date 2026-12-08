import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';

void main() {
  group('progression-001.v1 exact thresholds', () {
    const fixtures = <int, int>{
      1: 0,
      2: 100,
      3: 202,
      50: 7252,
      51: 7450,
      52: 7650,
      100: 17250,
      250: 47250,
      500: 97250,
      1000: 197250,
      1001: 197450,
    };

    test('thresholdXp matches owner fixtures', () {
      for (final entry in fixtures.entries) {
        expect(
          ProgressionMath.thresholdXp(entry.key),
          entry.value,
          reason: 'T(${entry.key})',
        );
      }
    });

    test('levelForXp at threshold-1 / exact / threshold+1', () {
      for (final entry in fixtures.entries) {
        final level = entry.key;
        final t = entry.value;
        if (t == 0) {
          expect(ProgressionMath.levelForXp(0), 1);
          expect(ProgressionMath.levelForXp(1), 1);
          continue;
        }
        expect(
          ProgressionMath.levelForXp(t - 1),
          level - 1,
          reason: 'T($level)-1',
        );
        expect(ProgressionMath.levelForXp(t), level, reason: 'T($level)');
        expect(
          ProgressionMath.levelForXp(t + 1),
          level,
          reason: 'T($level)+1 until next cost filled',
        );
      }
    });

    test('C(L) = T(L+1) - T(L) and capped at 200', () {
      for (var level = 1; level <= 60; level++) {
        final cost = ProgressionMath.levelCost(level);
        final expectedRamp = 100 + 2 * (level - 1);
        final expected = expectedRamp < 200 ? expectedRamp : 200;
        expect(cost, expected, reason: 'C($level)');
        expect(
          ProgressionMath.thresholdXp(level + 1) -
              ProgressionMath.thresholdXp(level),
          cost,
        );
      }
      expect(ProgressionMath.levelCost(51), 200);
      expect(ProgressionMath.levelCost(1000), 200);
    });
  });

  group('uncapped accumulation', () {
    test('no isMaxLevel / terminal progress semantics', () {
      for (final level in [100, 1000, 1001, 5000, 100000]) {
        final snap = ProgressionMath.snapshotForXp(
          ProgressionMath.thresholdXp(level),
        );
        expect(snap.level, level);
        expect(snap.xpToNextLevel, snap.levelCost);
        expect(snap.visualProgress, 0);
        expect(snap.nextThresholdXp, greaterThan(snap.thresholdXp));
      }
    });

    test('large XP stays exact with integer arithmetic', () {
      const hugeXp = 197450 + 200 * 9000; // level 1001 + 9000
      final snap = ProgressionMath.snapshotForXp(hugeXp);
      expect(snap.level, 1001 + 9000);
      expect(snap.frameTier, ProfileFrameTier.infinity);
      expect(snap.nextFrameTier, isNull);
      expect(snap.levelLabelCompatible, isTrue);
    });

    test('level 1_000_000 threshold and snapshot', () {
      const level = 1000000;
      final threshold = ProgressionMath.thresholdXp(level);
      expect(threshold, 199997250);
      expect(ProgressionMath.levelForXp(threshold), level);
      expect(ProgressionMath.levelForXp(threshold - 1), level - 1);
      final snap = ProgressionMath.snapshotForXp(threshold);
      expect(snap.level, level);
      expect(snap.frameTier, ProfileFrameTier.infinity);
      expect(snap.levelCost, 200);
    });
  });

  group('profile frame tiers', () {
    test('approved thresholds', () {
      expect(ProgressionMath.frameTierForLevel(1), ProfileFrameTier.neutral);
      expect(ProgressionMath.frameTierForLevel(4), ProfileFrameTier.neutral);
      expect(ProgressionMath.frameTierForLevel(5), ProfileFrameTier.bronze);
      expect(ProgressionMath.frameTierForLevel(9), ProfileFrameTier.bronze);
      expect(ProgressionMath.frameTierForLevel(10), ProfileFrameTier.silver);
      expect(ProgressionMath.frameTierForLevel(19), ProfileFrameTier.silver);
      expect(ProgressionMath.frameTierForLevel(20), ProfileFrameTier.gold);
      expect(ProgressionMath.frameTierForLevel(34), ProfileFrameTier.gold);
      expect(ProgressionMath.frameTierForLevel(35), ProfileFrameTier.platinum);
      expect(ProgressionMath.frameTierForLevel(49), ProfileFrameTier.platinum);
      expect(ProgressionMath.frameTierForLevel(50), ProfileFrameTier.diamond);
      expect(ProgressionMath.frameTierForLevel(99), ProfileFrameTier.diamond);
      expect(ProgressionMath.frameTierForLevel(100), ProfileFrameTier.legendary);
      expect(ProgressionMath.frameTierForLevel(249), ProfileFrameTier.legendary);
      expect(ProgressionMath.frameTierForLevel(250), ProfileFrameTier.mythic);
      expect(ProgressionMath.frameTierForLevel(499), ProfileFrameTier.mythic);
      expect(ProgressionMath.frameTierForLevel(500), ProfileFrameTier.immortal);
      expect(ProgressionMath.frameTierForLevel(999), ProfileFrameTier.immortal);
      expect(ProgressionMath.frameTierForLevel(1000), ProfileFrameTier.infinity);
      expect(ProgressionMath.frameTierForLevel(2500), ProfileFrameTier.infinity);
    });
  });

  group('rule metadata', () {
    test('rule version and series award', () {
      expect(ProgressionRule.version, 'progression-001.v1');
      expect(ProgressionRule.xpPerOfficialSeries, 100);
    });

    test('rejects negative XP', () {
      expect(() => ProgressionMath.levelForXp(-1), throwsArgumentError);
    });

    test('level labels remain plain decimal strings', () {
      expect(ProgressionMath.levelLabel(1), '1');
      expect(ProgressionMath.levelLabel(9999), '9999');
      expect(ProgressionMath.levelLabel(10000), '10000');
    });
  });
}

extension on ProgressionSnapshot {
  /// Test-only: multi-digit labels must remain finite non-empty strings.
  bool get levelLabelCompatible =>
      ProgressionMath.levelLabel(level).isNotEmpty &&
      !ProgressionMath.levelLabel(level).contains(',') &&
      !ProgressionMath.levelLabel(level).contains('.');
}
