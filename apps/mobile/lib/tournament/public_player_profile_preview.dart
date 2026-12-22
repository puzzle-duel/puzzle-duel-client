import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_progress.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_detail_content.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/pzd_loading_button.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

const int _previewCacheLimit = 16;

final class PublicProfilePreviewCache {
  PublicProfilePreviewCache._();
  static final instance = PublicProfilePreviewCache._();

  int epoch = -1;
  final Map<String, PublicPlayerProfile> _items = {};

  void bind(int nextEpoch) {
    if (epoch != nextEpoch) {
      epoch = nextEpoch;
      _items.clear();
    }
  }

  PublicPlayerProfile? read(int nextEpoch, String publicId) {
    bind(nextEpoch);
    return _items[publicId];
  }

  void write(int nextEpoch, PublicPlayerProfile profile) {
    bind(nextEpoch);
    if (_items.length >= _previewCacheLimit &&
        !_items.containsKey(profile.publicId)) {
      _items.remove(_items.keys.first);
    }
    _items[profile.publicId] = profile;
  }
}

BadgeProgress? publicShowcaseBadgeProgress(PublicShowcaseBadge badge) {
  BadgeDefinition? definition;
  for (final item in kBadgeCatalog) {
    if (item.id == badge.badgeId) {
      definition = item;
      break;
    }
  }
  if (definition == null || badge.earnedCount <= 0) return null;
  return BadgeProgress(
    definition: definition,
    earnedCount: badge.earnedCount,
    repeatable: true,
    provenance: BadgeProvenance.serverAward,
    verified: true,
  );
}

