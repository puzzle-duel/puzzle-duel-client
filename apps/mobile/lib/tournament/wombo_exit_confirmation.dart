import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/wombo_xp.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Owner-approved explicit abandon confirmation. This dialog never writes
/// a completion or grants XP; its caller must fence the current game/account.
Future<bool> confirmWomboExit(
  BuildContext context, {
  required int score,
  required bool turkish,
}) async {
  final decision = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => WomboExitConfirmation(
      score: score,
      turkish: turkish,
      onContinue: () => Navigator.pop(dialogContext, false),
      onAbandon: () => Navigator.pop(dialogContext, true),
    ),
  );
  return decision == true;
}

final class WomboExitConfirmation extends StatelessWidget {
  const WomboExitConfirmation({
    super.key,
    required this.score,
    required this.turkish,
    required this.onContinue,
    required this.onAbandon,
  });

  final int score;
  final bool turkish;
  final VoidCallback onContinue;
  final VoidCallback onAbandon;

  String _pick(String en, String tr) => turkish ? tr : en;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      key: const Key('wombo-exit-dialog'),
      backgroundColor: GameTokens.bgMid,
      title: Text(_pick('End the game?', 'Oyunu bitirmek istiyor musun?'),
        textAlign: TextAlign.center),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text.rich(
              TextSpan(
                style: const TextStyle(color: GameTokens.textSecondary),
                children: [
                  TextSpan(text: _pick(
                    'You still have moves left. If you leave now, ',
                    'Henüz hamle hakkın var. Şimdi çıkarsan bu oyundan ',
                  )),
                  TextSpan(
                    text: _pick('you will not earn XP.', 'XP kazanamayacaksın.'),
                    style: const TextStyle(
                      color: GameTokens.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              key: const Key('wombo-exit-xp-warning'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: GameTokens.surface,
                borderRadius: BorderRadius.circular(GameTokens.radiusMd),
              ),
              child: Column(
                children: [
                  Text(_pick('Current score', 'Mevcut skor'),
                    style: const TextStyle(color: GameTokens.textSecondary)),
                  Text('$score', style: Theme.of(context).textTheme.headlineMedium),
                  Text(
                    _pick('Potential XP: ${womboXpForScore(score)}',
                      'Potansiyel kazanım: ${womboXpForScore(score)} XP'),
                    style: const TextStyle(color: GameTokens.success),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            key: const Key('wombo-exit-continue'),
            onPressed: onContinue,
            child: Text(_pick('Continue playing', 'Oyuna devam et')),
          ),
        ),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            key: const Key('wombo-exit-abandon'),
            onPressed: onAbandon,
            child: Text(_pick('End game', 'Oyunu bitir')),
          ),
        ),
      ],
    );
  }
}
