/// Binding XP / level rule identity for PZD-63.
///
/// Product maximum level does not exist. Implementation numeric limits are
/// overflow / transport guards only — never surface as max-level UI.
abstract final class ProgressionRule {
  static const String version = 'progression-001.v1';

  /// XP awarded for one unique, server-verified, completed official series.
  static const int xpPerOfficialSeries = 100;

  /// Level of a player with zero awarded XP.
  static const int startingLevel = 1;

  /// First level at which next-level cost is permanently capped at [maxLevelCost].
  static const int costCapLevel = 51;

  static const int baseLevelCost = 100;
  static const int levelCostSlope = 2;
  static const int maxLevelCost = 200;

  /// Total XP required to *reach* level 51 (= [thresholdXp](51)).
  static const int thresholdAtCostCapLevel = 7450;
}
