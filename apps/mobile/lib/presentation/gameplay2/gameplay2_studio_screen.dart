import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx_scope.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_atmosphere_studio.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_piece_adapter.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_studio_session.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_v4_board.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/special_stone_mark.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// Staging-only Gameplay 2.0 physical UAT studio. No ranked/records/XP mutation.
final class Gameplay2StudioScreen extends StatefulWidget {
  const Gameplay2StudioScreen({super.key, this.hapticsEnabled});

  /// Global Settings preference. Studio styles cannot turn haptics back on.
  final bool Function()? hapticsEnabled;

  @override
  State<Gameplay2StudioScreen> createState() => _Gameplay2StudioScreenState();
}

final class _Gameplay2StudioScreenState extends State<Gameplay2StudioScreen>
    with WidgetsBindingObserver {
  late final Gameplay2StudioSession _session;
  final _seedController = TextEditingController(text: '42');
  GameSfx? _boundSfx;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session = Gameplay2StudioSession(
      audio: AssetGameplay2Audio(),
      haptics: Gameplay2HapticDirector(
        transport: NativeGameplay2HapticTransport(),
      ),
      hapticsEnabled: widget.hapticsEnabled?.call() ?? true,
      backgroundGeneration: true,
    );
    DiagnosticRuntime.logger.log(
      LogEvent(
        level: LogLevel.info,
        code: LogCode.screenOpened,
        operation: 'gameplay2_studio_opened',
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = GameSfxScope.maybeOf(context);
    if (!identical(next, _boundSfx)) {
      _boundSfx?.removeListener(_syncMute);
      _boundSfx = next;
      _boundSfx?.addListener(_syncMute);
    }
    _syncMute();
    _syncHaptics();
  }

  void _syncMute() {
    final sfx = _boundSfx;
    if (sfx == null) return;
    _session.syncAudioMuted(sfx.muted);
  }

  void _syncHaptics() {
    final enabled = widget.hapticsEnabled?.call();
    if (enabled == null) return;
    _session.hapticsEnabled = enabled;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _session.onAppBackground();
      case AppLifecycleState.resumed:
        _session.onAppResume();
        _syncHaptics();
      case AppLifecycleState.inactive:
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _boundSfx?.removeListener(_syncMute);
    _session.dispose();
    _seedController.dispose();
    super.dispose();
  }

  bool _previewReducedMotion = false;

  bool get _osReducedMotion {
    final mq = MediaQuery.maybeOf(context);
    return mq?.disableAnimations == true ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .reduceMotion;
  }

  /// OS accessibility always wins. The studio switch only adds a preview.
  bool get _reducedMotion => _osReducedMotion || _previewReducedMotion;

  void _applySeedFromField() {
    final parsed = int.tryParse(_seedController.text.trim());
    if (parsed != null) {
      _session.setSeed(parsed);
    }
  }

  bool get _hapticPreviewEnabled =>
      _session.hapticsEnabled &&
      _session.hapticStyle != Gameplay2HapticStyle.disabled;

  void _setImpactStyle(bool celestial) {
    _session.setCelestialImpact(celestial);
    DiagnosticRuntime.logger.log(
      LogEvent(
        level: LogLevel.info,
        code: LogCode.screenOpened,
        operation: celestial
            ? 'gameplay2_studio_impact_celestial'
            : 'gameplay2_studio_impact_legacy',
      ),
    );
  }

  void _setHapticStyle(Gameplay2HapticStyle style) {
    _session.setHapticStyle(style);
    final operation = switch (style) {
      Gameplay2HapticStyle.legacy => 'gameplay2_studio_haptic_legacy',
      Gameplay2HapticStyle.progressive => 'gameplay2_studio_haptic_progressive',
      Gameplay2HapticStyle.disabled => 'gameplay2_studio_haptic_off',
    };
    DiagnosticRuntime.logger.log(
      LogEvent(
        level: LogLevel.info,
        code: LogCode.screenOpened,
        operation: operation,
      ),
    );
  }

  void _setAudioMode(Gameplay2StudioAudioMode mode) {
    final voice = mode == Gameplay2StudioAudioMode.celestialAndDarkTitan;
    _session.setAudioMix(
      _session.audioMix.copyWith(
        mode: mode,
        voiceEnabled: voice,
        duckingEnabled: voice,
      ),
    );
    final operation = mode == Gameplay2StudioAudioMode.celestialAndDarkTitan
        ? 'gameplay2_studio_audio_with_voice'
        : 'gameplay2_studio_audio_sfx_only';
    DiagnosticRuntime.logger.log(
      LogEvent(
        level: LogLevel.info,
        code: LogCode.screenOpened,
        operation: operation,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    return Scaffold(
      key: const Key('gameplay2-studio-scaffold'),
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(copy.gameplay2StudioTitle)),
      body: ArcadeBackdrop(
        celestial: false,
        child: ListenableBuilder(
          listenable: _session,
          builder: (context, _) {
            final state = _session.state;
            final m = _session.metrics;
            return Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    children: [
                      Text(
                        copy.gameplay2StudioSubtitle,
                        style: const TextStyle(color: GameTokens.textSecondary),
                      ),
                      const SizedBox(height: 12),
                      InputDecorator(
                        decoration: InputDecoration(
                          labelText: copy.gameplay2StudioScenario,
                          border: const OutlineInputBorder(),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<Gameplay2UatScenarioId>(
                            key: const Key('gameplay2-scenario-picker'),
                            isExpanded: true,
                            value: _session.scenario,
                            items: [
                              for (final id in Gameplay2UatScenarioId.values)
                                DropdownMenuItem(
                                  value: id,
                                  child: Text(id.label),
                                ),
                            ],
                            onChanged:
                                _session.inputLocked || _session.generating
                                ? null
                                : (v) {
                                    if (v != null) _session.setScenario(v);
                                  },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.icon(
                            key: const Key('gameplay2-regenerate'),
                            onPressed:
                                _session.inputLocked || _session.generating
                                ? null
                                : () {
                                    _applySeedFromField();
                                    _session.restartSameSeed();
                                  },
                            icon: _session.generating
                                ? const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.refresh),
                            label: Text(copy.gameplay2StudioRegenerate),
                          ),
                          if (suggestedTapFor(_session.scenario) != null)
                            OutlinedButton(
                              key: const Key('gameplay2-restart-demo'),
                              onPressed: _session.generating
                                  ? null
                                  : () => _session.restartAndPlayDemo(
                                      reducedMotion: _reducedMotion,
                                    ),
                              child: Text(copy.gameplay2StudioRestartDemo),
                            ),
                          OutlinedButton(
                            key: const Key('gameplay2-quiet-terminal'),
                            onPressed:
                                _session.inputLocked || _session.generating
                                ? null
                                : () => _session.applyQuietTerminal(
                                    reducedMotion: _reducedMotion,
                                  ),
                            child: Text(copy.gameplay2StudioQuietTerminal),
                          ),
                          if (suggestedTapFor(_session.scenario) != null)
                            OutlinedButton(
                              key: const Key('gameplay2-cascade-terminal'),
                              onPressed:
                                  _session.inputLocked || _session.generating
                                  ? null
                                  : () => _session.applyCascadeTerminal(
                                      reducedMotion: _reducedMotion,
                                    ),
                              child: Text(copy.gameplay2StudioCascadeTerminal),
                            ),
                          OutlinedButton(
                            key: const Key('gameplay2-rapid-reject'),
                            onPressed:
                                _session.inputLocked || _session.generating
                                ? null
                                : _session.probeRapidReject,
                            child: Text(copy.gameplay2StudioRapidReject),
                          ),
                        ],
                      ),
                      if (_session.loadError != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          '${copy.gameplay2StudioLoadError}: ${_session.loadError}',
                          style: const TextStyle(color: GameTokens.danger),
                        ),
                      ],
                      const SizedBox(height: 12),
                      if (state != null && state.status == V4GameStatus.ended)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            copy.gameplay2StudioTerminalBanner,
                            key: const Key('gameplay2-terminal-presentation'),
                          ),
                        ),
                      if (state != null)
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            Gameplay2V4Board(
                              key: const Key('gameplay2-board'),
                              state: state,
                              presentationCells: _session.presentationCells,
                              selectedOfferIndex: _session.selectedOfferIndex,
                              enabled:
                                  !_session.inputLocked && !_session.generating,
                              onSelectOffer: _session.selectOffer,
                              onTapCell: (row, col) => _session.tapCell(
                                row,
                                col,
                                reducedMotion: _reducedMotion,
                              ),
                              explosionFlash: _session.explosionFlash,
                              shiftCue: _session.shiftCue,
                              comboCue: _session.comboCue,
                              comboTurkish: copy.isTurkish,
                              celestialImpact: _session.celestialImpact,
                              reducedMotion: _reducedMotion,
                            ),
                          ],
                        ),
                      if (state != null) ...[
                        const SizedBox(height: 8),
                        Text(
                          copy.gameplay2StudioScoreLine(
                            state.score,
                            state.turnsUsed,
                          ),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ],
                  ),
                ),
                Material(
                  color: GameTokens.surface.withValues(alpha: 0.96),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: MediaQuery.sizeOf(context).height * 0.42,
                    ),
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        ExpansionTile(
                          key: const Key('gameplay2-audio-tile'),
                          title: Text(copy.gameplay2StudioAudioTitle),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Text(
                                copy.gameplay2StudioAudioHint,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: GameTokens.textSecondary,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  ChoiceChip(
                                    key: const Key(
                                      'gameplay2-audio-mode-combined',
                                    ),
                                    label: Text(
                                      copy.gameplay2StudioAudioModeCombined,
                                    ),
                                    selected:
                                        _session.audioMix.mode ==
                                        Gameplay2StudioAudioMode
                                            .celestialAndDarkTitan,
                                    onSelected: (_) => _setAudioMode(
                                      Gameplay2StudioAudioMode
                                          .celestialAndDarkTitan,
                                    ),
                                  ),
                                  ChoiceChip(
                                    key: const Key(
                                      'gameplay2-audio-mode-celestial',
                                    ),
                                    label: Text(
                                      copy.gameplay2StudioAudioModeCelestial,
                                    ),
                                    selected:
                                        _session.audioMix.mode ==
                                        Gameplay2StudioAudioMode.celestialOnly,
                                    onSelected: (_) => _setAudioMode(
                                      Gameplay2StudioAudioMode.celestialOnly,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              copy.gameplay2StudioAudioVoiceState(
                                _session.audioMix.voiceAllowed,
                              ),
                              textAlign: TextAlign.center,
                            ),
                            _AudioSlider(
                              label: copy.gameplay2StudioAudioExplosion,
                              sliderKey: const Key(
                                'gameplay2-audio-explosion-volume',
                              ),
                              value: _session.audioMix.explosionGain,
                              onChanged: (v) => _session.setAudioMix(
                                _session.audioMix.copyWith(explosionGain: v),
                              ),
                            ),
                            _AudioSlider(
                              label: copy.gameplay2StudioAudioVoice,
                              sliderKey: const Key(
                                'gameplay2-audio-voice-volume',
                              ),
                              value: _session.audioMix.voiceGain,
                              onChanged: (v) => _session.setAudioMix(
                                _session.audioMix.copyWith(voiceGain: v),
                              ),
                            ),
                            _AudioSlider(
                              label:
                                  '${copy.gameplay2StudioAudioOnset}: ${_session.audioMix.voiceOnset.inMilliseconds} ms',
                              sliderKey: const Key(
                                'gameplay2-audio-voice-onset',
                              ),
                              value:
                                  _session.audioMix.voiceOnset.inMilliseconds /
                                  400,
                              onChanged: (v) => _session.setAudioMix(
                                _session.audioMix.copyWith(
                                  voiceOnset: Duration(
                                    milliseconds: (v * 400).round(),
                                  ),
                                ),
                              ),
                            ),
                            SwitchListTile(
                              key: const Key('gameplay2-audio-voice-enabled'),
                              title: Text(
                                copy.gameplay2StudioAudioVoiceEnabled,
                              ),
                              value: _session.audioMix.voiceAllowed,
                              onChanged:
                                  _session.audioMix.mode ==
                                      Gameplay2StudioAudioMode
                                          .celestialAndDarkTitan
                                  ? (enabled) => _session.setAudioMix(
                                      _session.audioMix.copyWith(
                                        voiceEnabled: enabled,
                                        duckingEnabled:
                                            enabled &&
                                            _session.audioMix.duckingEnabled,
                                      ),
                                    )
                                  : null,
                            ),
                            _AudioSlider(
                              label:
                                  '${copy.gameplay2StudioFinaleGapQuiet}: ${_session.audioMix.finaleGapQuietMs} ms',
                              sliderKey: const Key(
                                'gameplay2-finale-gap-quiet',
                              ),
                              value: _session.audioMix.finaleGapQuietMs / 200,
                              onChanged: (v) => _session.setAudioMix(
                                _session.audioMix.copyWith(
                                  finaleGapQuietMs: (v * 200).round(),
                                ),
                              ),
                            ),
                            _AudioSlider(
                              label:
                                  '${copy.gameplay2StudioFinaleGapCascade}: ${_session.audioMix.finaleGapCascadeMs} ms',
                              sliderKey: const Key(
                                'gameplay2-finale-gap-cascade',
                              ),
                              value: _session.audioMix.finaleGapCascadeMs / 200,
                              onChanged: (v) => _session.setAudioMix(
                                _session.audioMix.copyWith(
                                  finaleGapCascadeMs: (v * 200).round(),
                                ),
                              ),
                            ),
                            SwitchListTile(
                              key: const Key('gameplay2-audio-mute'),
                              title: Text(copy.gameplay2StudioAudioMute),
                              value: _boundSfx?.muted ?? _session.audio.muted,
                              onChanged: (muted) {
                                final sfx = _boundSfx;
                                if (sfx != null) {
                                  sfx.muted = muted;
                                } else {
                                  _session.syncAudioMuted(muted);
                                }
                                setState(() {});
                              },
                            ),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                OutlinedButton(
                                  key: const Key('gameplay2-preview-place'),
                                  onPressed: () => _session.previewAudio(
                                    Gameplay2SfxId.place,
                                  ),
                                  child: Text(copy.gameplay2StudioPreviewPlace),
                                ),
                                OutlinedButton(
                                  key: const Key('gameplay2-preview-reject'),
                                  onPressed: () => _session.previewAudio(
                                    Gameplay2SfxId.reject,
                                  ),
                                  child: Text(
                                    copy.gameplay2StudioPreviewReject,
                                  ),
                                ),
                                OutlinedButton(
                                  key: const Key('gameplay2-preview-finale'),
                                  onPressed: () => _session.previewAudio(
                                    Gameplay2SfxId.gameEnd,
                                  ),
                                  child: Text(
                                    copy.gameplay2StudioPreviewFinale,
                                  ),
                                ),
                              ],
                            ),
                            SwitchListTile(
                              key: const Key('gameplay2-audio-ducking'),
                              title: Text(copy.gameplay2StudioAudioDucking),
                              value:
                                  _session.audioMix.voiceAllowed &&
                                  _session.audioMix.duckingEnabled,
                              onChanged: _session.audioMix.voiceAllowed
                                  ? (enabled) => _session.setAudioMix(
                                      _session.audioMix.copyWith(
                                        duckingEnabled: enabled,
                                      ),
                                    )
                                  : null,
                            ),
                          ],
                        ),
                        ExpansionTile(
                          key: const Key('gameplay2-haptic-tile'),
                          title: Text(copy.gameplay2StudioHapticTitle),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Text(
                                _session.hapticsEnabled
                                    ? copy.gameplay2StudioHapticHint
                                    : copy.gameplay2StudioHapticPreferenceOff,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: GameTokens.textSecondary,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  ChoiceChip(
                                    key: const Key(
                                      'gameplay2-haptic-mode-legacy',
                                    ),
                                    label: Text(
                                      copy.gameplay2StudioHapticLegacy,
                                    ),
                                    selected:
                                        _session.hapticStyle ==
                                        Gameplay2HapticStyle.legacy,
                                    onSelected: (_) => _setHapticStyle(
                                      Gameplay2HapticStyle.legacy,
                                    ),
                                  ),
                                  ChoiceChip(
                                    key: const Key(
                                      'gameplay2-haptic-mode-progressive',
                                    ),
                                    label: Text(
                                      copy.gameplay2StudioHapticProgressive,
                                    ),
                                    selected:
                                        _session.hapticStyle ==
                                        Gameplay2HapticStyle.progressive,
                                    onSelected: (_) => _setHapticStyle(
                                      Gameplay2HapticStyle.progressive,
                                    ),
                                  ),
                                  ChoiceChip(
                                    key: const Key('gameplay2-haptic-mode-off'),
                                    label: Text(copy.gameplay2StudioHapticOff),
                                    selected:
                                        _session.hapticStyle ==
                                        Gameplay2HapticStyle.disabled,
                                    onSelected: (_) => _setHapticStyle(
                                      Gameplay2HapticStyle.disabled,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            _AudioSlider(
                              label:
                                  '${copy.gameplay2StudioHapticIntensity}: ${_session.hapticIntensity.toStringAsFixed(2)}',
                              sliderKey: const Key(
                                'gameplay2-haptic-intensity',
                              ),
                              value: (_session.hapticIntensity - 0.5) / 0.5,
                              onChanged: (v) =>
                                  _session.setHapticIntensity(0.5 + (v * 0.5)),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final wave in const [1, 2, 3, 4, 5, 6])
                                    OutlinedButton(
                                      key: Key(
                                        'gameplay2-haptic-preview-$wave',
                                      ),
                                      onPressed: _hapticPreviewEnabled
                                          ? () => _session.previewHaptic(wave)
                                          : null,
                                      child: Text(
                                        wave == 6
                                            ? copy.gameplay2StudioHapticPreview(
                                                'W6+',
                                              )
                                            : copy.gameplay2StudioHapticPreview(
                                                'W$wave',
                                              ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        ExpansionTile(
                          key: const Key('gameplay2-impact-tile'),
                          title: Text(copy.gameplay2StudioImpactTitle),
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Text(
                                copy.gameplay2StudioImpactHint,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: GameTokens.textSecondary,
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  ChoiceChip(
                                    key: const Key('gameplay2-impact-legacy'),
                                    label: Text(
                                      copy.gameplay2StudioImpactLegacy,
                                    ),
                                    selected: !_session.celestialImpact,
                                    onSelected: (_) => _setImpactStyle(false),
                                  ),
                                  ChoiceChip(
                                    key: const Key(
                                      'gameplay2-impact-celestial',
                                    ),
                                    label: Text(
                                      copy.gameplay2StudioImpactCelestial,
                                    ),
                                    selected: _session.celestialImpact,
                                    onSelected: (_) => _setImpactStyle(true),
                                  ),
                                ],
                              ),
                            ),
                            SwitchListTile(
                              key: const Key('gameplay2-impact-reduced'),
                              title: Text(copy.gameplay2StudioImpactReduced),
                              subtitle: Text(
                                _osReducedMotion
                                    ? copy.gameplay2StudioImpactReducedOs
                                    : copy.gameplay2StudioImpactReducedHint,
                                style: const TextStyle(fontSize: 12),
                              ),
                              value: _reducedMotion,
                              onChanged: _osReducedMotion
                                  ? null
                                  : (value) => setState(
                                      () => _previewReducedMotion = value,
                                    ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final wave in const [1, 2, 3, 4, 5, 6])
                                    OutlinedButton(
                                      key: Key(
                                        'gameplay2-impact-preview-$wave',
                                      ),
                                      onPressed: () =>
                                          _session.previewEscalation(
                                            wave,
                                            sound:
                                                !(_boundSfx?.muted ??
                                                    _session.audio.muted),
                                          ),
                                      child: Text(
                                        copy.gameplay2StudioImpactPreview(wave),
                                      ),
                                    ),
                                  OutlinedButton(
                                    key: const Key('gameplay2-impact-sequence'),
                                    onPressed: () =>
                                        _session.previewEscalationSequence(
                                          sound:
                                              !(_boundSfx?.muted ??
                                                  _session.audio.muted),
                                        ),
                                    child: Text(
                                      copy.gameplay2StudioImpactSequence,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        CelestialAtmosphereStudioPanel(
                          copy: copy,
                          reducedMotion: _reducedMotion,
                        ),
                        ExpansionTile(
                          key: const Key('gameplay2-metrics-tile'),
                          title: Text(copy.gameplay2StudioMetricsTitle),
                          initiallyExpanded: false,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Text(
                                copy.gameplay2StudioSpecialPreviews,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
                              child: Text(
                                'Candidate premium craft — board 40 vs offer 52 (not production-locked)',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: GameTokens.textSecondary,
                                ),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: KeyedSubtree(
                                key: Key('gameplay2-special-previews'),
                                child: _SpecialSizeCompareRow(),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Wrap(
                                spacing: 8,
                                children: [
                                  for (final d in V4Difficulty.values)
                                    ChoiceChip(
                                      key: Key('gameplay2-diff-${d.wire}'),
                                      label: Text(d.wire.toUpperCase()),
                                      selected: _session.difficulty == d,
                                      onSelected: _session.inputLocked
                                          ? null
                                          : (_) => _session.setDifficulty(d),
                                    ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      key: const Key('gameplay2-seed-field'),
                                      controller: _seedController,
                                      keyboardType: TextInputType.number,
                                      decoration: InputDecoration(
                                        labelText: copy.gameplay2StudioSeed,
                                        border: const OutlineInputBorder(),
                                        isDense: true,
                                      ),
                                      onSubmitted: (_) => _applySeedFromField(),
                                    ),
                                  ),
                                  IconButton(
                                    key: const Key('gameplay2-apply-seed'),
                                    tooltip: copy.gameplay2StudioApplySeed,
                                    onPressed: _applySeedFromField,
                                    icon: const Icon(Icons.check),
                                  ),
                                ],
                              ),
                            ),
                            _MetricLine(label: 'Ruleset', value: m.ruleset),
                            _MetricLine(label: 'Generator', value: m.generator),
                            _MetricLine(
                              label: 'Balance',
                              value: m.balanceLabel,
                            ),
                            _MetricLine(label: 'Seed', value: '${m.seed}'),
                            _MetricLine(
                              label: copy.gameplay2StudioMetricOccupied,
                              value:
                                  'initial ${m.initialOccupied} · current ${m.occupied} · target ${m.targetOccupied}',
                            ),
                            _MetricLine(label: 'Score', value: '${m.score}'),
                            _MetricLine(
                              label: 'Turns',
                              value:
                                  'used ${m.turnsUsed} · remaining ${m.turnsRemaining}',
                            ),
                            _MetricLine(
                              label: copy.gameplay2StudioMetricSpecials,
                              value:
                                  'planned ${m.specialsPlanned} · played ${m.specialsPlayed} · cleared ${m.specialsCleared}',
                            ),
                            _MetricLine(
                              label: 'Combos',
                              value:
                                  '2+ ${m.combo2} · 3+ ${m.combo3} · 4+ ${m.combo4} · 5+ ${m.combo5plus}',
                            ),
                            _MetricLine(
                              label: copy.gameplay2StudioMetricBonus,
                              value: '${m.bonusGranted}',
                            ),
                            _MetricLine(
                              label: copy.gameplay2StudioMetricLastWaves,
                              value:
                                  '${m.lastWaveCount} (${m.lastSpecialActivations} activations, +${m.lastBonusThisMove} bonus)',
                            ),
                            _MetricLine(
                              label: copy.gameplay2StudioMetricGenLatency,
                              value: '${m.genLatencyMs} ms',
                            ),
                            _MetricLine(
                              label: copy.gameplay2StudioMetricStateHash,
                              value: m.stateHashV4.isEmpty
                                  ? '—'
                                  : m.stateHashV4,
                              mono: true,
                            ),
                            const SizedBox(height: 8),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

final class _AudioSlider extends StatelessWidget {
  const _AudioSlider({
    required this.label,
    required this.sliderKey,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final Key sliderKey;
  final double value;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(label, style: const TextStyle(fontSize: 13)),
          ),
          Expanded(
            flex: 3,
            child: Slider(
              key: sliderKey,
              value: value.clamp(0.0, 1.0).toDouble(),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}

final class _SpecialSizeCompareRow extends StatelessWidget {
  const _SpecialSizeCompareRow();

  @override
  Widget build(BuildContext context) {
    final samples = <(String, V4Piece)>[
      ('Joker', V4Piece.wild(direction: V4Direction.up)),
      (
        'Bomb',
        V4Piece.bomb(shape: V4Shape.diamond, direction: V4Direction.down),
      ),
      (
        'Lightning',
        V4Piece.lightning(
          shape: V4Shape.triangle,
          direction: V4Direction.up,
          axis: V4Axis.vertical,
        ),
      ),
      (
        '×2',
        V4Piece.multiplier(shape: V4Shape.circle, direction: V4Direction.right),
      ),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final (label, piece) in samples)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: _SpecialPreviewPair(label: label, piece: piece),
            ),
        ],
      ),
    );
  }
}

final class _SpecialPreviewPair extends StatelessWidget {
  const _SpecialPreviewPair({required this.label, required this.piece});

  final String label;
  final V4Piece piece;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: Key('gameplay2-preview-${piece.kind.wire}'),
      children: [
        Row(
          children: [
            _SizedStone(piece: piece, size: 40, caption: 'board 40'),
            const SizedBox(width: 8),
            _SizedStone(piece: piece, size: 52, caption: 'offer 52'),
          ],
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}

final class _SizedStone extends StatelessWidget {
  const _SizedStone({
    required this.piece,
    required this.size,
    required this.caption,
  });

  final V4Piece piece;
  final double size;
  final String caption;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          width: size + 8,
          height: size + 8,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieceGlyph(piece: legacyPieceForV4Glyph(piece), size: size),
              SpecialStoneMark(kind: piece.kind, size: size, axis: piece.axis),
            ],
          ),
        ),
        Text(
          caption,
          style: const TextStyle(fontSize: 10, color: GameTokens.textMuted),
        ),
      ],
    );
  }
}

final class _MetricLine extends StatelessWidget {
  const _MetricLine({
    required this.label,
    required this.value,
    this.mono = false,
  });

  final String label;
  final String value;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: const TextStyle(color: GameTokens.textSecondary),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: TextStyle(
                fontFamily: mono ? 'monospace' : null,
                fontSize: mono ? 11 : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
