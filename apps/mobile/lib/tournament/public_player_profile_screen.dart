import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/approved_avatar.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Read-only public identity. Tournament records come only from the server payload.
final class PublicPlayerProfileScreen extends StatefulWidget {
  const PublicPlayerProfileScreen({
    super.key,
    required this.controller,
    required this.publicId,
  });

  final TournamentController controller;
  final String publicId;

  @override
  State<PublicPlayerProfileScreen> createState() =>
      _PublicPlayerProfileScreenState();
}

final class _PublicPlayerProfileScreenState extends State<PublicPlayerProfileScreen> {
  PublicPlayerProfile? _profile;
  var _loading = true;
  var _failed = false;
  var _epoch = -1;
  var _generation = 0;

  @override
  void initState() {
    super.initState();
    _epoch = widget.controller.accountStateEpoch;
    widget.controller.addListener(_onAccount);
    unawaited(_load());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onAccount);
    super.dispose();
  }

  void _onAccount() {
    if (!mounted) return;
    final epoch = widget.controller.accountStateEpoch;
    if (epoch == _epoch) return;
    PublicProfileCache.instance.invalidate(epoch);
    if (ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _profile = null;
      _failed = true;
      _loading = false;
    });
  }

  Future<void> _load() async {
    final generation = ++_generation;
    final epoch = widget.controller.accountStateEpoch;
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'public_profile_opened',
        ),
      ),
    );
    final result = await PublicProfileApi(widget.controller.api).loadPlayer(widget.publicId);
    if (!mounted || generation != _generation || epoch != widget.controller.accountStateEpoch) {
      return;
    }
    final parsed = result.status == 200 ? parsePublicPlayerProfile(result.json) : null;
    setState(() {
      _loading = false;
      _profile = parsed;
      _failed = parsed == null;
    });
  }

  Future<void> _report() async {
    final copy = TournamentCopy.of(context);
    final epoch = widget.controller.accountStateEpoch;
    if (!publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: _epoch,
      currentEpoch: epoch,
    )) {
      return;
    }
    final reason = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final code in const [
              'harassment',
              'cheating',
              'inappropriate_name',
              'inappropriate_image',
              'other',
            ])
              ListTile(
                title: Text(_reportReason(copy, code)),
                onTap: () => Navigator.pop(context, code),
              ),
          ],
        ),
      ),
    );
    if (reason == null || !publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: _epoch,
      currentEpoch: widget.controller.accountStateEpoch,
    )) {
      return;
    }
    final result = await PublicProfileApi(widget.controller.api).report(widget.publicId, reason);
    if (!publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: epoch,
      currentEpoch: widget.controller.accountStateEpoch,
    )) {
      return;
    }
    widget.controller.presentAppFeedback(
      kind: result.status == 201 || result.status == 409
          ? AppFeedbackKind.success
          : AppFeedbackKind.warning,
      message: result.status == 201 || result.status == 409
          ? copy.reportSent
          : copy.profileUnavailable,
    );
  }

  Future<void> _block() async {
    final epoch = widget.controller.accountStateEpoch;
    if (!publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: _epoch,
      currentEpoch: epoch,
    )) {
      return;
    }
    final result = await PublicProfileApi(widget.controller.api).block(widget.publicId);
    if (!mounted || !publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: epoch,
      currentEpoch: widget.controller.accountStateEpoch,
    )) {
      return;
    }
    PublicProfileCache.instance.invalidate(widget.controller.accountStateEpoch);
    if (result.status == 200) {
      widget.controller.hideBlockedPublicIdentity(widget.publicId);
    }
    if (result.status == 200 && ModalRoute.of(context)?.isCurrent == true) {
      Navigator.of(context).pop();
      return;
    }
    widget.controller.presentAppFeedback(
      kind: AppFeedbackKind.warning,
      message: TournamentCopy.of(context).profileUnavailable,
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final profile = _profile;
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
            children: [
              Row(
                children: [
                  IconButton(
                    key: const Key('nav-back'),
                    tooltip: copy.back,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back),
                  ),
                  Expanded(
                    child: Text(
                      copy.publicProfile,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_failed || profile == null) ...[
                Text(copy.profileUnavailable),
                TextButton(
                  key: const Key('public-profile-retry'),
                  onPressed: _load,
                  child: Text(copy.profileRetry),
                ),
              ]
              else ...[
                Row(
                  children: [
                    ApprovedAvatar(
                      api: widget.controller.api,
                      publicId: profile.publicId,
                      revision: profile.avatarRevision,
                      custom: profile.customAvatarPublic,
                      fallbackKey: profile.avatarKey,
                      accountEpoch: widget.controller.accountStateEpoch,
                      size: 72,
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Text(
                        profile.nickname,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Text(copy.showcaseLabel, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (profile.showcase.isEmpty)
                  Text(copy.emptyShowcase)
                else
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final badge in profile.showcase)
                        SizedBox(
                          width: 120,
                          child: Column(
                            children: [
                              BadgeMedallion(
                                badgeId: badge.badgeId,
                                prestige: badge.prestige,
                                earnedCount: badge.earnedCount,
                                prestigeLabel: badge.prestige == null
                                    ? ''
                                    : copy.badgePrestigeName(badge.prestige!),
                                semanticLabel: _badgeName(copy, badge.badgeId),
                                width: 108,
                              ),
                              if (badge.presentation != 'tournament')
                                Text(
                                  badge.presentation == 'practice'
                                      ? copy.practiceBadgeNote
                                      : copy.activityBadgeNote,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: GameTokens.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 20),
                Text(copy.verifiedRecords, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (profile.tournamentRecords.isEmpty)
                  Text(copy.noVerifiedRecord)
                else
                  for (final record in profile.tournamentRecords)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(_difficulty(copy, record.difficulty)),
                      trailing: Text('${record.score}'),
                    ),
                const SizedBox(height: 12),
                OutlinedButton(
                  key: const Key('public-profile-report'),
                  onPressed: _report,
                  child: Text(copy.reportPlayer),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  key: const Key('public-profile-block'),
                  onPressed: _block,
                  child: Text(copy.blockPlayer),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

String _badgeName(TournamentCopy copy, BadgeId id) => switch (id) {
  BadgeId.loyalty => copy.loyaltyBadgeName,
  BadgeId.onTime => copy.onTime,
  BadgeId.practiceMaster => copy.practiceMasterBadgeName,
  BadgeId.tournamentGuru => copy.tournamentGuruBadgeName,
  BadgeId.champion => copy.championBadgeName,
  BadgeId.risingStar => copy.risingStarBadgeName,
  BadgeId.unstoppable => copy.unstoppableBadgeName,
};

String _reportReason(TournamentCopy copy, String code) => switch (code) {
  'harassment' => copy.isTurkish ? 'Taciz' : 'Harassment',
  'cheating' => copy.isTurkish ? 'Hile' : 'Cheating',
  'inappropriate_name' => copy.isTurkish ? 'Uygunsuz ad' : 'Inappropriate name',
  'inappropriate_image' => copy.isTurkish ? 'Uygunsuz görsel' : 'Inappropriate image',
  _ => copy.isTurkish ? 'Diğer' : 'Other',
};

String _difficulty(TournamentCopy copy, String value) => switch (value) {
  'easy' => copy.easy,
  'medium' => copy.medium,
  'hard' => copy.hard,
  _ => value,
};
