import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_escalation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Combo callout over the board center, plus the bonus-move line.
///
/// A higher wave retargets the active motion. A bonus grant does not restart
/// the headline. A new generation or resolution starts a fresh entrance.
final class Gameplay2ComboOverlay extends StatefulWidget {
  const Gameplay2ComboOverlay({
    super.key,
    required this.wave,
    required this.bonusPoints,
    required this.localeTurkish,
    this.celestial = true,
    this.reducedMotion = false,
    this.boardWidth = 320,
    this.generation = 0,
    this.resolutionId = 0,
    this.previewIdentity = 0,
  });

  final int wave;
  final int bonusPoints;
  final bool localeTurkish;
  final bool celestial;
  final bool reducedMotion;
  final double boardWidth;
  final int generation;
  final int resolutionId;
  final int previewIdentity;

  @override
  State<Gameplay2ComboOverlay> createState() => _Gameplay2ComboOverlayState();
}

final class _Gameplay2ComboOverlayState extends State<Gameplay2ComboOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _visualWave;
  ComboMotionSample? _retargetFrom;

  @override
  void initState() {
    super.initState();
    _visualWave = widget.wave;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: _durationMs()),
    );
    _play(from: 0);
  }

  @override
  void didUpdateWidget(Gameplay2ComboOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final restarted =
        widget.generation != oldWidget.generation ||
        widget.resolutionId != oldWidget.resolutionId ||
        widget.previewIdentity != oldWidget.previewIdentity ||
        widget.celestial != oldWidget.celestial;
    if (restarted) {
      _visualWave = widget.wave;
      _retargetFrom = null;
      _play(from: 0);
      return;
    }
    final upgrading = widget.wave > _visualWave;
    final motionChanged = widget.reducedMotion != oldWidget.reducedMotion;
    if (!upgrading && !motionChanged) return;
    final origin = _displayedSample(
      wave: _visualWave,
      reducedMotion: oldWidget.reducedMotion,
    );
    if (upgrading) _visualWave = widget.wave;
    _retargetFrom = origin;
    _play(from: 0);
  }

  int _durationMs() {
    final tier = ComboEscalationProfile.of(_visualWave);
    if (!widget.celestial || tier.typographyMs <= 0) return 1;
    return widget.reducedMotion ? 280 : tier.typographyMs;
  }

  void _play({required double from}) {
    _controller.duration = Duration(milliseconds: _durationMs());
    if (!widget.celestial) {
      _controller.stop();
      return;
    }
    _controller.forward(from: from.clamp(0.0, 1.0));
  }

  ComboMotionSample _displayedSample({
    required int wave,
    required bool reducedMotion,
  }) {
    final tier = ComboEscalationProfile.of(wave);
    final origin = _retargetFrom;
    if (origin == null) {
      return sampleComboMotion(
        progress: _controller.value,
        overshoot: tier.overshoot,
        reducedMotion: reducedMotion,
      );
    }
    return sampleRetargetedComboMotion(
      progress: _controller.value,
      overshoot: tier.overshoot,
      reducedMotion: reducedMotion,
      origin: origin,
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final headline = widget.localeTurkish
        ? comboCopyTr(_visualWave)
        : comboCopyEn(_visualWave);
    if (headline.isEmpty && widget.bonusPoints <= 0) {
      return const SizedBox.shrink();
    }
    if (!widget.celestial) return _legacy(headline);
    return _celestial(headline);
  }

  Widget _legacy(String headline) {
    return IgnorePointer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (headline.isNotEmpty)
            Text(
              headline,
              key: const Key('gameplay2-combo-headline'),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: _visualWave >= 4 ? 34 : 28,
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
          _bonus(),
        ],
      ),
    );
  }

  Widget _celestial(String headline) {
    final tier = ComboEscalationProfile.of(_visualWave);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final fontSize = comboHeadlineFontSize(
      boardWidth: widget.boardWidth,
      wave: _visualWave,
      text: headline,
      textScale: textScale,
    );
    final supportScale = tier.fontSize <= 0 ? 1.0 : fontSize / tier.fontSize;
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final sample = _displayedSample(
              wave: _visualWave,
              reducedMotion: widget.reducedMotion,
            );
            return Opacity(
              key: const Key('gameplay2-combo-motion'),
              opacity: sample.opacity.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, sample.dy),
                child: Transform.scale(
                  key: const Key('gameplay2-combo-scale'),
                  scale: sample.scale,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (headline.isNotEmpty)
                        Text(
                          headline,
                          key: const Key('gameplay2-combo-headline'),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: fontSize,
                            fontWeight: tier.fontWeight >= 900
                                ? FontWeight.w900
                                : FontWeight.w800,
                            fontStyle: FontStyle.italic,
                            letterSpacing: 0.6,
                            color: tier.core,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.72),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                              Shadow(
                                color: tier.glow.withValues(alpha: 0.95),
                                blurRadius: tier.glowDp,
                              ),
                            ],
                          ),
                        ),
                      if (headline.isNotEmpty && _visualWave >= 2)
                        Text(
                          comboSupportingCopy(_visualWave),
                          key: const Key('gameplay2-combo-support'),
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: (12 * supportScale).clamp(10, 14),
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.4,
                            color: tier.glow.withValues(alpha: 0.92),
                          ),
                        ),
                      _bonus(),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _bonus() {
    if (widget.bonusPoints <= 0) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        widget.localeTurkish
            ? '+${widget.bonusPoints} ekstra hamle'
            : '+${widget.bonusPoints} bonus moves',
        key: const Key('gameplay2-combo-bonus'),
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: GameTokens.success,
        ),
      ),
    );
  }
}
