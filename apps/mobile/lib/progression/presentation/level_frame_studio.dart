import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Staging-only visual comparison for PZD-63 frame prototypes.
/// Never mutates real XP / awards / public profile state.
final class LevelFrameStudioScreen extends StatefulWidget {
  const LevelFrameStudioScreen({super.key});

  @override
  State<LevelFrameStudioScreen> createState() => _LevelFrameStudioScreenState();
}

final class _LevelFrameStudioScreenState extends State<LevelFrameStudioScreen> {
  ProfileFramePrototypeId _prototype = ProfileFramePrototypeId.proto01Hairline;
  ProfileFrameTier _tier = ProfileFrameTier.infinity;
  int _previewLevel = 1000;

  @override
  void initState() {
    super.initState();
    DiagnosticRuntime.logger.log(
      LogEvent(
        level: LogLevel.info,
        code: LogCode.screenOpened,
        operation: 'level_frame_studio_opened',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = ProfileFramePrototypePalette.forTier(_tier);
    final snap = ProgressionMath.snapshotForXp(
      ProgressionMath.thresholdXp(_previewLevel),
    );

    return Scaffold(
      backgroundColor: GameTokens.surface,
      appBar: AppBar(
        title: const Text('Level Frame Studio (STAGING)'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Prototypes only. Final artwork requires owner UAT. '
            'No live XP mutation.',
            style: TextStyle(color: GameTokens.textSecondary),
          ),
          const SizedBox(height: 16),
          Center(
            child: Column(
              children: [
                SizedBox(
                  key: Key('frame-proto-${_prototype.wire}'),
                  width: 168,
                  height: 168,
                  child: CustomPaint(
                    painter: ProfileFramePrototypePainter(
                      prototype: _prototype,
                      palette: palette,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ProfileLevelChip(level: snap.level),
                const SizedBox(height: 8),
                Text(
                  '${_prototype.wire} · ${_prototype.title}',
                  style: const TextStyle(
                    color: GameTokens.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  '${_tier.wire} palette · preview L${snap.level}',
                  style: const TextStyle(color: GameTokens.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text('Prototype', style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final proto in ProfileFramePrototypeId.values)
                ChoiceChip(
                  key: Key('studio-proto-${proto.wire}'),
                  label: Text(proto.wire),
                  selected: proto == _prototype,
                  onSelected: (_) => setState(() => _prototype = proto),
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text('Tier palette', style: Theme.of(context).textTheme.titleMedium),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tier in ProfileFrameTier.values)
                ChoiceChip(
                  key: Key('studio-tier-${tier.wire}'),
                  label: Text(tier.wire),
                  selected: tier == _tier,
                  onSelected: (_) {
                    setState(() {
                      _tier = tier;
                      _previewLevel = tier.minLevel;
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Large level layout samples',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final level in [9, 99, 999, 9999, 10000, 100000])
                ProfileLevelChip(level: level),
            ],
          ),
          const SizedBox(height: 24),
          const Text(
            'Leaderboard thumbnail scale (28 px photo well)',
            style: TextStyle(color: GameTokens.textSecondary),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final proto in [
                ProfileFramePrototypeId.proto01Hairline,
                ProfileFramePrototypeId.proto06OrbitDots,
                ProfileFramePrototypeId.proto10InfinityRibbon,
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: SizedBox(
                    width: 40,
                    height: 40,
                    child: CustomPaint(
                      painter: ProfileFramePrototypePainter(
                        prototype: proto,
                        palette: palette,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
