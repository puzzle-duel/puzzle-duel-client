import 'dart:math' as math;
import 'dart:ui';

/// Staging comparison for the combo reward. Legacy keeps the previous
/// callout and burst. Celestial Impact V2 is the physical-UAT candidate.
enum Gameplay2ImpactStyle { legacy, celestial }

/// One immutable cascade tier. Waves above five reuse tier 5.
final class ComboEscalationTier {
  const ComboEscalationTier({
    required this.tier,
    required this.fontSize,
    required this.fontWeight,
    required this.overshoot,
    required this.glowDp,
    required this.typographyMs,
    required this.radiusScale,
    required this.particleBudget,
    required this.light,
    required this.shockwaves,
    required this.shakeDp,
    required this.effectMs,
    required this.core,
    required this.glow,
  });

  final int tier;
  final double fontSize;
  final int fontWeight;
  final double overshoot;
  final double glowDp;
  final int typographyMs;
  final double radiusScale;
  final int particleBudget;
  final double light;
  final int shockwaves;
  final double shakeDp;
  final int effectMs;
  final Color core;
  final Color glow;
}

/// Shared presentation profile. Typography, explosions, light and shake read
/// these values instead of keeping private copies.
abstract final class ComboEscalationProfile {
  static const tiers = <ComboEscalationTier>[
    ComboEscalationTier(
      tier: 1,
      fontSize: 0,
      fontWeight: 800,
      overshoot: 1,
      glowDp: 0,
      typographyMs: 0,
      radiusScale: 1,
      particleBudget: 8,
      light: 0.25,
      shockwaves: 0,
      shakeDp: 0,
      effectMs: 360,
      core: Color(0xFFD7E6E2),
      glow: Color(0xFF16C7AE),
    ),
    ComboEscalationTier(
      tier: 2,
      fontSize: 30,
      fontWeight: 800,
      overshoot: 1.12,
      glowDp: 4,
      typographyMs: 750,
      radiusScale: 1.2,
      particleBudget: 14,
      light: 0.40,
      shockwaves: 1,
      shakeDp: 0,
      effectMs: 440,
      core: Color(0xFF5EEAD4),
      glow: Color(0xFF16C7AE),
    ),
    ComboEscalationTier(
      tier: 3,
      fontSize: 38,
      fontWeight: 900,
      overshoot: 1.20,
      glowDp: 8,
      typographyMs: 1000,
      radiusScale: 1.5,
      particleBudget: 24,
      light: 0.60,
      shockwaves: 1,
      shakeDp: 1,
      effectMs: 520,
      core: Color(0xFFC4B5FD),
      glow: Color(0xFF9564F9),
    ),
    ComboEscalationTier(
      tier: 4,
      fontSize: 46,
      fontWeight: 900,
      overshoot: 1.28,
      glowDp: 14,
      typographyMs: 1250,
      radiusScale: 1.9,
      particleBudget: 36,
      light: 0.80,
      shockwaves: 2,
      shakeDp: 3,
      effectMs: 640,
      core: Color(0xFFFCD77B),
      glow: Color(0xFFEFAC35),
    ),
    ComboEscalationTier(
      tier: 5,
      fontSize: 56,
      fontWeight: 900,
      overshoot: 1.36,
      glowDp: 22,
      typographyMs: 1650,
      radiusScale: 2.5,
      particleBudget: 56,
      light: 1,
      shockwaves: 3,
      shakeDp: 5,
      effectMs: 780,
      core: Color(0xFFFFF2D0),
      glow: Color(0xFFCF9AFF),
    ),
  ];

  static ComboEscalationTier of(int wave) {
    final tier = wave <= 1 ? 1 : (wave >= 5 ? 5 : wave);
    return tiers[tier - 1];
  }
}

/// How long the settled headline may remain after the board unlocks.
int comboHeadlineHoldMs(int wave) {
  final tier = ComboEscalationProfile.of(wave);
  if (tier.typographyMs <= 0) return 900;
  return math.max(900, tier.typographyMs);
}

/// Progress to seek when a higher cascade replaces the active headline.
/// `null` means the current motion continues.
double? comboRetargetProgress({required int fromWave, required int toWave}) {
  if (toWave <= fromWave) return null;
  return 0.14;
}

/// Normalized headline motion from the approved prototype.
final class ComboMotionSample {
  const ComboMotionSample(this.scale, this.opacity, this.dy);

  final double scale;
  final double opacity;
  final double dy;
}

double _easeOut(double t) {
  final u = t.clamp(0.0, 1.0);
  return 1 - (1 - u) * (1 - u);
}

ComboMotionSample sampleComboMotion({
  required double progress,
  required double overshoot,
  required bool reducedMotion,
}) {
  if (reducedMotion) {
    final t = progress.clamp(0.0, 1.0);
    final opacity = t < 0.18 ? t / 0.18 : (t > 0.82 ? (1 - t) / 0.18 : 1.0);
    return ComboMotionSample(1, opacity.clamp(0.0, 1.0), 0);
  }
  const marks = <double>[0, 0.14, 0.25, 0.36, 0.75, 1];
  final scales = <double>[0.45, overshoot, 0.96, 1, 1, 1.06];
  const opacities = <double>[0, 1, 1, 1, 1, 0];
  const offsets = <double>[16, 0, 0, 0, 0, -20];
  final t = progress.clamp(0.0, 1.0);
  var index = 0;
  while (index < marks.length - 2 && t > marks[index + 1]) {
    index++;
  }
  final span = marks[index + 1] - marks[index];
  final local = span <= 0 ? 1.0 : _easeOut((t - marks[index]) / span);
  double mix(List<double> values) =>
      values[index] + (values[index + 1] - values[index]) * local;
  return ComboMotionSample(mix(scales), mix(opacities), mix(offsets));
}

/// One scale for every tier on this board, based on the widest capped headline
/// at its peak animation scale.
double comboSharedScale({required double boardWidth, required bool turkish}) {
  final sample = turkish ? 'DURDURULAMAZ!' : 'UNSTOPPABLE!';
  final tier = ComboEscalationProfile.of(5);
  return comboTypographyScale(
    boardWidth: boardWidth,
    fontSize: tier.fontSize,
    peakScale: math.max(tier.overshoot, 1.06),
    text: sample,
  );
}

double comboTypographyScale({
  required double boardWidth,
  required double fontSize,
  required double peakScale,
  required String text,
}) {
  if (boardWidth <= 16 || fontSize <= 0 || text.isEmpty || peakScale <= 0) {
    return 1;
  }
  const charFactor = 0.56;
  final peakWidth = fontSize * peakScale * text.length * charFactor;
  final limit = boardWidth - 16;
  if (peakWidth <= limit) return 1;
  return limit / peakWidth;
}

double comboPeakWidth({
  required double boardWidth,
  required bool turkish,
  required int wave,
}) {
  final tier = ComboEscalationProfile.of(wave < 2 ? 5 : wave);
  final scale = comboSharedScale(boardWidth: boardWidth, turkish: turkish);
  final font = tier.fontSize * scale;
  final sample = turkish ? 'DURDURULAMAZ!' : 'UNSTOPPABLE!';
  return font * math.max(tier.overshoot, 1.06) * sample.length * 0.56;
}

String comboSupportingCopy(int wave) => wave >= 2 ? '$wave× COMBO' : '';
