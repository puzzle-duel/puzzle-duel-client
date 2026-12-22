import 'package:puzzle_duel_mobile/league/adaptive_league_config.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';

/// League presentation is independent of PZD-63 Level/XP.
/// Iron reuses the existing neutral PNG. Hiçlik has no league ornament.
ProfileFrameTier? frameTierForLeague(String? leagueId) {
  if (leagueId == null || leagueId.isEmpty || leagueId == 'iron') {
    return ProfileFrameTier.neutral;
  }
  if (leagueId == 'nothingness') return null;
  return ProfileFrameTier.tryParse(leagueId) ?? ProfileFrameTier.neutral;
}

bool leagueHidesOrnament(String? leagueId) => leagueId == 'nothingness';

/// Career Profile V2: league presentation is independent of Level/XP.
/// Flag OFF keeps the PZD-63 level frame. Guest Practice uses Demir/neutral.
ProfileFrameTier? presentationFrameTier({
  required bool leagueEnabled,
  required bool verified,
  String? leagueId,
  ProfileFrameTier? levelTier,
}) {
  if (!leagueEnabled) return levelTier;
  if (!verified) return ProfileFrameTier.neutral;
  if (leagueHidesOrnament(leagueId)) return null;
  return frameTierForLeague(leagueId ?? 'iron');
}

String? parseLeagueId(Object? raw) {
  if (raw is! Map) return null;
  final id = raw['leagueId']?.toString();
  if (id == null || id.isEmpty) return null;
  return id;
}

bool adaptiveLeagueFramesEnabled() => adaptiveLeagueFeatureEnabled();

String leagueDisplayName(String leagueId, {required bool turkish}) {
  const en = {
    'iron': 'Iron',
    'bronze': 'Bronze',
    'silver': 'Silver',
    'gold': 'Gold',
    'platinum': 'Platinum',
    'diamond': 'Diamond',
    'legendary': 'Legendary',
    'mythic': 'Mythic',
    'immortal': 'Immortal',
    'infinity': 'Infinity',
    'nothingness': 'Nothingness',
  };
  const tr = {
    'iron': 'Demir',
    'bronze': 'Bronz',
    'silver': 'Gümüş',
    'gold': 'Altın',
    'platinum': 'Platin',
    'diamond': 'Elmas',
    'legendary': 'Efsane',
    'mythic': 'Mitik',
    'immortal': 'Ölümsüz',
    'infinity': 'Sonsuzluk',
    'nothingness': 'Hiçlik',
  };
  final table = turkish ? tr : en;
  return table[leagueId] ?? leagueId;
}

String leagueTierLabel({
  required String leagueId,
  required int division,
  required bool turkish,
}) {
  final name = leagueDisplayName(leagueId, turkish: turkish);
  if (division <= 0 || leagueId == 'nothingness') return name;
  return '$name $division';
}
