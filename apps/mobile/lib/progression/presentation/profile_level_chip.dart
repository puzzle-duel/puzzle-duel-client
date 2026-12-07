import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Compact level label that stays stable for 1–6+ digit values.
///
/// Production ProfileHero / leaderboard should adopt this (or equivalent)
/// when level projection is activated. No max-level terminal styling.
final class ProfileLevelChip extends StatelessWidget {
  const ProfileLevelChip({
    super.key,
    required this.level,
    this.maxWidth = 96,
    this.compact = false,
  });

  final int level;
  final double maxWidth;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final label = ProgressionMath.levelLabel(level);
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: GameTokens.surfaceHigh,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: GameTokens.border),
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 4 : 10,
            vertical: compact ? 1 : 4,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              copy.profileLevelChipLabel(label),
              key: Key('profile-level-chip-$label'),
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: GameTokens.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: compact ? 9 : null,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
