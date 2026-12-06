import 'dart:async';

import 'package:material_ui/material_ui.dart';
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
  var _epoch = -1;
  var _generation = 0;
  var _previewOpen = false;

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
    final cached = PublicProfileCache.instance;
    if (cached.epoch == _epoch && cached.own != null) {
      _settings = cached.own;
      _loading = false;
    }
    unawaited(_load(preserveVisible: _settings != null));
  }

  @override
  void didUpdateWidget(covariant OwnPublicIdentityCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onAccount);
      widget.controller.addListener(_onAccount);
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
      _previewOpen = false;
    });
    if (verified) {
      unawaited(_load());
    }
  }

  bool get _previewFeatureEnabled =>
      widget.previewFeatureEnabled ?? publicProfileFeatureEnabled();

  Future<void> _load({bool preserveVisible = false}) async {
    final epoch = widget.controller.accountStateEpoch;
    final generation = ++_generation;
    if (!publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: _epoch,
      currentEpoch: epoch,
    )) {
      return;
    }
    final keep = preserveVisible && _settings != null;
    if (!keep) {
      setState(() {
        _settings = null;
        _loading = true;
        _failed = false;
      });
    }
    final result = await PublicProfileApi(widget.controller.api).loadOwn();
    if (generation != _generation ||
        !publicProfileOwnsEpoch(
          mounted: mounted,
          startedEpoch: epoch,
          currentEpoch: widget.controller.accountStateEpoch,
        )) {
      return;
    }
    final parsed = result.status == 200
        ? parseOwnPublicSettings(result.json)
        : null;
    if (parsed != null) {
      PublicProfileCache.instance
        ..epoch = epoch
        ..own = parsed;
    }
    setState(() {
      if (parsed != null) {
        _settings = parsed;
        _loading = false;
        _failed = false;
      } else if (!keep) {
        _settings = null;
        _loading = false;
        _failed = true;
      }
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
          TextButton(
            key: const Key('own-public-retry'),
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => _load(),
            child: Text(copy.profileRetry),
          ),
        ],
      );
    }
    final limited = !settings.visibilityTermsAccepted;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ProfileHero(
          nickname: settings.nickname,
          nicknameKey: const Key('own-public-nickname'),
          photoUrl: settings.providerPhotoUrl,
          showcase: settings.showcase,
          verified: true,
          onPreview: _openPreview,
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
          width: 112,
          height: 112,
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