void showPublicShowcaseBadgeDetail(
  BuildContext context,
  PublicShowcaseBadge badge,
  TournamentCopy copy,
) {
  final progress = publicShowcaseBadgeProgress(badge);
  if (progress == null) return;
  unawaited(
    DiagnosticRuntime.logger.log(
      LogEvent(
        level: LogLevel.info,
        code: LogCode.screenOpened,
        operation: 'public_profile_badge_detail_opened',
      ),
    ),
  );
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: GameTokens.surfaceHigh,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(GameTokens.radiusLg),
      ),
    ),
    builder: (context) {
      final height = MediaQuery.sizeOf(context).height * 0.85;
      return SafeArea(
        child: SizedBox(
          height: height,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        progress.definition.name(copy),
                        key: const Key('badge-detail-title'),
                        style: Theme.of(context).textTheme.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    TextButton(
                      key: const Key('badge-detail-close'),
                      onPressed: () => Navigator.pop(context),
                      child: Text(copy.back),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: BadgeDetailContent(badge: progress, copy: copy),
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> showPublicPlayerProfilePreview({
  required BuildContext context,
  required TournamentController controller,
  required String publicId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: GameTokens.bgDeep,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(GameTokens.radiusLg),
      ),
    ),
    builder: (context) {
      return PublicPlayerProfilePreview(
        controller: controller,
        publicId: publicId,
      );
    },
  );
}

final class PublicPlayerProfilePreview extends StatefulWidget {
  const PublicPlayerProfilePreview({
    super.key,
    required this.controller,
    required this.publicId,
    this.loader,
  });

  final TournamentController controller;
  final String publicId;
  final Future<PublicPlayerProfile?> Function(String publicId)? loader;

  @override
  State<PublicPlayerProfilePreview> createState() =>
      _PublicPlayerProfilePreviewState();
}

final class _PublicPlayerProfilePreviewState
    extends State<PublicPlayerProfilePreview> {
  PublicPlayerProfile? _profile;
  var _loading = true;
  var _failed = false;
  var _generation = 0;
  var _epoch = -1;
  var _closed = false;

  @override
  void initState() {
    super.initState();
    _epoch = widget.controller.accountStateEpoch;
    widget.controller.addListener(_onAccount);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant PublicPlayerProfilePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.publicId != widget.publicId ||
        oldWidget.controller != widget.controller) {
      ++_generation;
      _epoch = widget.controller.accountStateEpoch;
      _profile = null;
      _failed = false;
      _loading = true;
      unawaited(_load());
    }
  }

  @override
  void dispose() {
    _closed = true;
    ++_generation;
    widget.controller.removeListener(_onAccount);
    super.dispose();
  }

  void _onAccount() {
    if (!mounted || _closed) return;
    if (widget.controller.accountStateEpoch != _epoch) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final epoch = widget.controller.accountStateEpoch;
    final publicId = widget.publicId;
    final cached = PublicProfilePreviewCache.instance.read(epoch, publicId);
    if (cached != null && mounted && !_closed) {
      setState(() {
        _profile = cached;
        _loading = false;
        _failed = false;
      });
    }
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'public_profile_preview_opened',
        ),
      ),
    );
    PublicPlayerProfile? parsed;
    try {
      if (widget.loader != null) {
        parsed = await widget.loader!(publicId);
      } else {
        final result = await PublicProfileApi(widget.controller.api)
            .loadPlayer(publicId);
        parsed = result.status == 200
            ? parsePublicPlayerProfile(result.json)
            : null;
      }
    } catch (_) {
      parsed = null;
    }
    if (_closed ||
        !mounted ||
        generation != _generation ||
        publicId != widget.publicId ||
        epoch != widget.controller.accountStateEpoch) {
      return;
    }
    if (parsed == null || parsed.publicId != publicId) {
      setState(() {
        _loading = false;
        _failed = _profile == null;
      });
      return;
    }
    PublicProfilePreviewCache.instance.write(epoch, parsed);
    setState(() {
      _profile = parsed;
      _loading = false;
      _failed = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final profile = _profile;
    final height = MediaQuery.sizeOf(context).height * 0.92;
    return SafeArea(
      child: SizedBox(
        key: const Key('public-profile-preview-sheet'),
        height: height,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      copy.publicProfile,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: GameTokens.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('public-profile-preview-close'),
                    onPressed: () => Navigator.pop(context),
                    child: Text(copy.closeProfilePreview),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                children: [
                  if (_loading && profile == null)
                    const Padding(
                      padding: EdgeInsets.only(top: 48),
                      child: Center(
                        child: CircularProgressIndicator(
                          key: Key('public-profile-preview-loading'),
                        ),
                      ),
                    )
                  else if (_failed || profile == null) ...[
                    Text(
                      copy.profileUnavailable,
                      key: const Key('public-profile-preview-error'),
                    ),
                    PzdLoadingButton(
                      key: const Key('public-profile-preview-retry'),
                      loading: _loading,
                      onPressed: _loading ? null : _load,
                      child: Text(copy.profileRetry),
                    ),
                  ] else ...[
                    ProfileHero(
                      nickname: profile.nickname,
                      photoUrl: profile.providerPhotoUrl,
                      showcase: profile.showcase,
                      publicProgression: profile.progression,
                      leagueId: profile.leagueId,
                      leagueDivision: profile.leagueDivision,
                      onShowcaseBadgeTap: (badge) =>
                          showPublicShowcaseBadgeDetail(context, badge, copy),
                    ),
                    const SizedBox(height: 16),
                    PublicProfileCompetitionBlock(profile: profile, copy: copy),
                    const SizedBox(height: 16),
                    Text(
                      copy.verifiedRecords,
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    if (profile.tournamentRecords.isEmpty)
                      Text(
                        copy.noVerifiedRecord,
                        key: const Key('public-records-empty'),
                      )
                    else
                      for (final record in profile.tournamentRecords)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: PublicTournamentRecordCard(
                            key: Key('public-record-${record.difficulty}'),
                            record: record,
                          ),
                        ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class PublicProfileCompetitionBlock extends StatelessWidget {
  const PublicProfileCompetitionBlock({
    super.key,
    required this.profile,
    required this.copy,
  });

  final PublicPlayerProfile profile;
  final TournamentCopy copy;

  @override
  Widget build(BuildContext context) {
    final competition = profile.competition;
    final leagueLabel = profile.leagueId == null
        ? null
        : leagueTierLabel(
            leagueId: profile.leagueId!,
            division: profile.leagueDivision,
            turkish: copy.isTurkish,
          );
    return Column(
      key: const Key('public-profile-competition'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (leagueLabel != null)
          Text(
            leagueLabel,
            key: const Key('public-profile-league'),
            style: const TextStyle(
              color: GameTokens.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        if (competition == null)
          Text(
            copy.competitionUnavailable,
            key: const Key('public-profile-competition-unavailable'),
            style: const TextStyle(color: GameTokens.textSecondary),
          )
        else ...[
          if (competition.leagueRank != null)
            Text(
              '${copy.leagueRankLabel}: #${competition.leagueRank}',
              key: const Key('public-profile-league-rank'),
            ),
          if (competition.summitRank != null)
            Text(
              '${copy.summitRankLabel}: #${competition.summitRank}',
              key: const Key('public-profile-summit-rank'),
            ),
          if (competition.weeklyScore != null)
            Text(
              '${copy.weeklyScoreLabel}: ${competition.weeklyScore}',
              key: const Key('public-profile-weekly-score'),
            ),
        ],
      ],
    );
  }
}
