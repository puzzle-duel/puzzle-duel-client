import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/action_single_flight.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/pzd_loading_button.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_progress.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Edit nickname, badge showcase, and visibility consent.
/// Provider photo is read-only (Google OIDC picture when available).
final class PublicProfileEditor extends StatefulWidget {
  const PublicProfileEditor({
    super.key,
    required this.controller,
    required this.earned,
  });

  final TournamentController controller;
  final List<BadgeProgress> earned;

  @override
  State<PublicProfileEditor> createState() => _PublicProfileEditorState();
}

final class _PublicProfileEditorState extends State<PublicProfileEditor> {
  final _nickname = TextEditingController();
  OwnPublicSettings? _settings;
  List<BadgeId> _showcase = const [];
  var _terms = false;
  var _loading = true;
  var _failed = false;
  var _saving = false;
  var _retrying = false;
  String? _unblockingId;
  var _epoch = -1;
  final _saveFlight = ActionSingleFlight<void>();
  final _unblockFlight = ActionSingleFlight<void>();

  bool _owns(int epoch) => publicProfileOwnsEpoch(
    mounted: mounted,
    startedEpoch: epoch,
    currentEpoch: widget.controller.accountStateEpoch,
  );

  bool get _verified =>
      widget.controller.sessionAuth?.cachedAccess?.isVerified == true;
  bool get _busy => _saving;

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
    _nickname.dispose();
    super.dispose();
  }

  void _onAccount() {
    if (!mounted) return;
    final epoch = widget.controller.accountStateEpoch;
    if (epoch == _epoch) return;
    PublicProfileCache.instance.invalidate(epoch);
    ProviderPhoto.clearImageCache();
    final route = ModalRoute.of(context);
    if (route?.isCurrent == true) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _settings = null;
      _failed = true;
      _loading = false;
    });
  }

  Future<void> _load() async {
    final epoch = widget.controller.accountStateEpoch;
    final result = await OwnPublicSettingsCoordinator.instance.fetch(
      api: widget.controller.api,
      epoch: epoch,
      force: true,
    );
    if (!_owns(epoch)) return;
    final parsed = result.status == 200
        ? parseOwnPublicSettings(result.json)
        : null;
    if (parsed != null) {
      PublicProfileCache.instance
        ..epoch = epoch
        ..own = parsed;
    }
    setState(() {
      _loading = false;
      _failed = parsed == null;
      _settings = parsed;
      _nickname.text = parsed?.nickname ?? '';
      _showcase = [
        for (final badge in parsed?.showcase ?? const []) badge.badgeId,
      ];
      _terms = parsed?.visibilityTermsAccepted ?? false;
    });
  }

  List<BadgeProgress> get _choices {
    return [
      for (final badge in widget.earned)
        if (badge.earned && (_verified || badge.definition.id.guestEligible))
          badge,
    ];
  }

  Future<void> _save() {
    return _saveFlight.run(
      _saveBody,
      epoch: widget.controller.accountStateEpoch,
    );
  }

  Future<void> _saveBody() async {
    final settings = _settings;
    final copy = TournamentCopy.of(context);
    if (settings == null || _busy) return;
    final payload = <String, Object?>{
      'profileRevision': settings.profileRevision,
    };
    if (_nickname.text != settings.nickname) {
      payload['nickname'] = _nickname.text;
    }
    if (!_sameShowcase(_showcase, settings.showcase)) {
      payload['showcaseBadgeIds'] = [for (final id in _showcase) id.wire];
    }
    if (settings.visibilityTermsApproved &&
        _terms != settings.visibilityTermsAccepted) {
      payload['acceptVisibilityTerms'] = _terms;
    }
    if (payload.length == 1) {
      widget.controller.presentAppFeedback(
        kind: AppFeedbackKind.success,
        message: copy.profileSaved,
      );
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
      return;
    }
    final epoch = widget.controller.accountStateEpoch;
    if (!_owns(epoch)) return;
    setState(() => _saving = true);
    try {
      final result = await PublicProfileApi(widget.controller.api)
          .saveOwn(payload);
      if (!mounted || !_owns(epoch)) return;
      if (result.status == 200) {
        final saved = parseOwnPublicSettings(result.json);
        if (saved != null) {
          PublicProfileCache.instance.publish(epoch, saved);
          _applyServerSettings(saved);
        } else {
          final synced = await _syncAuthoritativeSettings(epoch);
          if (!synced && mounted) {
            widget.controller.presentAppFeedback(
              kind: AppFeedbackKind.warning,
              message: copy.profileSyncFailed,
            );
            return;
          }
        }
        if (!mounted || !_owns(epoch)) return;
        widget.controller.presentAppFeedback(
          kind: AppFeedbackKind.success,
          message: copy.profileSaved,
        );
        if (ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop();
        }
        return;
      }
      if (!mounted || !_owns(epoch)) return;
      final code = result.json is Map
          ? (result.json as Map)['error']?.toString()
          : null;
      widget.controller.presentAppFeedback(
        kind: AppFeedbackKind.warning,
        message: copy.nicknameError(code),
      );
      if (code == 'REVISION_CONFLICT') unawaited(_load());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _retry() {
    return _saveFlight.run(() async {
      if (mounted) setState(() => _retrying = true);
      try {
        await _load();
      } finally {
        if (mounted) setState(() => _retrying = false);
      }
    }, epoch: widget.controller.accountStateEpoch);
  }

  Future<void> _unblock(String publicId) {
    return _unblockFlight.run(() async {
      final epoch = widget.controller.accountStateEpoch;
      if (!_owns(epoch)) return;
      if (mounted) setState(() => _unblockingId = publicId);
      try {
        await PublicProfileApi(widget.controller.api).unblock(publicId);
        if (!_owns(epoch)) return;
        widget.controller.releaseBlockedPublicIdentity(publicId);
        PublicProfileCache.instance.invalidate(epoch);
        unawaited(_load());
      } finally {
        if (mounted) setState(() => _unblockingId = null);
      }
    }, epoch: widget.controller.accountStateEpoch);
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final settings = _settings;
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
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
                            copy.editProfile,
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                        ),
                      ],
                    ),
                    if (settings == null) ...[
                      Text(
                        _failed
                            ? copy.profileUnavailable
                            : copy.publicProfileEmpty,
                      ),
                      PzdLoadingButton(
                        key: const Key('public-profile-retry'),
                        variant: PzdLoadingButtonVariant.text,
                        loading: _retrying,
                        onPressed: _retry,
                        child: Text(copy.profileRetry),
                      ),
                    ] else ...[
                      Center(
                        child: ProviderPhoto(
                          key: const Key('provider-photo-readonly'),
                          photoUrl: settings.providerPhotoUrl,
                          size: 72,
                          semanticLabel: copy.providerPhotoLabel,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        copy.providerPhotoReadOnlyHint,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: GameTokens.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(copy.nicknameLabel),
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('public-nickname'),
                        controller: _nickname,
                        maxLength: 20,
                        decoration: const InputDecoration(counterText: ''),
                      ),
                      const SizedBox(height: 16),
                      Text(copy.showcaseLabel),
                      Text(
                        copy.showcaseHint,
                        style: const TextStyle(
                          color: GameTokens.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_choices.isEmpty)
                        Text(copy.emptyShowcase)
                      else
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final badge in _choices)
                              FilterChip(
                                label: Text(_name(copy, badge.definition.id)),
                                selected: _showcase.contains(
                                  badge.definition.id,
                                ),
                                onSelected: (selected) => setState(() {
                                  final id = badge.definition.id;
                                  if (selected) {
                                    if (_showcase.length < 3 &&
                                        !_showcase.contains(id)) {
                                      _showcase = [..._showcase, id];
                                    }
                                  } else {
                                    _showcase = [
                                      for (final item in _showcase)
                                        if (item != id) item,
                                    ];
                                  }
                                }),
                              ),
                          ],
                        ),
                      const SizedBox(height: 8),
                      if (_showcase.isNotEmpty)
                        Row(
                          children: [
                            for (final id in _showcase)
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: BadgeMedallion(
                                  badgeId: id,
                                  prestige: _choices
                                      .where(
                                        (badge) => badge.definition.id == id,
                                      )
                                      .map((badge) => badge.prestige)
                                      .firstOrNull,
                                  earnedCount:
                                      _choices
                                          .where(
                                            (badge) =>
                                                badge.definition.id == id,
                                          )
                                          .map((badge) => badge.earnedCount)
                                          .firstOrNull ??
                                      0,
                                  prestigeLabel: '',
                                  semanticLabel: _name(copy, id),
                                  width: 72,
                                  showPrestigeLabel: false,
                                ),
                              ),
                          ],
                        ),
                      if (!settings.visibilityTermsApproved)
                        Text(copy.termsNotApproved),
                      Material(
                        color: Colors.transparent,
                        child: CheckboxListTile(
                          key: const Key('visibility-terms'),
                          value: settings.visibilityTermsApproved && _terms,
                          onChanged: settings.visibilityTermsApproved
                              ? (value) =>
                                    setState(() => _terms = value ?? false)
                              : null,
                          title: Text(copy.visibilityTerms),
                          controlAffinity: ListTileControlAffinity.leading,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                      for (final publicId in settings.blockedPublicIds)
                        ListTile(
                          key: Key('unblock-$publicId'),
                          title: Text(copy.unblockPlayer),
                          trailing: _unblockingId == publicId
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : null,
                          onTap: _unblockingId == null
                              ? () => _unblock(publicId)
                              : null,
                        ),
                      const SizedBox(height: 12),
                      PzdLoadingButton(
                        key: const Key('public-profile-save'),
                        loading: _busy,
                        onPressed: _save,
                        child: Text(copy.saveProfile),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }

  void _applyServerSettings(OwnPublicSettings next) {
    setState(() {
      _settings = next;
      _failed = false;
      _loading = false;
      _nickname.text = next.nickname;
      _showcase = [for (final badge in next.showcase) badge.badgeId];
      _terms = next.visibilityTermsAccepted;
    });
  }

  Future<bool> _syncAuthoritativeSettings(int epoch) async {
    final result = await OwnPublicSettingsCoordinator.instance.fetch(
      api: widget.controller.api,
      epoch: epoch,
      force: true,
    );
    if (!_owns(epoch)) return false;
    final parsed = result.status == 200
        ? parseOwnPublicSettings(result.json)
        : null;
    if (parsed == null) return false;
    PublicProfileCache.instance
      ..epoch = epoch
      ..own = parsed;
    _applyServerSettings(parsed);
    return true;
  }
}

bool _sameShowcase(List<BadgeId> selected, List<PublicShowcaseBadge> existing) {
  if (selected.length != existing.length) return false;
  for (var i = 0; i < selected.length; i++) {
    if (selected[i] != existing[i].badgeId) return false;
  }
  return true;
}

String _name(TournamentCopy copy, BadgeId id) => switch (id) {
  BadgeId.loyalty => copy.loyaltyBadgeName,
  BadgeId.onTime => copy.onTime,
  BadgeId.practiceMaster => copy.practiceMasterBadgeName,
  BadgeId.tournamentGuru => copy.tournamentGuruBadgeName,
  BadgeId.champion => copy.championBadgeName,
  BadgeId.risingStar => copy.risingStarBadgeName,
  BadgeId.unstoppable => copy.unstoppableBadgeName,
};
