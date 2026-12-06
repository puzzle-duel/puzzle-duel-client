import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/profile_hero.dart';
import 'package:puzzle_duel_mobile/tournament/public_player_profile_screen.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Current public nickname, provider photo and showcase for the signed-in player.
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
  var _generation = 0;
  var _previewOpen = false;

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
    ++_generation;
    PublicProfileCache.instance.invalidate(epoch);
    _epoch = epoch;
    setState(() {
      _settings = null;
      _loading = true;
      _failed = false;
      _previewOpen = false;
    });
    if (widget.controller.sessionAuth?.cachedAccess?.isVerified == true) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final epoch = widget.controller.accountStateEpoch;
    final generation = ++_generation;
    if (!publicProfileOwnsEpoch(
      mounted: mounted,
      startedEpoch: _epoch,
      currentEpoch: epoch,
    )) {
      return;
    }
    setState(() {
      _settings = null;
      _loading = true;
      _failed = false;
    });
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
      _settings = parsed;
      _loading = false;
      _failed = parsed == null;
    });
  }

  Future<void> _openPreview() async {
    final settings = _settings;
    final epoch = widget.controller.accountStateEpoch;
    if (settings == null ||
        _previewOpen ||
        widget.controller.sessionAuth?.cachedAccess?.isVerified != true ||
        !publicProfileFeatureEnabled() ||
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
    return ProfileHero(
      nickname: settings.nickname,
      nicknameKey: const Key('own-public-nickname'),
      photoUrl: settings.providerPhotoUrl,
      showcase: settings.showcase,
      verified: true,
      onPreview: _openPreview,
    );
  }
}
