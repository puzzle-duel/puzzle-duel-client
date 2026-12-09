import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Combo callout layer (BRAVO / HARİKA / …) plus optional bonus grant line.
final class Gameplay2ComboOverlay extends StatelessWidget {
  const Gameplay2ComboOverlay({
    super.key,
    required this.wave,
    required this.bonusPoints,
    required this.localeTurkish,
  });

  final int wave;
  final int bonusPoints;
  final bool localeTurkish;

  @override
  Widget build(BuildContext context) {
    final comboText = localeTurkish ? comboCopyTr(wave) : comboCopyEn(wave);
    if (comboText.isEmpty && bonusPoints <= 0) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: 1,
        duration: const Duration(milliseconds: 180),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (comboText.isNotEmpty)
              Text(
                comboText,
                key: const Key('gameplay2-combo-headline'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: wave >= 4 ? 34 : 28,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                  color: GameTokens.scoreGlow,
                  shadows: [
                    Shadow(
                      color: Colors.black.withValues(alpha: 0.55),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
            if (bonusPoints > 0) ...[
              const SizedBox(height: 6),
              Text(
                localeTurkish
                    ? '+$bonusPoints ekstra hamle'
                    : '+$bonusPoints bonus moves',
                key: const Key('gameplay2-combo-bonus'),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: GameTokens.success,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
