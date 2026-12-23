import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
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
    this.summit = false,
    this.onOpen,
  });

  final Map<dynamic, dynamic> row;
  final TournamentCopy copy;
  final String? zone;
  final bool summit;
  final VoidCallback? onOpen;

  static const double avatarSlot = ProfileFrame.compactOuterSize;
  static const double rankWidth = 28;
  static const Color selfName = Color(0xFFFFCF70);
  static const Color promoteAccent = Color(0xFF42E3A1);
  static const Color relegateAccent = Color(0xFFFF676F);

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
    final rank = _rankOf(row);
    final palette = summit
        ? _RowPalette.summit(rank)
        : _RowPalette.league(zone);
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
            decoration: BoxDecoration(
              color: palette.fill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: palette.border),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: [
                  Container(
                    width: 3,
                    decoration: BoxDecoration(
                      color: palette.accent,
                      borderRadius: const BorderRadius.horizontal(
                        left: Radius.circular(12),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
                      child: Row(
                        children: [
                          SizedBox(
                            width: rankWidth,
                            child: Text(
                              '#$rank',
                              style: TextStyle(
                                color: palette.rank,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          SizedBox(
                            width: avatarSlot,
                            height: avatarSlot,
                            child: hidden
                                ? const SizedBox.shrink()
                                : hideOrnament || presented == null
                                ? Center(
                                    child: ProviderPhoto(
                                      photoUrl: row['providerPhotoUrl']
                                          ?.toString(),
                                      size: ProfileFrame.compactPhotoSize,
                                      semanticLabel: copy.providerPhotoLabel,
                                    ),
                                  )
                                : ProfileFrame(
                                    photoUrl: row['providerPhotoUrl']
                                        ?.toString(),
                                    semanticLabel: copy.providerPhotoLabel,
                                    frameTier: presented,
                                    layout: ProfileFrameLayout.compact,
                                  ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              nicknameLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: self && !hidden
                                    ? selfName
                                    : GameTokens.textPrimary,
                                fontWeight: self && !hidden
                                    ? FontWeight.w800
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                          if (palette.marker != null) ...[
                            const SizedBox(width: 6),
                            palette.marker!,
                          ],
                          const SizedBox(width: 8),
                          Text(
                            '${row['score']}',
                            textAlign: TextAlign.right,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.visible,
                            style: const TextStyle(
                              color: GameTokens.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _CrownMark extends StatelessWidget {
  const _CrownMark({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: const Size(18, 14), painter: _CrownPainter(color));
  }
}

final class _CrownPainter extends CustomPainter {
  const _CrownPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(0, size.height)
      ..lineTo(0, size.height * 0.42)
      ..lineTo(size.width * 0.22, size.height * 0.62)
      ..lineTo(size.width * 0.5, 0)
      ..lineTo(size.width * 0.78, size.height * 0.62)
      ..lineTo(size.width, size.height * 0.42)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _CrownPainter oldDelegate) =>
      oldDelegate.color != color;
}

int _rankOf(Map<dynamic, dynamic> row) {
  final raw = row['rank'];
  if (raw is int) return raw;
  return int.tryParse(raw?.toString() ?? '') ?? 0;
}

final class _RowPalette {
  const _RowPalette({
    required this.fill,
    required this.border,
    required this.accent,
    required this.rank,
    this.marker,
  });

  final Color fill;
  final Color border;
  final Color accent;
  final Color rank;
  final Widget? marker;

  factory _RowPalette.league(String? zone) {
    switch (zone) {
      case 'promote':
        return const _RowPalette(
          fill: Color(0x3320A36A),
          border: Color(0x6642E3A1),
          accent: LeaguePlayerRow.promoteAccent,
          rank: LeaguePlayerRow.promoteAccent,
          marker: Icon(
            Icons.arrow_upward_rounded,
            key: Key('league-zone-promote'),
            size: 16,
            color: LeaguePlayerRow.promoteAccent,
          ),
        );
      case 'relegate':
        return const _RowPalette(
          fill: Color(0x33A1323A),
          border: Color(0x66FF676F),
          accent: LeaguePlayerRow.relegateAccent,
          rank: LeaguePlayerRow.relegateAccent,
          marker: Icon(
            Icons.arrow_downward_rounded,
            key: Key('league-zone-relegate'),
            size: 16,
            color: LeaguePlayerRow.relegateAccent,
          ),
        );
      default:
        return _RowPalette(
          fill: GameTokens.bgDeep,
          border: GameTokens.textSecondary.withValues(alpha: 0.3),
          accent: GameTokens.textSecondary.withValues(alpha: 0.55),
          rank: GameTokens.textPrimary,
          marker: Container(
            key: const Key('league-zone-stay'),
            width: 12,
            height: 2,
            color: GameTokens.textSecondary,
          ),
        );
    }
  }

  factory _RowPalette.summit(int rank) {
    if (rank == 1) {
      return const _RowPalette(
        fill: Color(0x33C9A227),
        border: Color(0x99FFCF70),
        accent: Color(0xFFFFCF70),
        rank: Color(0xFFFFCF70),
        marker: _CrownMark(
          key: Key('summit-rank-gold'),
          color: Color(0xFFFFCF70),
        ),
      );
    }
    if (rank == 2) {
      return const _RowPalette(
        fill: Color(0x338A93A6),
        border: Color(0x99D5DCEC),
        accent: Color(0xFFD5DCEC),
        rank: Color(0xFFD5DCEC),
        marker: Icon(
          Icons.workspace_premium_rounded,
          key: Key('summit-rank-silver'),
          size: 18,
          color: Color(0xFFD5DCEC),
        ),
      );
    }
    if (rank == 3) {
      return const _RowPalette(
        fill: Color(0x338C5A32),
        border: Color(0x99D08A4C),
        accent: Color(0xFFD08A4C),
        rank: Color(0xFFD08A4C),
        marker: Icon(
          Icons.workspace_premium_rounded,
          key: Key('summit-rank-bronze'),
          size: 18,
          color: Color(0xFFD08A4C),
        ),
      );
    }
    if (rank >= 4 && rank <= 10) {
      return const _RowPalette(
        fill: Color(0x332A1848),
        border: Color(0x886B4C9A),
        accent: Color(0xFFB388FF),
        rank: Color(0xFFD7C4FF),
      );
    }
    return _RowPalette(
      fill: GameTokens.bgDeep,
      border: GameTokens.textSecondary.withValues(alpha: 0.3),
      accent: Colors.transparent,
      rank: GameTokens.textPrimary,
    );
  }
}
