import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/approved_avatar.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Current public nickname, bundled avatar and showcase for the signed-in player.
final class OwnPublicIdentityCard extends StatefulWidget {
  const OwnPublicIdentityCard({super.key, required this.controller});

  final TournamentController controller;

  @override
  State<OwnPublicIdentityCard> createState() => _OwnPublicIdentityCardState();
}

final class _OwnPublicIdentityCardState extends State<OwnPublicIdentityCard> {
  OwnPublicSettings? _settings;
  var _loading = true;
  var _failed = false;
  var _epoch = -1;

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
    if (epoch == _epoch && PublicProfileCache.instance.own != null) {
      setState(() => _settings = PublicProfileCache.instance.own);
      return;
    }
    if (epoch != _epoch) {
      PublicProfileCache.instance.invalidate(epoch);
      _epoch = epoch;
      setState(() {
        _settings = null;
        _loading = true;
        _failed = false;
      });
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final epoch = widget.controller.accountStateEpoch;
    if (!publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: _epoch,
      currentEpoch: epoch,
    )) {
      return;
    }
    final cached = PublicProfileCache.instance;
    if (cached.epoch == epoch && cached.own != null) {
      setState(() {
        _settings = cached.own;
        _loading = false;
        _failed = false;
      });
      return;
    }
    final result = await PublicProfileApi(widget.controller.api).loadOwn();
    if (!publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: epoch,
      currentEpoch: widget.controller.accountStateEpoch,
    )) {
      return;
    }
    final parsed = result.status == 200 ? parseOwnPublicSettings(result.json) : null;
    if (parsed != null) {
      PublicProfileCache.instance
        ..epoch = epoch
        ..own = parsed;
    }
    setState(() {
      _settings = parsed;
      _loading = false;
      _failed = parsed == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final settings = _settings;
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_failed || settings == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_failed ? copy.profileUnavailable : copy.publicProfileEmpty),
          TextButton(
            key: const Key('own-public-retry'),
            onPressed: _load,
            child: Text(copy.profileRetry),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            ApprovedAvatar(
              api: widget.controller.api,
              publicId: settings.publicId,
              revision: settings.avatarRevision,
              custom: settings.customAvatarPublic,
              fallbackKey: settings.avatarKey,
              accountEpoch: widget.controller.accountStateEpoch,
              size: 56,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                settings.nickname,
                key: const Key('own-public-nickname'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
          ],
        ),
        if (settings.showcase.isEmpty)
          Text(copy.emptyShowcase, style: const TextStyle(color: GameTokens.textMuted))
        else
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                for (final badge in settings.showcase)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: BadgeMedallion(
                      badgeId: badge.badgeId,
                      prestige: badge.prestige,
                      earnedCount: badge.earnedCount,
                      prestigeLabel: '',
                      semanticLabel: badge.badgeId.wire,
                      width: 56,
                      showPrestigeLabel: false,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
