import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/pzd_loading_button.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/league_player_row.dart';
import 'package:puzzle_duel_mobile/tournament/public_player_profile_preview.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

enum _LeagueBoardTab { standings, summit }

/// PZD-71/73 Lig Sıralaması + Zirve.
/// Does not call the global, daily, or category leaderboard paths.
final class LeagueLeaderboardView extends StatefulWidget {
  const LeagueLeaderboardView({
    super.key,
    required this.controller,
    this.onClose,
    this.onOpenOwnProfile,
    this.publicProfileEnabled,
  });

  final TournamentController controller;
  final VoidCallback? onClose;
  final VoidCallback? onOpenOwnProfile;
  final bool? publicProfileEnabled;

  @override
  State<LeagueLeaderboardView> createState() => _LeagueLeaderboardViewState();
}

final class _LeagueLeaderboardViewState extends State<LeagueLeaderboardView> {
  _LeagueBoardTab _tab = _LeagueBoardTab.standings;
  final _standingsScroll = ScrollController();
  final _summitScroll = ScrollController();
  var _previewOpen = false;
  String? _openingPublicId;

  TournamentController get controller => widget.controller;

  @override
  void dispose() {
    _standingsScroll.dispose();
    _summitScroll.dispose();
    super.dispose();
  }

  List<Map<dynamic, dynamic>> _rows(Object? raw) {
    return [
      for (final row in raw is List ? raw : const [])
        if (row is Map) row,
    ];
  }

  Map<dynamic, dynamic>? _selfRow(
    Map<String, Object?> payload,
    List<Map<dynamic, dynamic>> rows,
  ) {
    for (final row in rows) {
      if (row['self'] == true) return row;
    }
    if (payload['self'] is Map) return payload['self'] as Map;
    return null;
  }

  bool _selfOnPage(List<Map<dynamic, dynamic>> rows) {
    return rows.any((row) => row['self'] == true);
  }

  /// Summit pin uses only the summit payload. A league-only self row is not
  /// copied onto Zirve, and this path issues no extra request.
  Map<dynamic, dynamic>? _summitSelfRow(
    Map<String, Object?> payload,
    List<Map<dynamic, dynamic>> rows,
  ) {
    final self = _selfRow(payload, rows);
    if (self == null || _selfOnPage(rows)) return self;
    final summit = payload['summit'];
    final summitLeague = summit is Map ? summit['leagueId']?.toString() : null;
    final selfLeague = self['leagueId']?.toString();
    if (summitLeague != null &&
        summitLeague.isNotEmpty &&
        selfLeague != null &&
        selfLeague.isNotEmpty &&
        selfLeague != summitLeague) {
      return null;
    }
    return self;
  }

