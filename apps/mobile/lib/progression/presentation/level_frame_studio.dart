import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_prototype.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Staging-only visual comparison for PZD-63 frame prototypes.
/// Uses the same [ProfileFrame] production sizes as profile/leaderboard.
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
    final copy = TournamentCopy.of(context);
    final snap = ProgressionMath.snapshotForXp(
      ProgressionMath.thresholdXp(_previewLevel),
    );
    final localeIsTr = Localizations.localeOf(context).languageCode == 'tr';
    final protoTitle = localeIsTr ? _prototype.titleTr : _prototype.titleEn;

    return Scaffold(
      backgroundColor: GameTokens.surface,
      appBar: AppBar(
        title: Text(copy.levelFrameStudioTitle),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            copy.levelFrameStudioSubtitle,
            style: const TextStyle(color: GameTokens.textSecondary),
          ),
          const SizedBox(height: 16),
          Center(
            child: Column(
              children: [
                ProfileFrame(
                  frameKey: Key('frame-proto-${_prototype.wire}'),
                  photoUrl: null,
                  semanticLabel: copy.providerPhotoLabel,
                  frameTier: _tier,
                  layout: ProfileFrameLayout.profile,
                  prototypeOverride: _prototype,
                ),
                const SizedBox(height: 12),
                ProfileLevelChip(level: snap.level),
                const SizedBox(height: 8),
                Text(
                  '${_prototype.wire} · $protoTitle',
                  style: const TextStyle(
                    color: GameTokens.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  copy.levelFrameStudioPaletteLine(
                    tierWire: _tier.wire,
                    level: snap.level,
                  ),
                  style: const TextStyle(color: GameTokens.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            copy.levelFrameStudioPrototypeSection,
            style: Theme.of(context).textTheme.titleMedium,
          ),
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
          Text(
            copy.levelFrameStudioTierSection,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final tier in ProfileFrameTier.values)
                ChoiceChip(
                  key: Key('studio-tier-${tier.wire}'),
                  label: Text(copy.profileFramePrestigeName(tier)),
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
            copy.levelFrameStudioLevelSamples,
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
          Text(
            copy.levelFrameStudioCompactHint,
            style: const TextStyle(color: GameTokens.textSecondary),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final proto in [
                ProfileFramePrototypeId.proto01Hairline,
                ProfileFramePrototypeId.proto07CrestShield,
                ProfileFramePrototypeId.proto10InfinityRibbon,
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: ProfileFrame(
                    photoUrl: null,
                    semanticLabel: copy.providerPhotoLabel,
                    frameTier: _tier,
                    layout: ProfileFrameLayout.compact,
                    prototypeOverride: proto,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
