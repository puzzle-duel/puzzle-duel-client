import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_v3_candidate_painter.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_level_chip.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

/// Staging-only Option A UAT: production vs premium-candidate frames.
///
/// Does **not** mutate live XP / awards / public profile state and does **not**
/// wire the premium painter into production [ProfileFrame].
final class LevelFrameStudioScreen extends StatefulWidget {
  const LevelFrameStudioScreen({super.key});

  @override
  State<LevelFrameStudioScreen> createState() => _LevelFrameStudioScreenState();
}

final class _LevelFrameStudioScreenState extends State<LevelFrameStudioScreen> {
  ProfileFrameTier _focusTier = ProfileFrameTier.legendary;
  bool _forceReduceMotion = false;
  /// `null` inherits ambient brightness; otherwise forces light/dark Studio chrome.
  Brightness? _studioBrightness;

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
    final ambient = Theme.of(context);
    final brightness = _studioBrightness ?? ambient.brightness;
    final dark = brightness == Brightness.dark;
    final theme = ThemeData(
      brightness: brightness,
      useMaterial3: ambient.useMaterial3,
      colorScheme: ColorScheme.fromSeed(
        seedColor: GameTokens.accent,
        brightness: brightness,
      ),
      scaffoldBackgroundColor: dark ? GameTokens.bgDeep : const Color(0xFFF3F5F8),
      appBarTheme: AppBarTheme(
        backgroundColor: dark ? GameTokens.surface : Colors.white,
        foregroundColor: dark ? GameTokens.textPrimary : const Color(0xFF152038),
      ),
    );
    final media = MediaQuery.of(context);
    final studioMedia = media.copyWith(disableAnimations: _forceReduceMotion);

    return MediaQuery(
      data: studioMedia,
      child: Theme(
        data: theme,
        child: Scaffold(
          key: const Key('level-frame-studio-scaffold'),
          backgroundColor: theme.scaffoldBackgroundColor,
          appBar: AppBar(
            title: Text(copy.levelFrameStudioTitle),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                copy.levelFrameStudioSubtitle,
                style: TextStyle(
                  color: dark ? GameTokens.textSecondary : const Color(0xFF3A4A62),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                copy.levelFrameStudioFootprintLine,
                style: TextStyle(
                  color: dark ? GameTokens.textSecondary : const Color(0xFF3A4A62),
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              _StudioControls(
                forceReduceMotion: _forceReduceMotion,
                studioBrightness: _studioBrightness,
                onReduceMotionChanged: (v) =>
                    setState(() => _forceReduceMotion = v),
                onBrightnessChanged: (v) =>
                    setState(() => _studioBrightness = v),
              ),
              const SizedBox(height: 20),
              Text(
                copy.levelFrameStudioFocusCompareSection,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tier in ProfileFrameTier.values)
                    ChoiceChip(
                      key: Key('studio-tier-${tier.wire}'),
                      label: Text(copy.profileFramePrestigeName(tier)),
                      selected: tier == _focusTier,
                      onSelected: (_) => setState(() => _focusTier = tier),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              _FocusCompareCard(
                tier: _focusTier,
                reduceMotion: _forceReduceMotion,
                dark: dark,
              ),
              const SizedBox(height: 24),
              Text(
                copy.levelFrameStudioAllTiersSection,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              for (final tier in ProfileFrameTier.values) ...[
                _TierCompareRow(
                  tier: tier,
                  reduceMotion: _forceReduceMotion,
                  dark: dark,
                  focused: tier == _focusTier,
                ),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 8),
              Text(
                copy.levelFrameStudioLevelSamples,
                style: theme.textTheme.titleMedium,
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
            ],
          ),
        ),
      ),
    );
  }
}

final class _StudioControls extends StatelessWidget {
  const _StudioControls({
    required this.forceReduceMotion,
    required this.studioBrightness,
    required this.onReduceMotionChanged,
    required this.onBrightnessChanged,
  });

  final bool forceReduceMotion;
  final Brightness? studioBrightness;
  final ValueChanged<bool> onReduceMotionChanged;
  final ValueChanged<Brightness?> onBrightnessChanged;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          copy.levelFrameStudioAppearanceSection,
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              key: const Key('studio-brightness-system'),
              label: Text(copy.levelFrameStudioBrightnessSystem),
              selected: studioBrightness == null,
              onSelected: (_) => onBrightnessChanged(null),
            ),
            ChoiceChip(
              key: const Key('studio-brightness-light'),
              label: Text(copy.levelFrameStudioBrightnessLight),
              selected: studioBrightness == Brightness.light,
              onSelected: (_) => onBrightnessChanged(Brightness.light),
            ),
            ChoiceChip(
              key: const Key('studio-brightness-dark'),
              label: Text(copy.levelFrameStudioBrightnessDark),
              selected: studioBrightness == Brightness.dark,
              onSelected: (_) => onBrightnessChanged(Brightness.dark),
            ),
          ],
        ),
        SwitchListTile(
          key: const Key('studio-reduce-motion'),
          contentPadding: EdgeInsets.zero,
          title: Text(copy.levelFrameStudioReduceMotion),
          value: forceReduceMotion,
          onChanged: onReduceMotionChanged,
        ),
      ],
    );
  }
}

final class _FocusCompareCard extends StatelessWidget {
  const _FocusCompareCard({
    required this.tier,
    required this.reduceMotion,
    required this.dark,
  });

