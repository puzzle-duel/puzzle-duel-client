import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_progress.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/bundled_avatar.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

final class PublicProfileEditor extends StatefulWidget {
  const PublicProfileEditor({
    super.key,
    required this.controller,
    required this.earned,
    this.avatarBytes,
  });

  final TournamentController controller;
  final List<BadgeProgress> earned;

  /// Optional gallery bytes. Null keeps the photo private/unpublished.
  final Future<List<int>?> Function()? avatarBytes;

  @override
  State<PublicProfileEditor> createState() => _PublicProfileEditorState();
}

final class _PublicProfileEditorState extends State<PublicProfileEditor> {
  final _nickname = TextEditingController();
  OwnPublicSettings? _settings;
  String? _avatarKey;
  List<BadgeId> _showcase = const [];
  var _terms = false;
  var _loading = true;
  var _saving = false;
  var _epoch = -1;

  bool get _verified =>
      widget.controller.sessionAuth?.cachedAccess?.isVerified == true;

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
    if (widget.controller.accountStateEpoch != _epoch) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _load() async {
    final epoch = widget.controller.accountStateEpoch;
    final result = await PublicProfileApi(widget.controller.api).loadOwn();
    if (!mounted || epoch != widget.controller.accountStateEpoch) return;
    final parsed = parseOwnPublicSettings(result.json);
    setState(() {
      _loading = false;
      _settings = parsed;
      _nickname.text = parsed?.nickname ?? '';
      _avatarKey = parsed?.avatarKey;
      _showcase = [for (final badge in parsed?.showcase ?? const []) badge.badgeId];
      _terms = parsed?.visibilityTermsAccepted ?? false;
    });
  }

  List<BadgeProgress> get _choices {
    return [
      for (final badge in widget.earned)
        if (badge.earned && (_verified || badge.definition.id.guestEligible)) badge,
    ];
  }

  Future<void> _save() async {
    final settings = _settings;
    final copy = TournamentCopy.of(context);
    if (settings == null || _saving) return;
    final epoch = widget.controller.accountStateEpoch;
    setState(() => _saving = true);
    final result = await PublicProfileApi(widget.controller.api).saveOwn({
      'profileRevision': settings.profileRevision,
      'nickname': _nickname.text,
      'avatarKey': _avatarKey ?? settings.avatarKey,
      'showcaseBadgeIds': [for (final id in _showcase) id.wire],
      'acceptVisibilityTerms': _terms,
    });
    if (!mounted || epoch != widget.controller.accountStateEpoch) return;
    setState(() => _saving = false);
    if (result.status == 200) {
      widget.controller.presentAppFeedback(
        kind: AppFeedbackKind.success,
        message: copy.profileSaved,
      );
      Navigator.of(context).pop();
      return;
    }
    final code = result.json is Map ? (result.json as Map)['error']?.toString() : null;
    widget.controller.presentAppFeedback(
      kind: AppFeedbackKind.warning,
      message: copy.nicknameError(code),
    );
    if (code == 'REVISION_CONFLICT') unawaited(_load());
  }

  Future<void> _gallery() async {
    final copy = TournamentCopy.of(context);
    widget.controller.presentAppFeedback(
      kind: AppFeedbackKind.info,
      message: copy.galleryPending,
    );
    final bytes = await widget.avatarBytes?.call();
    if (bytes == null || !mounted) return;
    final epoch = widget.controller.accountStateEpoch;
    final result = await PublicProfileApi(widget.controller.api).uploadAvatar(bytes);
    if (!mounted || epoch != widget.controller.accountStateEpoch) return;
    if (result.status != 202) {
      final code = result.json is Map ? (result.json as Map)['error']?.toString() : null;
      widget.controller.presentAppFeedback(
        kind: AppFeedbackKind.warning,
        message: copy.nicknameError(code),
      );
    }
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
                    if (settings == null)
                      Text(copy.profileUnavailable)
                    else ...[
                      Text(copy.nicknameLabel),
                      const SizedBox(height: 8),
                      TextField(
                        key: const Key('public-nickname'),
                        controller: _nickname,
                        maxLength: 20,
                        decoration: InputDecoration(counterText: ''),
                      ),
                      const SizedBox(height: 16),
                      Text(copy.avatarLabel),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final key in bundledAvatarKeys)
                            InkWell(
                              key: Key('avatar-$key'),
                              onTap: () => setState(() => _avatarKey = key),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: _avatarKey == key
                                        ? GameTokens.accent
                                        : Colors.transparent,
                                    width: 2,
                                  ),
                                ),
                                child: BundledAvatar(avatarKey: key, size: 48),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        key: const Key('avatar-gallery'),
                        onPressed: _gallery,
                        child: Text(copy.galleryPending),
                      ),
                      const SizedBox(height: 16),
                      Text(copy.showcaseLabel),
                      Text(
                        copy.showcaseHint,
                        style: const TextStyle(color: GameTokens.textMuted, fontSize: 12),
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
                                selected: _showcase.contains(badge.definition.id),
                                onSelected: (selected) => setState(() {
                                  final id = badge.definition.id;
                                  if (selected) {
                                    if (_showcase.length < 3 && !_showcase.contains(id)) {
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
                                      .where((badge) => badge.definition.id == id)
                                      .map((badge) => badge.prestige)
                                      .firstOrNull,
                                  earnedCount: _choices
                                      .where((badge) => badge.definition.id == id)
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
                      CheckboxListTile(
                        key: const Key('visibility-terms'),
                        value: _terms,
                        onChanged: (value) => setState(() => _terms = value ?? false),
                        title: Text(copy.visibilityTerms),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        key: const Key('public-profile-save'),
                        onPressed: _saving ? null : _save,
                        child: Text(_saving ? copy.loading : copy.saveProfile),
                      ),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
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
