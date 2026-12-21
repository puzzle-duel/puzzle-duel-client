import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_request_policy.dart';

void main() {
  test('request policy matches the backend auth split', () {
    expect(
      policyForTournamentRequest('GET', '/v1/tournament/leaderboards/weeks'),
      TournamentRequestPolicy.tournamentRead,
    );
    expect(
      policyForTournamentRequest(
        'GET',
        '/v1/tournament/leaderboards/weekly?weekStart=2026-11-23&category=ALL',
      ),
      TournamentRequestPolicy.tournamentRead,
    );
    expect(
      policyForTournamentRequest(
        'GET',
        '/v1/tournament/leaderboards/daily?date=2026-12-02',
      ),
      TournamentRequestPolicy.tournamentRead,
    );
    expect(
      policyForTournamentRequest(
        'GET',
        '/v1/tournament/series/11111111-1111-4111-8111-111111111111/results',
      ),
      TournamentRequestPolicy.tournamentRead,
    );
    expect(
      policyForTournamentRequest('GET', '/v1/tournament/calendar'),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest('GET', '/v1/tournament/league/standings'),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest(
        'GET',
        '/v1/tournament/league/today?date=2026-12-21',
      ),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest('GET', '/v1/tournament/league/summit'),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest('GET', '/v1/profile/me/badges'),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest('GET', '/v1/profile/me/personal-records'),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest('PATCH', '/v1/profile/me/public-settings'),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest(
        'GET',
        '/v1/players/11111111-1111-4111-8111-111111111111/profile',
      ),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest('PUT', '/v1/profile/me/avatar'),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest(
        'GET',
        '/v1/players/11111111-1111-4111-8111-111111111111/avatar',
      ),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest('DELETE', '/v1/profile/me/public-data'),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest(
        'POST',
        '/v1/moderation/reports/11111111-1111-4111-8111-111111111111/resolve',
      ),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest('GET', '/v1/moderation/avatars'),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest(
        'POST',
        '/v1/moderation/avatars/11111111-1111-4111-8111-111111111111/resolve',
      ),
      TournamentRequestPolicy.accountAuthenticated,
    );
    expect(
      policyForTournamentRequest('POST', '/v1/diagnostics/reports'),
      TournamentRequestPolicy.diagnostic,
    );
    expect(
      policyForTournamentRequest('POST', '/v1/tournament/session'),
      TournamentRequestPolicy.sessionBootstrap,
    );
    expect(
      policyForTournamentRequest('PATCH', '/v1/tournament/session'),
      TournamentRequestPolicy.sessionBootstrap,
    );
    expect(
      policyForTournamentRequest('POST', '/v1/auth/refresh'),
      TournamentRequestPolicy.sessionBootstrap,
    );
    expect(
      policyForTournamentRequest('POST', '/v1/tournament/claims/daily'),
      TournamentRequestPolicy.tournamentWriter,
    );
    expect(
      policyForTournamentRequest(
        'POST',
        '/v1/tournament/series/11111111-1111-4111-8111-111111111111/commands',
      ),
      TournamentRequestPolicy.tournamentWriter,
    );
    expect(
      policyForTournamentRequest('POST', '/v1/tournament/devices/register'),
      TournamentRequestPolicy.tournamentWriter,
    );
  });
}
