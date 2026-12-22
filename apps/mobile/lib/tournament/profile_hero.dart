import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_definition.dart';
import 'package:puzzle_duel_mobile/badges/presentation/badge_medallion.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Shared presentation only. Caller supplies either private own settings or
/// the server's authorized public projection; never mixes the two.
final class ProfileHero extends StatelessWidget {
  const ProfileHero({
    super.key,
    required this.nickname,
    required this.photoUrl,
    required this.showcase,
    this.verified = false,
    this.nicknameKey,
    this.onPreview,
    this.emptyShowcaseLabel,
    this.progressionEnabled,
    this.publicProgression,
    this.privateProgression,
    this.leagueId,
    this.leagueDivision = 0,
    this.leagueEnabled,
    this.onShowcaseBadgeTap,
  });

  final String nickname;
  final String? photoUrl;
  final List<PublicShowcaseBadge> showcase;
  final bool verified;
  final Key? nicknameKey;
  final VoidCallback? onPreview;

  /// Replaces the genuine-empty showcase sentence. Own preview uses this when
  /// the server hid a non-empty showcase because visibility consent is off.
  final String? emptyShowcaseLabel;

  /// Null follows compile-time [playerProgressionFeatureEnabled].
  final bool? progressionEnabled;

  /// Other players / preview — never includes XP fields.
  final PublicProgression? publicProgression;

  /// Signed-in own profile — may include XP progress when server supplies it.
  final PrivateProgression? privateProgression;
  final String? leagueId;
  final int leagueDivision;
  final bool? leagueEnabled;
  final ValueChanged<PublicShowcaseBadge>? onShowcaseBadgeTap;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final typography = Theme.of(context).textTheme;
    final progressionOn =
        progressionEnabled ?? playerProgressionFeatureEnabled();
    final own = privateProgression;
    final pub = publicProgression ?? own?.asPublic;
    final showProgression = progressionOn && pub != null;
    final leagueOn = leagueEnabled ?? adaptiveLeagueFramesEnabled();
    final presented = presentationFrameTier(
      leagueEnabled: leagueOn,
      verified: verified || publicProgression != null || leagueId != null,
      leagueId: leagueId,
      levelTier: pub?.frameTier,
    );
    final hideOrnament = leagueOn && leagueHidesOrnament(leagueId);
    return Column(
      key: const Key('profile-hero'),
      children: [
        const SizedBox(height: 12),
        if (hideOrnament)
          ProviderPhoto(
            key: const Key('profile-hero-photo-frame'),
            photoUrl: photoUrl,
            size: ProfileFrame.profilePhotoSize,
            semanticLabel: copy.providerPhotoLabel,
          )
        else if (showProgression && presented != null)
          // Option C 253 square contains full PNG ornaments (no paint overflow).
          // Modest pad + larger nickname gap keep crowns clear of chrome/name.
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: ProfileFrame(
              frameKey: const Key('profile-hero-photo-frame'),
              photoUrl: photoUrl,
              semanticLabel: copy.providerPhotoLabel,
              frameTier: presented,
              layout: ProfileFrameLayout.profile,
            ),
          )
        else
          ProfileNeutralPhotoFrame(
            photoUrl: photoUrl,
            semanticLabel: copy.providerPhotoLabel,
          ),
        const SizedBox(height: 16),
        Text(
          nickname,
          key: nicknameKey,
          textAlign: TextAlign.center,
          softWrap: true,
          style: typography.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: GameTokens.textPrimary,
          ),
        ),
        if (showProgression) ...[
          const SizedBox(height: 8),
          ProfileLevelChip(level: pub.level, maxWidth: 140),
          const SizedBox(height: 4),
          Text(
            leagueOn
                ? leagueTierLabel(
                    leagueId: leagueId ?? 'iron',
                    division: leagueDivision,
                    turkish: copy.isTurkish,
                  )
                : copy.profileFramePrestigeName(pub.frameTier),
            key: const Key('profile-hero-prestige-label'),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: GameTokens.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
        if (showProgression && own != null) ...[
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const Key('profile-hero-xp-progress'),
              value: own.xpRequiredForNextLevel <= 0
                  ? 0
                  : (own.xpIntoLevel / own.xpRequiredForNextLevel).clamp(
                      0.0,
                      0.999999,
                    ),
              minHeight: 8,
              backgroundColor: GameTokens.surfaceHigh,
              color: GameTokens.accent,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            copy.profileXpRemaining(
              own.xpRequiredForNextLevel - own.xpIntoLevel,
            ),
            key: const Key('profile-hero-xp-remaining'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: GameTokens.textSecondary),
          ),
        ],
        if (verified) ...[
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.verified_user_rounded,
                color: GameTokens.success,
                size: 18,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  copy.accountStatusVerified,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: GameTokens.textSecondary),
                ),
              ),
            ],
          ),
        ],
        if (onPreview != null) ...[
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              key: const Key('profile-public-preview'),
              onPressed: onPreview,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                foregroundColor: GameTokens.accent,
                side: const BorderSide(color: GameTokens.accent),
              ),
              icon: const Icon(Icons.visibility_outlined),
              label: Text(copy.previewProfile),
            ),
          ),
        ],
        const SizedBox(height: 20),
        ProfileShowcase(
          showcase: showcase,
          emptyLabel: emptyShowcaseLabel,
          onBadgeTap: onShowcaseBadgeTap,
        ),
      ],
    );
  }
}

final class ProfileShowcase extends StatelessWidget {
  const ProfileShowcase({
    super.key,
    required this.showcase,
    this.emptyLabel,
    this.onBadgeTap,
  });

