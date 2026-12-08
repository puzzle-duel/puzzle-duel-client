/// Profile photo frame prestige tiers (PZD-63). Distinct from PZD-56 badge prestige.
enum ProfileFrameTier {
  neutral,
  bronze,
  silver,
  gold,
  platinum,
  diamond,
  legendary,
  mythic,
  immortal,
  infinity;

  String get wire => name;

  /// Minimum level that unlocks this tier (binding owner-approved thresholds).
  int get minLevel => switch (this) {
        ProfileFrameTier.neutral => 1,
        ProfileFrameTier.bronze => 5,
        ProfileFrameTier.silver => 10,
        ProfileFrameTier.gold => 20,
        ProfileFrameTier.platinum => 35,
        ProfileFrameTier.diamond => 50,
        ProfileFrameTier.legendary => 100,
        ProfileFrameTier.mythic => 250,
        ProfileFrameTier.immortal => 500,
        ProfileFrameTier.infinity => 1000,
      };

  static ProfileFrameTier? tryParse(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final tier in ProfileFrameTier.values) {
      if (tier.wire == raw) return tier;
    }
    return null;
  }
}
