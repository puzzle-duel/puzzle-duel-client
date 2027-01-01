import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_nav.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_overview.dart';

void main() {
  test('only a server-declared H1 pending receipt is a verification state', () {
    final claim = <String, Object?>{'seriesId': 's', 'status': 'ACTIVE'};
    final board = <String, Object?>{
      'ordinal': 6,
      'awaitAdvance': true,
      'resultsPublished': false,
      'verificationState': 'pending',
    };
    final day = dayFromPayload(claim: claim, board: board);
    expect(day.verificationState, TournamentVerificationState.pending);
    expect(day.completedGames, 6);
    expect(day.phase, isNot(DayPhase.completed));
    expect(day.resultsPublished, isFalse);
    expect(
      dayFromPayload(
        claim: claim,
        board: {...board, 'ordinal': 5},
      ).verificationState,
      isNull,
    );
    expect(
      dayFromPayload(
        claim: claim,
        board: {...board, 'resultsPublished': true},
      ).verificationState,
      isNull,
    );
    expect(
      dayFromPayload(
        claim: claim,
        board: {...board, 'verificationState': 'fake'},
      ).verificationState,
      isNull,
    );
  });

  test('pending calendar cannot offer another attempt or a verified score', () {
    final raw = <String, Object?>{
      'date': '2027-01-01',
      'seriesId': 's',
      'status': 'IN_PROGRESS',
      'verificationState': 'pending',
      'canStart': true,
      'canResume': true,
      'canViewResults': true,
      'completedBoardCount': 6,
      'totalBoardCount': 6,
      'verifiedScore': 9999,
      'completionTiming': 'ON_TIME',
    };
    final day = WeeklyTournamentDay.tryParse(raw)!;
    expect(day.verificationState, TournamentVerificationState.pending);
    expect(day.canStart, isFalse);
    expect(day.canResume, isFalse);
    expect(day.canViewResults, isTrue);
    expect(day.verifiedScore, isNull);
    expect(day.completionTiming, isNull);
    final confirmed = WeeklyTournamentDay.tryParse({
      ...raw,
      'status': 'COMPLETED',
      'canStart': false,
      'canResume': false,
      'verificationState': null,
    })!;
    expect(confirmed.verificationState, isNull);
    expect(confirmed.verifiedScore, 9999);
  });
}