  final List<PublicShowcaseBadge> showcase;
  final String? emptyLabel;
  final ValueChanged<PublicShowcaseBadge>? onBadgeTap;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final earned = <PublicShowcaseBadge>[];
    final slots = <int>{};
    final badgeIds = <BadgeId>{};
    final ordered = [...showcase]..sort((a, b) => a.slot.compareTo(b.slot));
    for (final badge in ordered) {
      if (badge.slot < 1 ||
          badge.slot > 3 ||
          badge.earnedCount <= 0 ||
          badge.prestige == null ||
          slots.contains(badge.slot) ||
          badgeIds.contains(badge.badgeId)) {
        continue;
      }
      slots.add(badge.slot);
      badgeIds.add(badge.badgeId);
      earned.add(badge);
    }
    return Container(
      key: const Key('profile-showcase'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 14),
      decoration: BoxDecoration(
        color: GameTokens.surface,
        borderRadius: BorderRadius.circular(GameTokens.radiusLg),
        border: Border.all(color: GameTokens.border),
      ),
      child: Column(
        children: [
          Text(
            copy.profileShowcaseTitle,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          if (earned.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                emptyLabel ?? copy.emptyShowcase,
                key: Key(
                  emptyLabel == null
                      ? 'profile-showcase-empty'
                      : 'preview-showcase-hidden',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: GameTokens.textSecondary),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final rawWidth = constraints.maxWidth;
                final width = rawWidth.isFinite ? rawWidth : 320.0;
                final textScale =
                    MediaQuery.textScalerOf(context).scale(14) / 14;
                final minSlot = textScale > 1.4 ? 138.0 : 86.0;
                const spacing = 8.0;
                final columns = math.min(
                  3,
                  math.max(
                    1,
                    ((width + spacing) / (minSlot + spacing)).floor(),
                  ),
                );
                final slotWidth = math.max(
                  1.0,
                  (width - (columns - 1) * spacing) / columns,
                );
                final medalWidth = math.min(124.0, slotWidth);
                return Wrap(
                  alignment: WrapAlignment.center,
                  spacing: spacing,
                  runSpacing: 18,
                  children: [
                    for (final badge in earned)
                      SizedBox(
                        key: ValueKey('profile-showcase-slot-${badge.slot}'),
                        width: slotWidth,
                        child: Semantics(
                          container: true,
                          button: onBadgeTap != null,
                          label: _showcaseSemantics(copy, badge),
                          child: GestureDetector(
                            onTap: onBadgeTap == null
                                ? null
                                : () => onBadgeTap!(badge),
                            child: ExcludeSemantics(
                              child: Column(
                                children: [
                                  BadgeMedallion(
                                    badgeId: badge.badgeId,
                                    prestige: badge.prestige,
                                    earnedCount: badge.earnedCount,
                                    prestigeLabel: copy.badgePrestigeName(
                                      badge.prestige!,
                                    ),
                                    semanticLabel: _badgeName(
                                      copy,
                                      badge.badgeId,
                                    ),
                                    width: medalWidth,
                                    showPrestigeLabel: false,
                                  ),
                                  Text(
                                    _badgeName(copy, badge.badgeId),
                                    textAlign: TextAlign.center,
                                    softWrap: true,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelMedium,
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    copy.badgePrestigeName(badge.prestige!),
                                    textAlign: TextAlign.center,
                                    softWrap: true,
                                    style: const TextStyle(
                                      color: GameTokens.textSecondary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  if (badge.presentation != 'tournament')
                                    Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Text(
                                        badge.presentation == 'practice'
                                            ? copy.profilePracticeBadge
                                            : copy.profileActivityBadge,
                                        textAlign: TextAlign.center,
                                        softWrap: true,
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: GameTokens.textSecondary,
                                            ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }
}

String _showcaseSemantics(TournamentCopy copy, PublicShowcaseBadge badge) {
  final name = _badgeName(copy, badge.badgeId);
  final prestige = copy.badgePrestigeName(badge.prestige!);
  final kind = switch (badge.presentation) {
    'practice' => copy.practiceBadgeNote,
    'tournament' => '',
    _ => copy.activityBadgeNote,
  };
  final suffix = kind.isEmpty ? '' : ', $kind';
  return '$name, ×${badge.earnedCount}, $prestige$suffix';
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

/// Public records are already verified by the backend. Do not add private
/// Practice records, invented dates or share actions to these cards.
final class PublicTournamentRecordCard extends StatelessWidget {
  const PublicTournamentRecordCard({super.key, required this.record});

  final PublicTournamentRecord record;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final (title, board, accent, surface) = switch (record.difficulty) {
      'easy' => (copy.easy, '5×5', GameTokens.easyAccent, GameTokens.easyCard),
      'medium' => (
        copy.medium,
        '6×6',
        GameTokens.mediumAccent,
        GameTokens.mediumCard,
      ),
      'hard' => (copy.hard, '7×7', GameTokens.hardAccent, GameTokens.hardCard),
      _ => (
        record.difficulty,
        '',
        GameTokens.textSecondary,
        GameTokens.surface,
      ),
    };
    return Container(
      padding: const EdgeInsets.all(GameTokens.spaceMd),
      decoration: BoxDecoration(
        color: surface,
        border: Border.all(color: accent.withValues(alpha: 0.5)),
        borderRadius: BorderRadius.circular(GameTokens.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            board.isEmpty ? title : '$title · $board',
            softWrap: true,
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(color: accent, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            copy.groupedScore(record.score),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
              color: GameTokens.textPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
