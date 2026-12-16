import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere_overlay.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Isolated atmosphere stage inside Gameplay 2.0 Studio.
///
/// Triggers are visual only. This widget has no score, XP, or record writer.
final class CelestialAtmosphereStudioPanel extends StatefulWidget {
  const CelestialAtmosphereStudioPanel({
    super.key,
    required this.copy,
    required this.reducedMotion,
  });

  final TournamentCopy copy;
  final bool reducedMotion;

  @override
  State<CelestialAtmosphereStudioPanel> createState() =>
      _CelestialAtmosphereStudioPanelState();
}

final class _CelestialAtmosphereStudioPanelState
    extends State<CelestialAtmosphereStudioPanel> {
  final AtmospherePreviewController _preview = AtmospherePreviewController();

  @override
  void initState() {
    super.initState();
    _preview.addListener(_onPreview);
  }

  void _onPreview() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _preview.removeListener(_onPreview);
    _preview.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final copy = widget.copy;
    return ExpansionTile(
      key: const Key('celestial-atmosphere-tile'),
      title: Text(copy.gameplay2StudioAtmosphereTitle),
      subtitle: Text(
        copy.gameplay2StudioAtmosphereHint,
        style: const TextStyle(fontSize: 12),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            copy.gameplay2StudioAtmosphereHint,
            style: const TextStyle(
              fontSize: 12,
              color: GameTokens.textSecondary,
            ),
          ),
        ),
        SizedBox(
          height: 220,
          child: ClipRect(
            child: ColoredBox(
              color: const Color(0xFF070B14),
              child: GameplayAtmosphereScaffold(
                navigationBar: _StudioNavigationChrome(copy: copy),
                atmosphere: CelestialComboAtmosphereOverlay(
                  source: _preview,
                  readCue: () => _preview.cue,
                ),
                child: const SizedBox.expand(),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Text(
            _preview.cue == null
                ? '—'
                : '${_preview.cue!.combo}× ${_preview.cue!.kind.name}',
            key: const Key('celestial-atmosphere-active'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton(
                key: const Key('celestial-atmosphere-4'),
                onPressed: () =>
                    _preview.playCombo(4, reducedMotion: widget.reducedMotion),
                child: Text(copy.gameplay2StudioAtmospherePulse),
              ),
              OutlinedButton(
                key: const Key('celestial-atmosphere-5'),
                onPressed: () =>
                    _preview.playCombo(5, reducedMotion: widget.reducedMotion),
                child: Text(copy.gameplay2StudioAtmosphereLightning),
              ),
              OutlinedButton(
                key: const Key('celestial-atmosphere-6'),
                onPressed: () =>
                    _preview.playCombo(6, reducedMotion: widget.reducedMotion),
                child: Text(copy.gameplay2StudioAtmosphereSiren),
              ),
              OutlinedButton(
                key: const Key('celestial-atmosphere-sequence'),
                onPressed: () => _preview.playSequence(const [
                  4,
                  5,
                  6,
                ], reducedMotion: widget.reducedMotion),
                child: Text(copy.gameplay2StudioAtmosphereSequence),
              ),
              OutlinedButton(
                key: const Key('celestial-atmosphere-siren-chain'),
                onPressed: () => _preview.playSequence(const [
                  6,
                  7,
                  8,
                ], reducedMotion: widget.reducedMotion),
                child: Text(copy.gameplay2StudioAtmosphereSirenChain),
              ),
            ],
          ),
        ),
        _ScaleSlider(
          label: copy.gameplay2StudioAtmosphereDuration,
          sliderKey: const Key('celestial-atmosphere-duration'),
          value: _preview.tuning.durationScale,
          min: 0.75,
          max: 1.25,
          onChanged: (value) => _preview.setTuning(
            CelestialAtmosphereTuning(
              durationScale: value,
              glowScale: _preview.tuning.glowScale,
              particleScale: _preview.tuning.particleScale,
            ),
          ),
        ),
        _ScaleSlider(
          label: copy.gameplay2StudioAtmosphereGlow,
          sliderKey: const Key('celestial-atmosphere-glow'),
          value: _preview.tuning.glowScale,
          min: 0.45,
          max: 1,
          onChanged: (value) => _preview.setTuning(
            CelestialAtmosphereTuning(
              durationScale: _preview.tuning.durationScale,
              glowScale: value,
              particleScale: _preview.tuning.particleScale,
            ),
          ),
        ),
        _ScaleSlider(
          label: copy.gameplay2StudioAtmosphereParticles,
          sliderKey: const Key('celestial-atmosphere-particles'),
          value: _preview.tuning.particleScale,
          min: 0,
          max: 1,
          onChanged: (value) => _preview.setTuning(
            CelestialAtmosphereTuning(
              durationScale: _preview.tuning.durationScale,
              glowScale: _preview.tuning.glowScale,
              particleScale: value,
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// Same anchor slot as the gameplay bar: back, title, score. No live score.
final class _StudioNavigationChrome extends StatelessWidget {
  const _StudioNavigationChrome({required this.copy});

  final TournamentCopy copy;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
      child: Row(
        children: [
          const Icon(Icons.arrow_back),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              copy.practiceTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Text(
            '—',
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

final class _ScaleSlider extends StatelessWidget {
  const _ScaleSlider({
    required this.label,
    required this.sliderKey,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final Key sliderKey;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              '$label ${value.toStringAsFixed(2)}',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Expanded(
            flex: 3,
            child: Slider(
              key: sliderKey,
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
