import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Shared League / Summit row. Rank, identity and score occupy the same slots.
final class LeaguePlayerRow extends StatelessWidget {
  const LeaguePlayerRow({
    super.key,
    required this.row,
    required this.copy,
    this.zone,
    this.onOpen,
  });

  final Map<dynamic, dynamic> row;
  final TournamentCopy copy;
  final String? zone;
  final VoidCallback? onOpen;

  static const double avatarSlot = ProfileFrame.compactOuterSize;
  static const double rankWidth = 36;

  @override
  Widget build(BuildContext context) {
    final self = row['self'] == true;
    final hidden = row['identityHidden'] == true;
    final nickname = row['nickname']?.toString();
    final leagueId = row['leagueId']?.toString();
    final hideOrnament = leagueHidesOrnament(leagueId);
    final progression = parseRowProgression(row);
    final presented = presentationFrameTier(
      leagueEnabled: adaptiveLeagueFramesEnabled(),
      verified: true,
      leagueId: leagueId,
      levelTier: progression?.frameTier ?? ProfileFrameTier.neutral,
    );
    final nicknameLabel = hidden
        ? copy.verifiedPlayer
        : (nickname == null || nickname.isEmpty
              ? copy.verifiedPlayer
              : nickname);
    final canOpen = onOpen != null && !hidden;
    return Semantics(
      button: canOpen,
      hint: canOpen ? copy.viewPlayerProfile : null,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: canOpen ? onOpen : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            margin: const EdgeInsets.only(top: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: self
                  ? GameTokens.scoreGlow.withValues(alpha: 0.18)
                  : GameTokens.bgDeep,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: self
                    ? GameTokens.scoreGlow
                    : GameTokens.textSecondary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: rankWidth,
                  child: Text(
                    '#${row['rank']}',
                    style: const TextStyle(
                      color: GameTokens.textPrimary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                SizedBox(
                  width: avatarSlot,
                  height: avatarSlot,
                  child: hidden
                      ? const SizedBox.shrink()
                      : hideOrnament || presented == null
                      ? Center(
                          child: ProviderPhoto(
                            photoUrl: row['providerPhotoUrl']?.toString(),
                            size: ProfileFrame.compactPhotoSize,
                            semanticLabel: copy.providerPhotoLabel,
                          ),
                        )
                      : Stack(
                          clipBehavior: Clip.none,
                          children: [
                            ProfileFrame(
                              photoUrl: row['providerPhotoUrl']?.toString(),
                              semanticLabel: copy.providerPhotoLabel,
                              frameTier: presented,
                              layout: ProfileFrameLayout.compact,
                            ),
                            if (progression != null)
                              Positioned(
                                right: -4,
                                bottom: -3,
                                child: ProfileLevelChip(
                                  level: progression.level,
                                  maxWidth: 48,
                                  compact: true,
                                ),
                              ),
                          ],
                        ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 3,
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          nicknameLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: GameTokens.textPrimary),
                        ),
                      ),
                      if (self && !hidden) ...[
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            copy.you,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: GameTokens.scoreGlow,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (zone != null && zone!.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      copy.leagueZone(zone!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: GameTokens.textSecondary),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Text(
                  '${row['score']}',
                  style: const TextStyle(
                    color: GameTokens.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
