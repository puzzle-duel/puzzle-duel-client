import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';

void main() {
  test('iron reuses the existing neutral frame and Hiçlik hides ornament', () {
    expect(frameTierForLeague('iron'), ProfileFrameTier.neutral);
    expect(frameTierForLeague('gold'), ProfileFrameTier.gold);
    expect(frameTierForLeague('nothingness'), isNull);
    expect(leagueHidesOrnament('nothingness'), isTrue);
    expect(
      presentationFrameTier(
        verified: true,
        leagueId: 'gold',
      ),
      ProfileFrameTier.gold,
    );
    expect(
      presentationFrameTier(
        verified: false,
        leagueId: 'gold',
      ),
      ProfileFrameTier.neutral,
    );
  });

  test('subdivision labels keep the main league name', () {
    expect(
      leagueTierLabel(leagueId: 'iron', division: 4, turkish: true),
      'Demir 4',
    );
    expect(
      leagueTierLabel(leagueId: 'nothingness', division: 0, turkish: false),
      'Nothingness',
    );
  });
}