  final ProfileFrameTier tier;
  final bool reduceMotion;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final level = tier.minLevel;
    final labelColor = dark ? GameTokens.textSecondary : const Color(0xFF3A4A62);
    return Card(
      key: Key('studio-focus-${tier.wire}'),
      color: dark ? GameTokens.surface : Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Text(
              '${copy.profileFramePrestigeName(tier)} · L$level',
              style: TextStyle(
                color: dark ? GameTokens.textPrimary : const Color(0xFF152038),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _LabeledPair(
                    title: copy.levelFrameStudioProductionLabel,
                    profile: ProfileFrame(
                      key: Key('studio-prod-profile-${tier.wire}'),
                      photoUrl: null,
                      semanticLabel: copy.providerPhotoLabel,
                      frameTier: tier,
                      layout: ProfileFrameLayout.profile,
                    ),
                    compact: ProfileFrame(
                      key: Key('studio-prod-compact-${tier.wire}'),
                      photoUrl: null,
                      semanticLabel: copy.providerPhotoLabel,
                      frameTier: tier,
                      layout: ProfileFrameLayout.compact,
                    ),
                    labelColor: labelColor,
                  ),
                ),
                Expanded(
                  child: _LabeledPair(
                    title: copy.levelFrameStudioPremiumCandidateLabel,
                    profile: _PremiumCandidateFrame(
                      key: Key('studio-premium-profile-${tier.wire}'),
                      tier: tier,
                      layout: ProfileFrameLayout.profile,
                      reduceMotion: reduceMotion,
                      semanticLabel: copy.providerPhotoLabel,
                    ),
                    compact: _PremiumCandidateFrame(
                      key: Key('studio-premium-compact-${tier.wire}'),
                      tier: tier,
                      layout: ProfileFrameLayout.compact,
                      reduceMotion: reduceMotion,
                      semanticLabel: copy.providerPhotoLabel,
                    ),
                    labelColor: labelColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ProfileLevelChip(level: level),
            Text(
              copy.levelFrameStudioPaletteLine(
                tierWire: tier.wire,
                level: ProgressionMath.snapshotForXp(
                  ProgressionMath.thresholdXp(level),
                ).level,
              ),
              style: TextStyle(color: labelColor),
            ),
          ],
        ),
      ),
    );
  }
}

final class _TierCompareRow extends StatelessWidget {
  const _TierCompareRow({
    required this.tier,
    required this.reduceMotion,
    required this.dark,
    required this.focused,
  });

  final ProfileFrameTier tier;
  final bool reduceMotion;
  final bool dark;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final border = focused
        ? Border.all(color: GameTokens.accent, width: 1.5)
        : null;
    return DecoratedBox(
      key: Key('studio-row-\${tier.wire}'),
      decoration: BoxDecoration(
        color: dark ? GameTokens.surface.withValues(alpha: 0.55) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: border,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              copy.profileFramePrestigeName(tier),
              style: TextStyle(
                color: dark ? GameTokens.textPrimary : const Color(0xFF152038),
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _TierPreviewColumn(
                    title: copy.levelFrameStudioProductionLabel,
                    profile: ProfileFrame(
                      photoUrl: null,
                      semanticLabel: copy.providerPhotoLabel,
                      frameTier: tier,
                      layout: ProfileFrameLayout.profile,
                    ),
                    compact: ProfileFrame(
                      photoUrl: null,
                      semanticLabel: copy.providerPhotoLabel,
                      frameTier: tier,
                      layout: ProfileFrameLayout.compact,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _TierPreviewColumn(
                    title: copy.levelFrameStudioPremiumCandidateLabel,
                    profile: _PremiumCandidateFrame(
                      tier: tier,
                      layout: ProfileFrameLayout.profile,
                      reduceMotion: reduceMotion,
                      semanticLabel: copy.providerPhotoLabel,
                    ),
                    compact: _PremiumCandidateFrame(
                      tier: tier,
                      layout: ProfileFrameLayout.compact,
                      reduceMotion: reduceMotion,
                      semanticLabel: copy.providerPhotoLabel,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

final class _TierPreviewColumn extends StatelessWidget {
  const _TierPreviewColumn({
    required this.title,
    required this.profile,
    required this.compact,
  });

  final String title;
  final Widget profile;
  final Widget compact;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 28,
          child: Center(
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        profile,
        const SizedBox(height: 8),
        compact,
      ],
    );
  }
}

final class _LabeledPair extends StatelessWidget {
  const _LabeledPair({
    required this.title,
    required this.profile,
    required this.compact,
    required this.labelColor,
  });

  final String title;
  final Widget profile;
  final Widget compact;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: labelColor,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 8),
        profile,
        const SizedBox(height: 8),
        compact,
        const SizedBox(height: 4),
        Text(
          '104/120 · 28/36',
          style: TextStyle(color: labelColor, fontSize: 10),
        ),
      ],
    );
  }
}

/// Studio-only premium candidate preview — never used by production ProfileFrame.
final class _PremiumCandidateFrame extends StatelessWidget {
  const _PremiumCandidateFrame({
    super.key,
    required this.tier,
    required this.layout,
    required this.reduceMotion,
    required this.semanticLabel,
  });

  final ProfileFrameTier tier;
  final ProfileFrameLayout layout;
  final bool reduceMotion;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final photo = layout == ProfileFrameLayout.profile
        ? ProfileFrame.profilePhotoSize
        : ProfileFrame.compactPhotoSize;
    final outer = layout == ProfileFrameLayout.profile
        ? ProfileFrame.profileOuterSize
        : ProfileFrame.compactOuterSize;
    return RepaintBoundary(
      child: SizedBox(
        width: outer,
        height: outer,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.hardEdge,
          children: [
            ProviderPhoto(
              photoUrl: null,
              size: photo,
              semanticLabel: semanticLabel,
            ),
            IgnorePointer(
              child: CustomPaint(
                size: Size(outer, outer),
                painter: ProfileFrameV3CandidatePainter(
                  tier: tier,
                  reduceMotion: reduceMotion,
                  photoRadius: photo / 2,
                  simplify: layout == ProfileFrameLayout.compact,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
