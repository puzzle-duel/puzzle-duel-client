import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/pzd_loading_button.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

enum _LeagueBoardTab { standings, today, summit }

/// PZD-71 Lig Sıralaması + Bugünün Performansları + Zirve.
/// Does not call the global leaderboard path.
final class LeagueLeaderboardView extends StatefulWidget {
  const LeagueLeaderboardView({
    super.key,
    required this.controller,
    this.onClose,
  });

  final TournamentController controller;
  final VoidCallback? onClose;

  @override
  State<LeagueLeaderboardView> createState() => _LeagueLeaderboardViewState();
}

final class _LeagueLeaderboardViewState extends State<LeagueLeaderboardView> {
  _LeagueBoardTab _tab = _LeagueBoardTab.standings;

  TournamentController get controller => widget.controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final copy = TournamentCopy.of(context);
        final standings = controller.leagueStandings;
        final today = controller.leagueToday;
        final summit = controller.leagueSummit;
        final membership = standings['membership'];
        final rows = [
          for (final row
              in standings['rows'] is List
                  ? standings['rows'] as List
                  : const [])
            if (row is Map) row,
        ];
        final todayRows = [
          for (final row
              in today['rows'] is List ? today['rows'] as List : const [])
            if (row is Map) row,
        ];
        final summitRows = [
          for (final row
              in summit['rows'] is List ? summit['rows'] as List : const [])
            if (row is Map) row,
        ];
        final loading = controller.leaderboardActionInFlight || controller.busy;
        final summitLoading = controller.leagueSummitInFlight;
        final summitMeta = summit['summit'];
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
                          onPressed: widget.onClose ?? controller.back,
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                    child: Row(
                      children: [
                        _TabChip(
                          key: const Key('league-tab-standings'),
                          label: copy.leagueStandings,
                          selected: _tab == _LeagueBoardTab.standings,
                          onTap: () =>
                              setState(() => _tab = _LeagueBoardTab.standings),
                        ),
                        _TabChip(
                          key: const Key('league-tab-today'),
                          label: copy.leagueToday,
                          selected: _tab == _LeagueBoardTab.today,
                          onTap: () =>
                              setState(() => _tab = _LeagueBoardTab.today),
                        ),
                        _TabChip(
                          key: const Key('league-tab-summit'),
                          label: copy.leagueSummit,
                          selected: _tab == _LeagueBoardTab.summit,
                          loading: summitLoading,
                          onTap: () {
                            setState(() => _tab = _LeagueBoardTab.summit);
                            controller.loadLeagueSummit();
                          },
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      children: [
                        if (_tab == _LeagueBoardTab.standings) ...[
                          if (membership is Map)
                            Text(
                              leagueTierLabel(
                                leagueId:
                                    membership['leagueId']?.toString() ??
                                    'iron',
                                division:
                                    (membership['division'] as num?)?.toInt() ??
                                    0,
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
                            style: const TextStyle(
                              color: GameTokens.textSecondary,
                            ),
                          ),
                          if (standings['weekEndUtc'] != null)
                            Text(
                              copy.leagueTimeLeft(
                                standings['weekEndUtc'].toString(),
                              ),
                              key: const Key('league-week-end'),
                              style: const TextStyle(
                                color: GameTokens.textSecondary,
                              ),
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
                                (standings['finalResult']
                                            as Map)['movement_kind']
                                        ?.toString() ??
                                    (standings['finalResult']
                                            as Map)['movementKind']
                                        ?.toString() ??
                                    '',
                              ),
                              key: const Key('league-final-outcome'),
                            ),
                          ],
                        ],
                        if (_tab == _LeagueBoardTab.today) ...[
                          if (todayRows.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 24),
                              child: Text(
                                copy.emptyBoard,
                                key: const Key('league-today-empty'),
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
                        if (_tab == _LeagueBoardTab.summit) ...[
                          Text(
                            summit['state'] == 'FINAL'
                                ? copy.leagueFinal
                                : copy.leagueProvisional,
                            key: const Key('league-summit-state'),
                            style: const TextStyle(
                              color: GameTokens.textSecondary,
                            ),
                          ),
                          if (summitMeta is Map)
                            Text(
                              leagueTierLabel(
                                leagueId:
                                    summitMeta['leagueId']?.toString() ??
                                    'iron',
                                division:
                                    (summitMeta['division'] as num?)?.toInt() ??
                                    0,
                                turkish: copy.isTurkish,
                              ),
                              key: const Key('league-summit-tier'),
                              style: const TextStyle(
                                color: GameTokens.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          if (controller.errorCode != null) ...[
                            const SizedBox(height: 12),
                            PzdLoadingButton(
                              key: const Key('league-summit-retry'),
                              loading: summitLoading,
                              onPressed: summitLoading
                                  ? null
                                  : () => controller.loadLeagueSummit(
                                      refresh: true,
                                    ),
                              child: Text(copy.retryConnection),
                            ),
                          ],
                          if (summitLoading && summitRows.isEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 24),
                              child: Text(
                                copy.boardLoading,
                                key: const Key('league-summit-loading'),
                              ),
                            ),
                          if (!summitLoading &&
                              summitRows.isEmpty &&
                              controller.errorCode == null)
                            Padding(
                              padding: const EdgeInsets.only(top: 24),
                              child: Text(
                                copy.emptyBoard,
                                key: const Key('league-summit-empty'),
                              ),
                            ),
                          for (final row in summitRows)
                            _SummitRow(row: row, copy: copy),
                          if (summit['nextCursor'] != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: PzdLoadingButton(
                                key: const Key('league-summit-more'),
                                loading: summitLoading,
                                onPressed: summitLoading
                                    ? null
                                    : () => controller.loadLeagueSummit(
                                        more: true,
                                      ),
                                child: Text(copy.leagueLoadMore),
                              ),
                            ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

final class _TabChip extends StatelessWidget {
  const _TabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.loading = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: PzdLoadingButton(
          loading: loading,
          variant: selected
              ? PzdLoadingButtonVariant.filled
              : PzdLoadingButtonVariant.outlined,
          onPressed: loading ? null : onTap,
          child: Text(label, textAlign: TextAlign.center),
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

final class _SummitRow extends StatelessWidget {
  const _SummitRow({required this.row, required this.copy});

  final Map<dynamic, dynamic> row;
  final TournamentCopy copy;

  @override
  Widget build(BuildContext context) {
    final self = row['self'] == true;
    final hidden = row['identityHidden'] == true;
    final nickname = row['nickname']?.toString();
    final leagueId = row['leagueId']?.toString();
    final hideOrnament = leagueHidesOrnament(leagueId);
    final presented = presentationFrameTier(
      leagueEnabled: true,
      verified: true,
      leagueId: leagueId,
      levelTier:
          parseRowProgression(row)?.frameTier ?? ProfileFrameTier.neutral,
    );
    final progression = parseRowProgression(row);
    return Container(
      key: self ? const Key('league-summit-self-row') : null,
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
            '#${row['rank']}',
            style: const TextStyle(
              color: GameTokens.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          if (!hidden)
            hideOrnament || presented == null
                ? ProviderPhoto(
                    photoUrl: row['providerPhotoUrl']?.toString(),
                    size: ProfileFrame.compactPhotoSize,
                    semanticLabel: copy.providerPhotoLabel,
                  )
                : SizedBox(
                    width: ProfileFrame.compactOuterSize,
                    height: ProfileFrame.compactOuterSize,
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        ProfileFrame(
                          photoUrl: row['providerPhotoUrl']?.toString(),
                          semanticLabel: copy.providerPhotoLabel,
                          frameTier: presented,
                          layout: ProfileFrameLayout.compact,
                        ),
                        if (progression != null)
                          Positioned(
                            right: -4,
                            bottom: -3,
                            child: ProfileLevelChip(
                              level: progression.level,
                              maxWidth: 48,
                              compact: true,
                            ),
                          ),
                      ],
                    ),
                  ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              hidden
                  ? copy.verifiedPlayer
                  : self
                  ? copy.yourRank
                  : (nickname == null || nickname.isEmpty
                        ? copy.verifiedPlayer
                        : nickname),
              style: const TextStyle(color: GameTokens.textPrimary),
            ),
          ),
          Text(
            '${row['score']}',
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
