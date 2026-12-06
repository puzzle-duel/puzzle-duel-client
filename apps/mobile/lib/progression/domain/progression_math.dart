import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';

/// Pure deterministic progression snapshot — no Flutter / animation / I18n.
final class ProgressionSnapshot {
  const ProgressionSnapshot({
    required this.totalXp,
    required this.level,
    required this.thresholdXp,
    required this.nextThresholdXp,
    required this.xpIntoLevel,
    required this.xpToNextLevel,
    required this.levelCost,
    required this.frameTier,
    required this.nextFrameTier,
    required this.nextFrameMinLevel,
    required this.levelsToNextFrame,
  });

  final int totalXp;
  final int level;

  /// Total XP required to reach [level] (inclusive floor).
  final int thresholdXp;

  /// Total XP required to reach level+1.
  final int nextThresholdXp;

  /// XP earned since [thresholdXp].
  final int xpIntoLevel;

  /// XP still needed for the next level (`levelCost - xpIntoLevel`).
  final int xpToNextLevel;

  /// Cost of advancing from [level] to level+1 (`C(level)`).
  final int levelCost;

  final ProfileFrameTier frameTier;
  final ProfileFrameTier? nextFrameTier;
  final int? nextFrameMinLevel;
  final int levelsToNextFrame;

  /// Visual fill in `[0, 1)` within the current level. Never a terminal 1.0
  /// "max level" state — every level always has a next threshold.
  double get visualProgress {
    if (levelCost <= 0) return 0;
    final raw = xpIntoLevel / levelCost;
    if (raw <= 0) return 0;
    if (raw >= 1) return 0.9999999999999999;
    return raw;
  }
}

/// Exact integer arithmetic for `progression-001.v1`.
///
/// Formulas (owner-approved):
/// - `C(L) = min(100 + 2*(L-1), 200)`
/// - `T(L) = 100*(L-1) + (L-1)*(L-2)` for `1 <= L <= 51`
/// - `T(L) = 7450 + 200*(L-51)` for `L >= 51`
///
/// No floating-point inverse. No unbounded search. No product-level cap.
abstract final class ProgressionMath {
  /// Next-level XP cost for a player currently at [level].
  static int levelCost(int level) {
    _assertPositiveLevel(level);
    final ramp =
        ProgressionRule.baseLevelCost + ProgressionRule.levelCostSlope * (level - 1);
    return ramp < ProgressionRule.maxLevelCost
        ? ramp
        : ProgressionRule.maxLevelCost;
  }

  /// Total XP required to reach [level] (level 1 → 0).
  static int thresholdXp(int level) {
    _assertPositiveLevel(level);
    if (level <= ProgressionRule.costCapLevel) {
      final n = level - 1;
      // T(L) = 100*n + n*(n-1) = n*(n+99) with n = L-1, exact for L in 1..51.
      return n * (n + 99);
    }
    final steps = level - ProgressionRule.costCapLevel;
    return ProgressionRule.thresholdAtCostCapLevel +
        ProgressionRule.maxLevelCost * steps;
  }

  /// Highest level such that `thresholdXp(level) <= totalXp`.
  static int levelForXp(int totalXp) {
    final xp = _normalizeXp(totalXp);
    if (xp < ProgressionRule.thresholdAtCostCapLevel) {
      return _levelForXpBelowCostCap(xp);
    }
    final above = xp - ProgressionRule.thresholdAtCostCapLevel;
    return ProgressionRule.costCapLevel + above ~/ ProgressionRule.maxLevelCost;
  }

  static ProfileFrameTier frameTierForLevel(int level) {
    _assertPositiveLevel(level);
    ProfileFrameTier current = ProfileFrameTier.neutral;
    for (final tier in ProfileFrameTier.values) {
      if (level >= tier.minLevel) {
        current = tier;
      }
    }
    return current;
  }

  static ProgressionSnapshot snapshotForXp(int totalXp) {
    final xp = _normalizeXp(totalXp);
    final level = levelForXp(xp);
    final threshold = thresholdXp(level);
    final cost = levelCost(level);
    final nextThreshold = threshold + cost;
    final into = xp - threshold;
    final frame = frameTierForLevel(level);
    final nextFrame = _nextFrameAfter(frame);
    final nextFrameMin = nextFrame?.minLevel;
    final levelsToNextFrame =
        nextFrameMin == null ? 0 : (nextFrameMin - level).clamp(0, nextFrameMin);

    return ProgressionSnapshot(
      totalXp: xp,
      level: level,
      thresholdXp: threshold,
      nextThresholdXp: nextThreshold,
      xpIntoLevel: into,
      xpToNextLevel: cost - into,
      levelCost: cost,
      frameTier: frame,
      nextFrameTier: nextFrame,
      nextFrameMinLevel: nextFrameMin,
      levelsToNextFrame: levelsToNextFrame,
    );
  }

  /// Compact level label for profile / leaderboard (no thousands separators).
  /// Multi-digit stability is a layout concern; the string itself stays plain.
  static String levelLabel(int level) {
    _assertPositiveLevel(level);
    return level.toString();
  }

  static int _normalizeXp(int totalXp) {
    if (totalXp < 0) {
      throw ArgumentError.value(totalXp, 'totalXp', 'XP must be >= 0');
    }
    return totalXp;
  }

  static void _assertPositiveLevel(int level) {
    if (level < ProgressionRule.startingLevel) {
      throw ArgumentError.value(level, 'level', 'Level must be >= 1');
    }
  }

  /// Bounded binary search on levels 1..51 (max 6 iterations).
  static int _levelForXpBelowCostCap(int xp) {
    var lo = ProgressionRule.startingLevel;
    var hi = ProgressionRule.costCapLevel;
    while (lo < hi) {
      final mid = lo + ((hi - lo + 1) >> 1);
      if (thresholdXp(mid) <= xp) {
        lo = mid;
      } else {
        hi = mid - 1;
      }
    }
    return lo;
  }

  static ProfileFrameTier? _nextFrameAfter(ProfileFrameTier current) {
    final index = current.index;
    if (index >= ProfileFrameTier.values.length - 1) return null;
    return ProfileFrameTier.values[index + 1];
  }
}
