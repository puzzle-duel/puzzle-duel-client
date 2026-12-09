import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_overlay.dart';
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
  const Gameplay2StudioScreen({super.key});

  @override
  State<Gameplay2StudioScreen> createState() => _Gameplay2StudioScreenState();
}

final class _Gameplay2StudioScreenState extends State<Gameplay2StudioScreen> {
  late final Gameplay2StudioSession _session;
  final _seedController = TextEditingController(text: '42');

  @override
  void initState() {
    super.initState();
    _session = Gameplay2StudioSession();
    DiagnosticRuntime.logger.log(
      LogEvent(
        level: LogLevel.info,
        code: LogCode.screenOpened,
        operation: 'gameplay2_studio_opened',
      ),
    );
  }

  @override
  void dispose() {
    _session.dispose();
    _seedController.dispose();
    super.dispose();
  }

  bool get _reducedMotion {
    final mq = MediaQuery.maybeOf(context);
    return mq?.disableAnimations == true ||
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures
            .reduceMotion;
  }

  void _applySeedFromField() {
    final parsed = int.tryParse(_seedController.text.trim());
    if (parsed != null) {
      _session.setSeed(parsed);
    }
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
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
              children: [
                Text(
                  copy.gameplay2StudioSubtitle,
                  style: const TextStyle(color: GameTokens.textSecondary),
                ),
                const SizedBox(height: 16),
                Text(copy.gameplay2StudioDifficulty, style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final d in V4Difficulty.values)
                      ChoiceChip(
                        key: Key('gameplay2-diff-${d.wire}'),
                        label: Text(d.wire.toUpperCase()),
                        selected: _session.difficulty == d,
                        onSelected: (_) => _session.setDifficulty(d),
                      ),
                  ],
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
                      onChanged: (v) {
                        if (v != null) _session.setScenario(v);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        key: const Key('gameplay2-seed-field'),
                        controller: _seedController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: copy.gameplay2StudioSeed,
                          border: const OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _applySeedFromField(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      key: const Key('gameplay2-apply-seed'),
                      tooltip: copy.gameplay2StudioApplySeed,
                      onPressed: _applySeedFromField,
                      icon: const Icon(Icons.check),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      key: const Key('gameplay2-regenerate'),
                      onPressed: _session.inputLocked
                          ? null
                          : () {
                              _applySeedFromField();
                              _session.restartSameSeed();
                            },
                      icon: const Icon(Icons.refresh),
                      label: Text(copy.gameplay2StudioRegenerate),
                    ),
                    if (suggestedTapFor(_session.scenario) != null)
                      OutlinedButton(
                        key: const Key('gameplay2-suggested-tap'),
                        onPressed: _session.inputLocked
                            ? null
                            : () {
                                if (_session.selectedOfferIndex == null) {
                                  _session.selectOffer(0);
                                }
                                _session.applySuggestedTap();
                              },
                        child: Text(copy.gameplay2StudioSuggestedTap),
                      ),
                  ],
                ),
                if (_session.loadError != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    '${copy.gameplay2StudioLoadError}: ${_session.loadError}',
                    style: const TextStyle(color: GameTokens.danger),
                  ),
                ],
                const SizedBox(height: 16),
                Material(
                  type: MaterialType.transparency,
                  child: ExpansionTile(
                  key: const Key('gameplay2-metrics-tile'),
                  title: Text(copy.gameplay2StudioMetricsTitle),
                  initiallyExpanded: true,
                  children: [
                    _MetricLine(label: 'Ruleset', value: m.ruleset),
                    _MetricLine(label: 'Generator', value: m.generator),
                    _MetricLine(label: 'Balance', value: m.balanceLabel),
                    _MetricLine(label: 'Seed', value: '${m.seed}'),
                    _MetricLine(
                      label: copy.gameplay2StudioMetricOccupied,
                      value:
                          'initial ${m.initialOccupied} · current ${m.occupied} · target ${m.targetOccupied}',
                    ),
                    _MetricLine(
                      label: 'Score',
                      value: '${m.score}',
                    ),
                    _MetricLine(
                      label: 'Turns',
                      value: 'used ${m.turnsUsed} · remaining ${m.turnsRemaining}',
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
                      value: m.stateHashV4.isEmpty ? '—' : m.stateHashV4,
                      mono: true,
                    ),
                  ],
                ),
                ),
                const SizedBox(height: 8),
                Text(
                  copy.gameplay2StudioSpecialPreviews,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  'Candidate marks — not owner-approved artwork',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: GameTokens.textSecondary,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  children: [
                    _SpecialPreview(
                      key: const Key('gameplay2-preview-wild'),
                      label: 'Joker',
                      piece: V4Piece.wild(direction: V4Direction.up),
                    ),
                    _SpecialPreview(
                      key: const Key('gameplay2-preview-bomb'),
                      label: 'Bomb',
                      piece: V4Piece.bomb(
                        shape: V4Shape.diamond,
                        direction: V4Direction.down,
                      ),
                    ),
                    _SpecialPreview(
                      key: const Key('gameplay2-preview-lightning'),
                      label: 'Lightning',
                      piece: V4Piece.lightning(
                        shape: V4Shape.triangle,
                        direction: V4Direction.up,
                        axis: V4Axis.vertical,
                      ),
                    ),
                    _SpecialPreview(
                      key: const Key('gameplay2-preview-multiplier'),
                      label: 'Multiplier',
                      piece: V4Piece.multiplier(
                        shape: V4Shape.circle,
                        direction: V4Direction.right,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                if (state != null)
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Gameplay2V4Board(
                        key: const Key('gameplay2-board'),
                        state: state,
                        selectedOfferIndex: _session.selectedOfferIndex,
                        enabled: !_session.inputLocked,
                        onSelectOffer: _session.selectOffer,
                        onTapCell: _session.tapCell,
                        explosionFlash: _session.explosionFlash,
                        reducedMotion: _reducedMotion,
                      ),
                      if (_session.comboCue != null)
                        Positioned(
                          top: 12,
                          child: Gameplay2ComboOverlay(
                            wave: _session.comboCue!.wave,
                            bonusPoints: _session.comboCue!.bonusPoints,
                            localeTurkish: copy.isTurkish,
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 12),
                if (state != null)
                  Text(
                    copy.gameplay2StudioScoreLine(state.score, state.turnsUsed),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
              ],
            );
          },
        ),
      ),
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
            child: Text(label, style: const TextStyle(color: GameTokens.textSecondary)),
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

final class _SpecialPreview extends StatelessWidget {
  const _SpecialPreview({
    super.key,
    required this.label,
    required this.piece,
  });

  final String label;
  final V4Piece piece;

  @override
  Widget build(BuildContext context) {
    const size = 72.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieceGlyph(piece: legacyPieceForV4Glyph(piece), size: size),
              SpecialStoneMark(
                kind: piece.kind,
                size: size * 0.55,
                axis: piece.axis,
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}