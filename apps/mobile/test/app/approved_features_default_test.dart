import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/league/adaptive_league_config.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_celestial_feedback_config.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_celestial_flow_config.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_combo_friendly_config.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_dynamic_fun_config.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/ranked_rules.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  test('approved features do not need build defines or a staging environment', () {
    expect(adaptiveLeagueFeatureEnabled(), isTrue);
    expect(playerProgressionFeatureEnabled(), isTrue);
    expect(publicProfileFeatureEnabled(), isTrue);
    expect(PracticeCelestialFeedbackConfig.enabled, isTrue);
    expect(PracticeComboFriendlyConfig.enabled, isTrue);
    expect(PracticeDynamicFunConfig.enabled, isTrue);
    expect(PracticeCelestialFlowConfig.enabled, isTrue);
    expect(TournamentCelestialConfig.enabled, isTrue);
    expect(clientRankedRulesHeader.split(','), contains(kCelestialRankedRules));
  });
}
