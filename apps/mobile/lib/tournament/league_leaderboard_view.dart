import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/pzd_loading_button.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// PZD-71 Lig Sıralaması + Bugünün Performansları.
/// Does not call the global leaderboard path.
final class LeagueLeaderboardView extends StatelessWidget {
  const LeagueLeaderboardView({
    super.key,
    required this.controller,
    this.onClose,
  });

  final TournamentController controller;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final standings = controller.leagueStandings;
    final today = controller.leagueToday;
    final membership = standings['membership'];
    final rows = [
      for (final row
          in standings['rows'] is List ? standings['rows'] as List : const [])
        if (row is Map) row,
    ];
    final todayRows = [
      for (final row
          in today['rows'] is List ? today['rows'] as List : const [])
        if (row is Map) row,
    ];
    final loading = controller.leaderboardActionInFlight || controller.busy;
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 16, 4),
                child: Row(
                  children: [
                    PzdLoadingIconButton(
                      key: const Key('league-back'),
                      loading: false,
                      onPressed: onClose ?? controller.back,
                      icon: const Icon(Icons.arrow_back),
                    ),
                    Expanded(
                      child: Text(
                        copy.leagueStandings,
                        key: const Key('league-title'),
                        style: const TextStyle(
                          color: GameTokens.textPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    if (membership is Map)
                      Text(
                        leagueTierLabel(
                          leagueId:
                              membership['leagueId']?.toString() ?? 'iron',
                          division:
                              (membership['division'] as num?)?.toInt() ?? 0,
                          turkish: copy.isTurkish,
                        ),
                        key: const Key('league-tier'),
                        style: const TextStyle(
                          color: GameTokens.textSecondary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    const SizedBox(height: 8),
                    Text(
                      standings['state'] == 'FINAL'
                          ? copy.leagueFinal
                          : copy.leagueProvisional,
                      key: const Key('league-state'),
                      style: const TextStyle(color: GameTokens.textSecondary),
                    ),
                    if (standings['weekEndUtc'] != null)
                      Text(
                        copy.leagueTimeLeft(standings['weekEndUtc'].toString()),
                        key: const Key('league-week-end'),
                        style: const TextStyle(color: GameTokens.textSecondary),
                      ),
                    if (controller.errorCode != null) ...[
                      const SizedBox(height: 12),
                      PzdLoadingButton(
                        key: const Key('league-retry'),
                        loading: loading,
                        onPressed: loading
                            ? null
                            : () => controller.openWeekly(fromHome: true),
                        child: Text(copy.retryConnection),
                      ),
                    ],
                    if (loading && rows.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: Text(
                          copy.boardLoading,
                          key: const Key('league-loading'),
                        ),
                      ),
                    if (!loading &&
                        rows.isEmpty &&
                        controller.errorCode == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: Text(
                          copy.emptyBoard,
                          key: const Key('league-empty'),
                        ),
                      ),
                    for (final row in rows)
                      _LeagueRow(
                        rank: row['rank'],
                        score: row['score'],
                        self: row['self'] == true,
                        copy: copy,
                        name: row['nickname']?.toString(),
                        zone: row['zone']?.toString(),
                      ),
                    if (standings['finalResult'] is Map) ...[
                      const SizedBox(height: 16),
                      Text(
                        copy.leagueFinalOutcome(
                          (standings['finalResult'] as Map)['movement_kind']
                                  ?.toString() ??
                              (standings['finalResult'] as Map)['movementKind']
                                  ?.toString() ??
                              '',
                        ),
                        key: const Key('league-final-outcome'),
                      ),
                    ],
                    const SizedBox(height: 24),
                    Text(
                      copy.leagueToday,
                      key: const Key('league-today-title'),
                      style: const TextStyle(
                        color: GameTokens.textPrimary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    for (final row in todayRows)
                      _LeagueRow(
                        rank: row['displayPosition'],
                        score: row['score'],
                        self: row['self'] == true,
                        copy: copy,
                        name: row['nickname']?.toString(),
                        onTime: row['onTimeAwarded'] == true,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _LeagueRow extends StatelessWidget {
  const _LeagueRow({
    required this.rank,
    required this.score,
    required this.self,
    required this.copy,
    this.onTime = false,
    this.name,
    this.zone,
  });

  final Object? rank;
  final Object? score;
  final bool self;
  final TournamentCopy copy;
  final bool onTime;
  final String? name;
  final String? zone;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: self ? const Key('league-self-row') : null,
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: self
            ? GameTokens.scoreGlow.withValues(alpha: 0.18)
            : GameTokens.bgDeep,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: self
              ? GameTokens.scoreGlow
              : GameTokens.textSecondary.withValues(alpha: 0.3),
        ),
      ),
      child: Row(
        children: [
          Text(
            '#$rank',
            style: const TextStyle(
              color: GameTokens.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              self
                  ? copy.yourRank
                  : (name == null || name!.isEmpty
                        ? copy.verifiedPlayer
                        : name!),
              style: const TextStyle(color: GameTokens.textPrimary),
            ),
          ),
          if (zone != null && zone!.isNotEmpty)
            Text(
              copy.leagueZone(zone!),
              style: const TextStyle(color: GameTokens.textSecondary),
            ),
          if (onTime)
            Text(
              copy.leagueOnTime,
              style: const TextStyle(color: GameTokens.textSecondary),
            ),
          const SizedBox(width: 8),
          Text(
            '$score',
            style: const TextStyle(
              color: GameTokens.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
