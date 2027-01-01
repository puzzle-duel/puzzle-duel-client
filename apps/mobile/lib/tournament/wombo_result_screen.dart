import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/wombo_xp.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';

/// The result is display-only. Confirmed fields must come from a verified,
/// account-fenced server receipt and the latest monotonic profile snapshot.
enum WomboResultXpStatus { pending, confirmed, rejected, guest, unavailable }

final class WomboResultScreen extends StatelessWidget {
  const WomboResultScreen({
    super.key,
    required this.turkish,
    required this.score,
    required this.bestWave,
    required this.bonusMoves,
    required this.xpStatus,
    required this.onAgain,
    required this.onHome,
    this.confirmedXp,
    this.levelsGained,
    this.profile,
  });

  final bool turkish;
  final int score;
  final int bestWave;
  final int bonusMoves;
  final WomboResultXpStatus xpStatus;
  final int? confirmedXp;
  final int? levelsGained;
  final PrivateProgression? profile;
  final VoidCallback onAgain;
  final VoidCallback onHome;

  String _pick(String en, String tr) => turkish ? tr : en;

  @override
  Widget build(BuildContext context) {
    final verified = xpStatus == WomboResultXpStatus.confirmed &&
        confirmedXp != null && confirmedXp == womboXpForScore(score);
    final pending = xpStatus == WomboResultXpStatus.pending;
    final current = xpStatus == WomboResultXpStatus.guest ? null : profile;
    final estimate = womboXpForScore(score);
    final showXp = verified || pending;
    final xpLabel = verified
        ? (confirmedXp == 0
          ? _pick('Game verified', 'Oyun doğrulandı')
          : _pick('Added to your profile', 'Profiline eklendi'))
        : pending
        ? _pick('Pending server confirmation', 'Sunucu onayı bekleniyor')
        : xpStatus == WomboResultXpStatus.guest
        ? _pick('Sign in to earn profile XP in future games',
          'Sonraki oyunlarda profil XP kazanmak için giriş yap')
        : xpStatus == WomboResultXpStatus.rejected
        ? _pick('XP could not be verified', 'XP doğrulanamadı')
        : _pick('XP verification unavailable', 'XP doğrulaması kullanılamıyor');
    return ArcadeBackdrop(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Icon(Icons.emoji_events_outlined, color: GameTokens.scoreGlow, size: 52),
                  const SizedBox(height: 12),
                  Text(_pick('Wombo complete!', 'Wombo tamamlandı!'),
                    key: const Key('wombo-result'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 12),
                  Text(_pick('Total score', 'Toplam skor'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: GameTokens.textSecondary)),
                  Text('$score',
                    key: const Key('wombo-final-score'),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                      color: GameTokens.accent,
                      fontWeight: FontWeight.w800,
                    )),
                  const SizedBox(height: 18),
                  _panel(Column(
                    children: [
                      if (showXp) ...[
                        Text(verified
                          ? _pick('XP earned', 'Kazanılan XP')
                          : _pick('Estimated XP', 'Tahmini XP')),
                        Text('+${verified ? confirmedXp : estimate} XP',
                          key: Key(verified ? 'wombo-confirmed-xp' : 'wombo-pending-xp'),
                          style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                            color: GameTokens.scoreGlow,
                            fontWeight: FontWeight.w800,
                          )),
                      ],
                      Text(xpLabel,
                        key: const Key('wombo-xp-status'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: verified ? GameTokens.success : GameTokens.textSecondary)),
                      if (verified && (levelsGained ?? 0) > 0)
                        Text(_pick('Level up! +$levelsGained', 'Seviye atladın! +$levelsGained'),
                          key: const Key('wombo-level-up'),
                          style: const TextStyle(color: GameTokens.success)),
                    ],
                  )),
                  if (current != null) ...[
                    const SizedBox(height: 12),
                    _panel(Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(children: [
                          Expanded(child: Text(_pick('Level ${current.level}', 'Seviye ${current.level}'))),
                          Text(_pick('Total ${current.totalXP} XP', 'Toplam ${current.totalXP} XP'),
                            key: const Key('wombo-profile-total-xp')),
                        ]),
                        const SizedBox(height: 10),
                        LinearProgressIndicator(
                          value: current.xpRequiredForNextLevel <= 0 ? 0.0
                            : (current.xpIntoLevel / current.xpRequiredForNextLevel).clamp(0.0, 1.0).toDouble(),
                          backgroundColor: GameTokens.border,
                          color: GameTokens.accent,
                        ),
                        const SizedBox(height: 6),
                        Text('${current.xpIntoLevel} / ${current.xpRequiredForNextLevel} XP',
                          style: const TextStyle(color: GameTokens.textSecondary)),
                      ],
                    )),
                  ],
                  const SizedBox(height: 12),
                  Row(children: [
                    Expanded(child: _stat(_pick('Best wave', 'En iyi dalga'), bestWave)),
                    const SizedBox(width: 10),
                    Expanded(child: _stat(_pick('Bonus moves', 'Bonus hamle'), bonusMoves)),
                  ]),
                  const SizedBox(height: 20),
                  FilledButton(key: const Key('wombo-again'), onPressed: onAgain,
                    child: Text(_pick('Play again', 'Yeniden oyna'))),
                  const SizedBox(height: 8),
                  OutlinedButton(key: const Key('wombo-home'), onPressed: onHome,
                    child: Text(_pick('Home', 'Ana sayfa'))),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: GameTokens.surface,
      borderRadius: BorderRadius.circular(GameTokens.radiusLg),
      border: Border.all(color: GameTokens.border),
    ),
    child: child,
  );

  Widget _stat(String label, int value) => _panel(Column(
    children: [
      Text(label, textAlign: TextAlign.center,
        style: const TextStyle(color: GameTokens.textSecondary)),
      const SizedBox(height: 6),
      Text('$value', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
    ],
  ));
}