  Future<void> _openPlayer(Map<dynamic, dynamic> row) async {
    if (_previewOpen || _openingPublicId != null) return;
    final copy = TournamentCopy.of(context);
    final self = row['self'] == true;
    if (self) {
      widget.onOpenOwnProfile?.call();
      return;
    }
    final verified = controller.sessionAuth?.cachedAccess?.isVerified == true;
    if (!verified) {
      controller.presentAppFeedback(
        kind: AppFeedbackKind.info,
        message: copy.guestPublicDenied,
      );
      return;
    }
    if (!(widget.publicProfileEnabled ?? publicProfileFeatureEnabled())) {
      controller.presentAppFeedback(
        kind: AppFeedbackKind.info,
        message: copy.profileUnavailable,
      );
      return;
    }
    final publicId = row['publicId']?.toString();
    if (publicId == null || publicId.isEmpty || row['identityHidden'] == true) {
      return;
    }
    _openingPublicId = publicId;
    _previewOpen = true;
    controller.haptics.selection();
    try {
      await showPublicPlayerProfilePreview(
        context: context,
        controller: controller,
        publicId: publicId,
      );
    } finally {
      _previewOpen = false;
      _openingPublicId = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final copy = TournamentCopy.of(context);
        final standings = controller.leagueStandings;
        final summit = controller.leagueSummit;
        final membership = standings['membership'];
        final membershipLeague = membership is Map
            ? membership['leagueId']?.toString()
            : null;
        final membershipDivision = membership is Map
            ? (membership['division'] as num?)?.toInt()
            : null;
        final rows = [
          for (final row in _rows(standings['rows']))
            {
              ...row,
              if (row['leagueId'] == null && membershipLeague != null)
                'leagueId': membershipLeague,
              if (row['division'] == null && membershipDivision != null)
                'division': membershipDivision,
            },
        ];
        final summitRows = _rows(summit['rows']);
        final loading = controller.leaderboardActionInFlight || controller.busy;
        final summitLoading = controller.leagueSummitInFlight;
        final summitMeta = summit['summit'];
        final standingsSelf = _selfRow(standings, rows);
        final summitSelf = _summitSelfRow(summit, summitRows);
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
                            _tab == _LeagueBoardTab.standings
                                ? copy.leagueStandings
                                : copy.leagueSummit,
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
                          key: const Key('league-tab-summit'),
                          label: copy.leagueSummit,
                          selected: _tab == _LeagueBoardTab.summit,
                          onTap: () {
                            setState(() => _tab = _LeagueBoardTab.summit);
                            controller.loadLeagueSummit();
                          },
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _tab == _LeagueBoardTab.standings ? 0 : 1,
                      children: [
                        _SegmentBody(
                          scrollController: _standingsScroll,
                          headerKey: const Key('league-header'),
                          title: membership is Map
                              ? leagueTierLabel(
                                  leagueId:
                                      membership['leagueId']?.toString() ??
                                      'iron',
                                  division:
                                      (membership['division'] as num?)
                                          ?.toInt() ??
                                      0,
                                  turkish: copy.isTurkish,
                                )
                              : copy.leagueStandings,
                          titleKey: const Key('league-tier'),
                          stateText: standings['state'] == 'FINAL'
                              ? copy.leagueFinal
                              : copy.leagueProvisional,
                          stateKey: const Key('league-state'),
                          periodText: standings['weekEndUtc'] != null
                              ? copy.leagueTimeLeft(
                                  standings['weekEndUtc'].toString(),
                                )
                              : (standings['weekStart'] != null
                                    ? standings['weekStart'].toString()
                                    : ''),
                          periodKey: const Key('league-week-end'),
                          self: standingsSelf,
                          pinSelfCard: !_selfOnPage(rows),
                          selfKey: const Key('league-self-card'),
                          copy: copy,
                          error: controller.errorCode != null,
                          retryKey: const Key('league-retry'),
                          retryLoading: loading,
                          onRetry: loading
                              ? null
                              : () => controller.openWeekly(fromHome: true),
                          loading: loading && rows.isEmpty,
                          loadingKey: const Key('league-loading'),
                          empty:
                              !loading &&
                              rows.isEmpty &&
                              controller.errorCode == null,
                          emptyKey: const Key('league-empty'),
                          rows: rows,
                          selfRowKey: const Key('league-self-row'),
                          showZone: true,
                          onOpen: _openPlayer,
                          footer: standings['finalResult'] is Map
                              ? Text(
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
                                )
                              : null,
                        ),
                        _SegmentBody(
                          scrollController: _summitScroll,
                          headerKey: const Key('league-summit-header'),
                          title: summitMeta is Map
                              ? leagueTierLabel(
                                  leagueId:
                                      summitMeta['leagueId']?.toString() ??
                                      'iron',
                                  division:
                                      (summitMeta['division'] as num?)
                                          ?.toInt() ??
                                      0,
                                  turkish: copy.isTurkish,
                                )
                              : copy.leagueSummit,
                          titleKey: const Key('league-summit-tier'),
                          stateText: summit['state'] == 'FINAL'
                              ? copy.leagueFinal
                              : copy.leagueProvisional,
                          stateKey: const Key('league-summit-state'),
                          periodText: summit['weekStart'] != null
                              ? summit['weekStart'].toString()
                              : '',
                          periodKey: const Key('league-summit-week'),
                          self: summitSelf,
                          pinSelfCard: !_selfOnPage(summitRows),
                          selfKey: const Key('league-summit-self-card'),
                          selfFallback: copy.summitRankUnavailable,
                          copy: copy,
                          error: controller.errorCode != null,
                          retryKey: const Key('league-summit-retry'),
                          retryLoading: summitLoading,
                          onRetry: summitLoading
                              ? null
                              : () =>
                                    controller.loadLeagueSummit(refresh: true),
                          loading: summitLoading && summitRows.isEmpty,
                          loadingKey: const Key('league-summit-loading'),
                          empty:
                              !summitLoading &&
                              summitRows.isEmpty &&
                              controller.errorCode == null,
                          emptyKey: const Key('league-summit-empty'),
                          rows: summitRows,
                          selfRowKey: const Key('league-summit-self-row'),
                          showZone: false,
                          onOpen: _openPlayer,
                          footer: summit['nextCursor'] != null
                              ? PzdLoadingButton(
                                  key: const Key('league-summit-more'),
                                  loading: summitLoading,
                                  onPressed: summitLoading
                                      ? null
                                      : () => controller.loadLeagueSummit(
                                          more: true,
                                        ),
                                  child: Text(copy.leagueLoadMore),
                                )
                              : null,
                        ),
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

final class _SegmentBody extends StatelessWidget {
  const _SegmentBody({
    required this.scrollController,
    required this.headerKey,
    required this.title,
    required this.titleKey,
    required this.stateText,
    required this.stateKey,
    required this.periodText,
    required this.periodKey,
    required this.self,
    required this.pinSelfCard,
    required this.selfKey,
    required this.copy,
    required this.error,
    required this.retryKey,
    required this.retryLoading,
    required this.onRetry,
    required this.loading,
    required this.loadingKey,
    required this.empty,
    required this.emptyKey,
    required this.rows,
    required this.selfRowKey,
    required this.showZone,
    required this.onOpen,
    this.selfFallback,
    this.footer,
  });

  final ScrollController scrollController;
  final Key headerKey;
  final String title;
  final Key titleKey;
  final String stateText;
  final Key stateKey;
  final String periodText;
  final Key periodKey;
  final Map<dynamic, dynamic>? self;
  final bool pinSelfCard;
  final Key selfKey;
  final String? selfFallback;
  final TournamentCopy copy;
  final bool error;
  final Key retryKey;
  final bool retryLoading;
  final VoidCallback? onRetry;
  final bool loading;
  final Key loadingKey;
  final bool empty;
  final Key emptyKey;
  final List<Map<dynamic, dynamic>> rows;
  final Key selfRowKey;
  final bool showZone;
  final Future<void> Function(Map<dynamic, dynamic> row) onOpen;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: headerKey,
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        SizedBox(
          height: 72,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                key: titleKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: GameTokens.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                stateText,
                key: stateKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: GameTokens.textSecondary),
              ),
              Text(
                periodText,
                key: periodKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: GameTokens.textSecondary),
              ),
            ],
          ),
        ),
        if (pinSelfCard && self != null)
          KeyedSubtree(
            key: selfKey,
            child: LeaguePlayerRow(
              row: self!,
              copy: copy,
              zone: showZone ? self!['zone']?.toString() : null,
              summit: !showZone,
              onOpen: () => onOpen(self!),
            ),
          )
        else if (pinSelfCard)
          SizedBox(
            key: selfKey,
            height: 64,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                selfFallback ?? copy.currentPlayerRank,
                style: const TextStyle(color: GameTokens.textSecondary),
              ),
            ),
          ),
        if (error) ...[
          const SizedBox(height: 12),
          PzdLoadingButton(
            key: retryKey,
            loading: retryLoading,
            onPressed: onRetry,
            child: Text(copy.retryConnection),
          ),
        ],
        if (loading)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(copy.boardLoading, key: loadingKey),
          ),
        if (empty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(copy.emptyBoard, key: emptyKey),
          ),
        for (final row in rows)
          KeyedSubtree(
            key: row['self'] == true
                ? selfRowKey
                : ValueKey(
                    '${showZone ? 'league' : 'summit'}-${row['publicId'] ?? row['rank']}',
                  ),
            child: LeaguePlayerRow(
              row: row,
              copy: copy,
              zone: showZone ? row['zone']?.toString() : null,
              summit: !showZone,
              onOpen: () => onOpen(row),
            ),
          ),
        if (footer != null) ...[const SizedBox(height: 16), footer!],
      ],
    );
  }
}

final class _TabChip extends StatelessWidget {
  const _TabChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: PzdLoadingButton(
          loading: false,
          variant: selected
              ? PzdLoadingButtonVariant.filled
              : PzdLoadingButtonVariant.outlined,
          onPressed: onTap,
          child: Text(label, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}
