import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/pzd_loading_button.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_player_profile_screen.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Current public nickname, provider photo and showcase for the signed-in player.
final class OwnPublicIdentityCard extends StatefulWidget {
  const OwnPublicIdentityCard({
    super.key,
    required this.controller,
    this.previewFeatureEnabled,
    this.reloadToken = 0,
    this.onManageVisibility,
  });

  final TournamentController controller;

  /// Null follows the compile-time public-profile flag. Widget tests pass
  /// true because that flag defaults off outside staging builds.
  final bool? previewFeatureEnabled;

  /// Same-account refresh, edit return and preview return. Does not recreate
  /// the element, so an in-flight response can replace settings without
  /// collapsing the hero.
  final int reloadToken;

  final VoidCallback? onManageVisibility;

  @override
  State<OwnPublicIdentityCard> createState() => _OwnPublicIdentityCardState();
}

final class _OwnPublicIdentityCardState extends State<OwnPublicIdentityCard>
    with AutomaticKeepAliveClientMixin {
  OwnPublicSettings? _settings;
  var _loading = true;
  var _failed = false;
  var _stale = false;
  var _retrying = false;
  var _epoch = -1;
  var _generation = 0;
  var _previewOpen = false;
  TournamentController? _loadOwner;

  /// ListView unmounts children that leave the cache. Losing this state
  /// rebuilt a short spinner, shrank maxScrollExtent and clamped the offset
  /// toward the top. Keeping the element alive preserves height and skips
  /// the extra GET.
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _epoch = widget.controller.accountStateEpoch;
    widget.controller.addListener(_onAccount);
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant OwnPublicIdentityCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onAccount);
      widget.controller.addListener(_onAccount);
      ++_generation;
      _loadOwner = null;
      _epoch = widget.controller.accountStateEpoch;
      final verified =
          widget.controller.sessionAuth?.cachedAccess?.isVerified == true;
      setState(() {
        _settings = null;
        _stale = false;
        _failed = !verified;
        _loading = verified;
        _previewOpen = false;
      });
      if (verified) unawaited(_load());
      return;
    }
    if (widget.reloadToken != oldWidget.reloadToken) {
      unawaited(_load(preserveVisible: _settings != null));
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
    _epoch = epoch;
    final verified =
        widget.controller.sessionAuth?.cachedAccess?.isVerified == true;
    setState(() {
      _settings = null;
      _loading = verified;
      _failed = false;
      _stale = false;
      _previewOpen = false;
    });
    if (verified) {
      unawaited(_load());
    }
  }

  bool get _previewFeatureEnabled =>
      widget.previewFeatureEnabled ?? publicProfileFeatureEnabled();

  bool _ownsLoad(TournamentController owner, int epoch, int generation) {
    return mounted &&
        identical(owner, widget.controller) &&
        identical(owner, _loadOwner) &&
        generation == _generation &&
        epoch == _epoch &&
        epoch == widget.controller.accountStateEpoch;
  }

  Future<void> _load({bool preserveVisible = false}) async {
    final owner = widget.controller;
    final epoch = owner.accountStateEpoch;
    final generation = ++_generation;
    _loadOwner = owner;
    _retrying = true;
    if (mounted) setState(() {});
    try {
      await _loadBody(
        owner: owner,
        epoch: epoch,
        generation: generation,
        preserveVisible: preserveVisible,
      );
    } finally {
      if (mounted) setState(() => _retrying = false);
    }
  }

  Future<void> _loadBody({
    required TournamentController owner,
    required int epoch,
    required int generation,
    required bool preserveVisible,
  }) async {
    if (!publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: _epoch,
      currentEpoch: epoch,
    )) {
      return;
    }
    final keep =
        preserveVisible &&
        _settings != null &&
        identical(owner, widget.controller);
    if (!keep) {
      setState(() {
        _settings = null;
        _loading = true;
        _failed = false;
        _stale = false;
      });
    }
    final result = await OwnPublicSettingsCoordinator.instance.fetch(
      api: owner.api,
      epoch: epoch,
      force: true,
    );
    if (!_ownsLoad(owner, epoch, generation)) return;
    final parsed = result.status == 200
        ? parseOwnPublicSettings(result.json)
        : null;
    final applied = parsed != null;
    final transient = publicProfileRefreshIsTransient(
      status: result.status,
      parsed: applied,
      category: result.category,
    );
    if (applied) {
      PublicProfileCache.instance
        ..epoch = epoch
        ..own = parsed;
      setState(() {
        _settings = parsed;
        _loading = false;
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
    PublicProfileCache.instance.invalidate(epoch);
    setState(() {
      _settings = null;
      _loading = false;
      _failed = true;
      _stale = false;
    });
  }

  Future<void> _openPreview() async {
    final settings = _settings;
    final epoch = widget.controller.accountStateEpoch;
    if (settings == null ||
        _previewOpen ||
        widget.controller.sessionAuth?.cachedAccess?.isVerified != true ||
        !_previewFeatureEnabled ||
        !publicProfileOwnsEpoch(
          mounted: mounted,
          startedEpoch: _epoch,
          currentEpoch: epoch,
        )) {
      return;
    }
    _previewOpen = true;
    try {
      await Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          settings: const RouteSettings(name: 'public-profile-preview'),
          builder: (context) => PublicPlayerProfileScreen(
            controller: widget.controller,
            publicId: settings.publicId,
            preview: true,
            visibilityLimited: !settings.visibilityTermsAccepted,
            showcaseHidden:
                !settings.visibilityTermsAccepted &&
                settings.showcase.isNotEmpty,
          ),
        ),
      );
    } finally {
      if (mounted && epoch == widget.controller.accountStateEpoch) {
        _previewOpen = false;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final copy = TournamentCopy.of(context);
    final settings = _settings;
    if (_loading) {
      return const _ProfileHeroSkeleton();
    }
    if (_failed || settings == null) {
      return Column(
        key: const Key('own-public-error'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_failed ? copy.profileUnavailable : copy.publicProfileEmpty),
          PzdLoadingButton(
            key: const Key('own-public-retry'),
            variant: PzdLoadingButtonVariant.text,
            loading: _retrying || _loading,
            onPressed: () => _load(preserveVisible: _settings != null),
            child: Text(copy.profileRetry),
          ),
        ],
      );
    }
    final limited = !settings.visibilityTermsAccepted;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_stale)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(
              children: [
                Text(
                  copy.profileStale,
                  key: const Key('own-public-stale'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: GameTokens.textSecondary),
                ),
                PzdLoadingButton(
                  key: const Key('own-public-retry'),
                  variant: PzdLoadingButtonVariant.text,
                  loading: _retrying || _loading,
                  onPressed: () => _load(preserveVisible: true),
                  child: Text(copy.profileRetry),
                ),
              ],
            ),
          ),
        ProfileHero(
          nickname: settings.nickname,
          nicknameKey: const Key('own-public-nickname'),
          photoUrl: settings.providerPhotoUrl,
          showcase: settings.showcase,
          verified: true,
          onPreview: _openPreview,
          privateProgression: settings.progression,
          leagueId: settings.leagueId,
          leagueDivision: settings.leagueDivision,
        ),
        if (limited)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Column(
              children: [
                Text(
                  settings.visibilityTermsApproved
                      ? copy.visibilityLimitedNotice
                      : copy.termsNotApproved,
                  key: const Key('own-visibility-limited'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: GameTokens.textSecondary),
                ),
                if (widget.onManageVisibility != null)
                  TextButton(
                    key: const Key('own-visibility-settings'),
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: widget.onManageVisibility,
                    child: Text(copy.visibilitySettingsAction),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// First-load placeholder with the same photo, name, action and showcase
/// bands as [ProfileHero], so content below does not jump when settings arrive.
final class _ProfileHeroSkeleton extends StatelessWidget {
  const _ProfileHeroSkeleton();

  @override
  Widget build(BuildContext context) {
    return const Column(
      key: Key('own-public-loading'),
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(height: 12),
        SizedBox(
          // Match ProfileFrame.profileOuterSize while settings load.
          width: ProfileFrame.profileOuterSize,
          height: ProfileFrame.profileOuterSize,
          child: Center(child: CircularProgressIndicator()),
        ),
        SizedBox(height: 12),
        SizedBox(height: 28),
        SizedBox(height: 24),
        SizedBox(height: 12),
        SizedBox(height: 48),
        SizedBox(height: 16),
        SizedBox(height: 160),
      ],
    );
  }
}
