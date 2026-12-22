import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/pzd_loading_button.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_player_profile_preview.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Read-only public identity. Tournament records come only from the server payload.
final class PublicPlayerProfileScreen extends StatefulWidget {
  const PublicPlayerProfileScreen({
    super.key,
    required this.controller,
    required this.publicId,
    this.preview = false,
    this.visibilityLimited = false,
    this.showcaseHidden = false,
    this.reloadToken = 0,
  });

  final TournamentController controller;
  final String publicId;
  final bool preview;

  /// Own preview only. Other players never receive the viewer's consent state.
  final bool visibilityLimited;

  /// Own preview only, when private settings still contain a showcase that the
  /// public projection omitted.
  final bool showcaseHidden;

  /// Same-screen refresh. Does not recreate the element.
  final int reloadToken;

  @override
  State<PublicPlayerProfileScreen> createState() =>
      _PublicPlayerProfileScreenState();
}

final class _PublicPlayerProfileScreenState
    extends State<PublicPlayerProfileScreen> {
  PublicPlayerProfile? _profile;
  var _loading = true;
  var _failed = false;
  var _stale = false;
  var _epoch = -1;
  var _generation = 0;
  var _reportInFlight = false;
  var _blockInFlight = false;
  var _retrying = false;

  @override
  void initState() {
    super.initState();
    _epoch = widget.controller.accountStateEpoch;
    widget.controller.addListener(_onAccount);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant PublicPlayerProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller ||
        oldWidget.publicId != widget.publicId) {
      oldWidget.controller.removeListener(_onAccount);
      widget.controller.addListener(_onAccount);
      ++_generation;
      _epoch = widget.controller.accountStateEpoch;
      setState(() {
        _profile = null;
        _stale = false;
        _failed = false;
        _loading = true;
      });
      unawaited(_load());
      return;
    }
    if (widget.reloadToken != oldWidget.reloadToken) {
      unawaited(_load());
    }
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
    ++_generation;
    PublicProfileCache.instance.invalidate(epoch);
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    if (route != null && navigator.canPop()) {
      navigator.popUntil((candidate) => candidate == route);
      if (route.isActive) {
        navigator.removeRoute(route);
      }
      return;
    }
    setState(() {
      _profile = null;
      _failed = true;
      _loading = false;
      _stale = false;
    });
  }

  Future<void> _load() async {
    final owner = widget.controller;
    final epoch = owner.accountStateEpoch;
    if (!mounted || epoch != _epoch || !identical(owner, widget.controller)) {
      return;
    }
    _retrying = true;
    if (mounted) setState(() {});
    try {
      final generation = ++_generation;
      final keep = _profile != null;
      if (!keep) {
        setState(() {
          _profile = null;
          _loading = true;
          _failed = false;
          _stale = false;
        });
      }
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.info,
            code: LogCode.screenOpened,
            operation: widget.preview
                ? 'public_profile_preview_opened'
                : 'public_profile_opened',
          ),
        ),
      );
      final result = await PublicProfileApi(owner.api)
          .loadPlayer(widget.publicId);
      if (!mounted ||
          generation != _generation ||
          !identical(owner, widget.controller) ||
          epoch != widget.controller.accountStateEpoch) {
        return;
      }
      final parsed = result.status == 200
          ? parsePublicPlayerProfile(result.json)
          : null;
      final matching = parsed?.publicId == widget.publicId ? parsed : null;
      final applied = matching != null;
      final transient = publicProfileRefreshIsTransient(
        status: result.status,
        parsed: parsed != null && applied,
        category: result.category,
      );
      if (applied) {
        setState(() {
          _loading = false;
          _profile = matching;
          _failed = false;
          _stale = false;
        });
        return;
      }
      if (transient && keep) {
        setState(() {
          _loading = false;
          _failed = false;
          _stale = true;
        });
        return;
      }
      setState(() {
        _loading = false;
        _profile = null;
        _failed = true;
        _stale = false;
      });
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Future<void> _report() async {
    if (widget.preview || _reportInFlight) return;
    setState(() => _reportInFlight = true);
    try {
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
      if (reason == null ||
          !publicProfileOwnsEpoch(
            mounted: mounted,
            startedEpoch: _epoch,
            currentEpoch: widget.controller.accountStateEpoch,
          )) {
        return;
      }
      final result = await PublicProfileApi(widget.controller.api)
          .report(widget.publicId, reason);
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
    } finally {
      if (mounted) setState(() => _reportInFlight = false);
    }
  }

  Future<void> _block() async {
    if (widget.preview || _blockInFlight) return;
    setState(() => _blockInFlight = true);
    try {
      final epoch = widget.controller.accountStateEpoch;
      if (!publicProfileOwnsEpoch(
        mounted: mounted,
        startedEpoch: _epoch,
        currentEpoch: epoch,
      )) {
        return;
      }
      final result = await PublicProfileApi(widget.controller.api)
          .block(widget.publicId);
      if (!mounted ||
          !publicProfileOwnsEpoch(
            mounted: mounted,
            startedEpoch: epoch,
            currentEpoch: widget.controller.accountStateEpoch,
          )) {
        return;
      }
      PublicProfileCache.instance.invalidate(
        widget.controller.accountStateEpoch,
      );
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
    } finally {
      if (mounted) setState(() => _blockInFlight = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final profile = _profile;
    final ownPreview = widget.preview;
    final hiddenShowcase = ownPreview && widget.showcaseHidden;
    final limitedProjection = ownPreview && widget.visibilityLimited;
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 20, 0),
                child: Row(
                  children: [
                    IconButton(
                      key: const Key('nav-back'),
                      tooltip: copy.back,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back),
                    ),
                    Expanded(
                      child: Text(
                        widget.preview
                            ? copy.previewProfileTitle
                            : copy.publicProfile,
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.preview)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    copy.publicPreviewExplanation,
                    style: const TextStyle(color: GameTokens.textSecondary),
                  ),
                ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  children: [
                    if (_loading)
                      const _PublicProfileSkeleton()
                    else if (_failed || profile == null) ...[
                      Text(copy.profileUnavailable),
                      PzdLoadingButton(
                        key: const Key('public-profile-retry'),
                        variant: PzdLoadingButtonVariant.text,
                        loading: _retrying || _loading,
                        onPressed: _load,
                        child: Text(copy.profileRetry),
                      ),
                    ] else ...[
                      if (_stale)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Column(
                            children: [
                              Text(
                                copy.profileStale,
                                key: const Key('public-profile-stale'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: GameTokens.textSecondary,
                                ),
                              ),
                              PzdLoadingButton(
                                key: const Key('public-profile-retry'),
                                variant: PzdLoadingButtonVariant.text,
                                loading: _retrying || _loading,
                                onPressed: _load,
                                child: Text(copy.profileRetry),
                              ),
                            ],
                          ),
                        ),
                      if (limitedProjection && !hiddenShowcase)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            copy.previewVisibilityLimited,
                            key: const Key('preview-visibility-limited'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: GameTokens.textSecondary,
                            ),
                          ),
                        ),
                      ProfileHero(
                        nickname: profile.nickname,
                        photoUrl: profile.providerPhotoUrl,
                        showcase: profile.showcase,
                        emptyShowcaseLabel: hiddenShowcase
                            ? copy.previewShowcaseHidden
                            : null,
                        publicProgression: profile.progression,
                        leagueId: profile.leagueId,
                        leagueDivision: profile.leagueDivision,
                        onShowcaseBadgeTap: (badge) =>
                            showPublicShowcaseBadgeDetail(context, badge, copy),
                      ),
                      const SizedBox(height: 16),
                      PublicProfileCompetitionBlock(
                        profile: profile,
                        copy: copy,
                      ),
                      const SizedBox(height: 24),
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
                      if (!widget.preview) ...[
                        const SizedBox(height: 12),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 16,
                          runSpacing: 8,
                          children: [
                            PzdLoadingButton(
                              key: const Key('public-profile-report'),
                              variant: PzdLoadingButtonVariant.text,
                              loading: _reportInFlight,
                              onPressed: _report,
                              child: Text(copy.reportPlayer),
                            ),
                            PzdLoadingButton(
                              key: const Key('public-profile-block'),
                              variant: PzdLoadingButtonVariant.text,
                              loading: _blockInFlight,
                              onPressed: _block,
                              child: Text(copy.blockPlayer),
                            ),
                          ],
                        ),
                      ],
                    ],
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

final class _PublicProfileSkeleton extends StatelessWidget {
  const _PublicProfileSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      key: Key('public-profile-loading'),
      children: [
        SizedBox(height: 12),
        SizedBox(
          width: ProfileFrame.profileOuterSize,
          height: ProfileFrame.profileOuterSize,
          child: Center(child: CircularProgressIndicator()),
        ),
        SizedBox(height: 12),
        SizedBox(height: 28),
        SizedBox(height: 16),
        SizedBox(height: 160),
      ],
    );
  }
}

String _reportReason(TournamentCopy copy, String code) => switch (code) {
  'harassment' => copy.isTurkish ? 'Taciz' : 'Harassment',
  'cheating' => copy.isTurkish ? 'Hile' : 'Cheating',
  'inappropriate_name' => copy.isTurkish ? 'Uygunsuz ad' : 'Inappropriate name',
  'inappropriate_image' =>
    copy.isTurkish ? 'Uygunsuz görsel' : 'Inappropriate image',
  _ => copy.isTurkish ? 'Diğer' : 'Other',
};
