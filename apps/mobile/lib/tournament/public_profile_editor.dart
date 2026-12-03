import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_progress.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/bundled_avatar.dart';
import 'package:puzzle_duel_mobile/tournament/public_avatar_picker.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

final class PublicProfileEditor extends StatefulWidget {
  const PublicProfileEditor({
    super.key,
    required this.controller,
    required this.earned,
    this.avatarBytes,
    this.picker,
    this.uploadsEnabled,
  });

  final TournamentController controller;
  final List<BadgeProgress> earned;

  /// Wired gallery source. Production uses [ImagePickerPublicAvatar].
  final Future<List<int>?> Function()? avatarBytes;
  final PublicAvatarPicker? picker;
  final bool? uploadsEnabled;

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
  var _failed = false;
  var _saving = false;
  var _epoch = -1;
  Uint8List? _preview;

  PublicAvatarPicker get _picker =>
      widget.picker ??
      (widget.avatarBytes == null
          ? ImagePickerPublicAvatar()
          : CallbackAvatarPicker(widget.avatarBytes));

  bool get _uploadsEnabled => widget.uploadsEnabled ?? avatarUploadsEnabled();

  bool _owns(int epoch) => publicProfileOwnsEpoch(
    mounted: mounted,
    startedEpoch: epoch,
    currentEpoch: widget.controller.accountStateEpoch,
  );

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
    final epoch = widget.controller.accountStateEpoch;
    if (epoch == _epoch) return;
    PublicProfileCache.instance.invalidate(epoch);
    final route = ModalRoute.of(context);
    if (route?.isCurrent == true) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _settings = null;
      _preview = null;
      _failed = true;
      _loading = false;
    });
  }

  Future<void> _load() async {
    final epoch = widget.controller.accountStateEpoch;
    final result = await PublicProfileApi(widget.controller.api).loadOwn();
    if (!_owns(epoch)) return;
    final parsed = result.status == 200 ? parseOwnPublicSettings(result.json) : null;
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
    if (!_owns(epoch)) return;
    setState(() => _saving = true);
    final result = await PublicProfileApi(widget.controller.api).saveOwn({
      'profileRevision': settings.profileRevision,
      'nickname': _nickname.text,
      'avatarKey': _avatarKey ?? settings.avatarKey,
      'showcaseBadgeIds': [for (final id in _showcase) id.wire],
      'acceptVisibilityTerms': _terms,
    });
    if (!mounted || !_owns(epoch)) return;
    setState(() => _saving = false);
    if (result.status == 200) {
      PublicProfileCache.instance.invalidate(epoch);
      final saved = parseOwnPublicSettings(result.json);
      if (saved != null) {
        PublicProfileCache.instance
          ..epoch = epoch
          ..own = saved;
      }
      widget.controller.presentAppFeedback(
        kind: AppFeedbackKind.success,
        message: copy.profileSaved,
      );
      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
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
    final epoch = widget.controller.accountStateEpoch;
    if (!_owns(epoch)) return;
    final bytes = await _picker.pickSquareJpeg();
    if (!mounted || !_owns(epoch) || bytes == null) return;
    final use = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(copy.avatarLabel),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.memory(bytes, width: 128, height: 128),
            const SizedBox(height: 12),
            Text(copy.galleryPending),
          ],
        ),
        actions: [
          TextButton(
            key: const Key('avatar-preview-remove'),
            onPressed: () => Navigator.pop(context, false),
            child: Text(copy.cancelProfile),
          ),
          TextButton(
            key: const Key('avatar-preview-use'),
            onPressed: shouldUploadAvatar(
              uploadsEnabled: _uploadsEnabled,
              ownsEpoch: _owns(epoch),
              hasPreview: true,
            )
                ? () => Navigator.pop(context, true)
                : null,
            child: Text(copy.saveProfile),
          ),
        ],
      ),
    );
    if (!_owns(epoch)) return;
    if (use != true) {
      setState(() => _preview = null);
      return;
    }
    setState(() => _preview = bytes);
    final result = await PublicProfileApi(widget.controller.api).uploadAvatar(bytes);
    if (!_owns(epoch)) return;
    if (result.status != 202) {
      setState(() => _preview = null);
      final code = result.json is Map ? (result.json as Map)['error']?.toString() : null;
      widget.controller.presentAppFeedback(
        kind: AppFeedbackKind.warning,
        message: copy.nicknameError(code),
      );
      return;
    }
    PublicProfileCache.instance.invalidate(epoch);
  }

  Future<void> _removePending() async {
    final epoch = widget.controller.accountStateEpoch;
    if (!_owns(epoch)) return;
    setState(() => _preview = null);
    if (!_uploadsEnabled) return;
    await PublicProfileApi(widget.controller.api).deleteAvatar();
    if (!_owns(epoch)) return;
    PublicProfileCache.instance.invalidate(epoch);
  }

  Future<void> _unblock(String publicId) async {
    final epoch = widget.controller.accountStateEpoch;
    if (!_owns(epoch)) return;
    await PublicProfileApi(widget.controller.api).unblock(publicId);
    if (!_owns(epoch)) return;
    widget.controller.releaseBlockedPublicIdentity(publicId);
    PublicProfileCache.instance.invalidate(epoch);
    unawaited(_load());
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
                      Text(_failed ? copy.profileUnavailable : copy.publicProfileEmpty),
                      TextButton(
                        key: const Key('public-profile-retry'),
                        onPressed: _load,
                        child: Text(copy.profileRetry),
                      ),
                    ] else ...[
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
                      if (_preview != null)
                        Image.memory(_preview!, width: 72, height: 72, key: const Key('avatar-preview')),
                      OutlinedButton(
                        key: const Key('avatar-gallery'),
                        onPressed: _gallery,
                        child: Text(copy.galleryPending),
                      ),
                      TextButton(
                        key: const Key('avatar-remove'),
                        onPressed: _removePending,
                        child: Text(copy.cancelProfile),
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
                      if (!settings.visibilityTermsApproved)
                        Text(copy.termsNotApproved),
                      CheckboxListTile(
                        key: const Key('visibility-terms'),
                        value: settings.visibilityTermsApproved && _terms,
                        onChanged: settings.visibilityTermsApproved
                            ? (value) => setState(() => _terms = value ?? false)
                            : null,
                        title: Text(copy.visibilityTerms),
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                      ),
                      for (final publicId in settings.blockedPublicIds)
                        ListTile(
                          key: Key('unblock-$publicId'),
                          title: Text(copy.unblockPlayer),
                          onTap: () => _unblock(publicId),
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
