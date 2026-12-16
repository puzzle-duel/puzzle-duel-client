import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Staging comparison for the combo reward. Legacy keeps the previous
/// callout and burst. Celestial Impact V2 is the physical-UAT candidate.
enum Gameplay2ImpactStyle { legacy, celestial }

/// One immutable cascade tier. Waves six and above reuse tier 6.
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
    ComboEscalationTier(
      tier: 6,
      fontSize: 64,
      fontWeight: 900,
      overshoot: 1.42,
      glowDp: 28,
      typographyMs: 1950,
      radiusScale: 3.15,
      particleBudget: 80,
      light: 1,
      shockwaves: 4,
      shakeDp: 7,
      effectMs: 1000,
      core: Color(0xFFFFF7E6),
      glow: Color(0xFFFFD166),
    ),
  ];

  static ComboEscalationTier of(int wave) {
    final tier = wave <= 1 ? 1 : (wave >= 6 ? 6 : wave);
    return tiers[tier - 1];
  }
}

/// How long the settled headline may remain after the board unlocks.
int comboHeadlineHoldMs(int wave) {
  final tier = ComboEscalationProfile.of(wave);
  if (tier.typographyMs <= 0) return 900;
  return math.max(900, tier.typographyMs);
}

/// Visual state to carry into the next tier. `null` keeps the current motion.
ComboMotionSample? comboRetargetOrigin({
  required int fromWave,
  required int toWave,
  required double progress,
  required bool reducedMotion,
}) {
  if (toWave <= fromWave || fromWave < 2) return null;
  return sampleComboMotion(
    progress: progress,
    overshoot: ComboEscalationProfile.of(fromWave).overshoot,
    reducedMotion: reducedMotion,
  );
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

/// Continues from [origin] into this tier's curve. Progress 0 is [origin].
ComboMotionSample sampleRetargetedComboMotion({
  required double progress,
  required double overshoot,
  required bool reducedMotion,
  required ComboMotionSample origin,
}) {
  final natural = sampleComboMotion(
    progress: progress,
    overshoot: overshoot,
    reducedMotion: reducedMotion,
  );
  final blend = _easeOut((progress / 0.36).clamp(0.0, 1.0));
  return ComboMotionSample(
    origin.scale + (natural.scale - origin.scale) * blend,
    origin.opacity + (natural.opacity - origin.opacity) * blend,
    origin.dy + (natural.dy - origin.dy) * blend,
  );
}

/// Approved font size for this headline, reduced only when its own measured
/// peak does not fit. W6+ is measured on its own copy and does not shrink W2–W5.
double comboHeadlineFontSize({
  required double boardWidth,
  required int wave,
  required String text,
  double textScale = 1,
}) {
  final tier = ComboEscalationProfile.of(wave);
  if (tier.fontSize <= 0 || text.isEmpty || boardWidth <= 16) {
    return tier.fontSize;
  }
  final limit = boardWidth - 16;
  final peakScale = math.max(tier.overshoot, 1.06);
  final measured = measureComboTextWidth(
    text: text,
    fontSize: tier.fontSize,
    fontWeight: tier.fontWeight,
    textScale: textScale,
  );
  final peakWidth = measured * peakScale;
  if (peakWidth <= limit) return tier.fontSize;
  // Keep a small subpixel reserve for platform font quantization.
  // Every accepted candidate is measured, including the final fallback.
  final target = math.max(0.0, limit - 0.1);
  double fittedWidth(double font) =>
      measureComboTextWidth(
        text: text,
        fontSize: font,
        fontWeight: tier.fontWeight,
        textScale: textScale,
      ) *
      peakScale;
  var font = tier.fontSize * (target / peakWidth);
  for (var guard = 0; guard < 8; guard++) {
    final fittedPeak = fittedWidth(font);
    if (fittedPeak <= target || fittedPeak <= 0) return font;
    final next = font * (target / fittedPeak);
    font = math.max(0.0, next < font - 0.001 ? next : font - 0.05);
  }
  // The ratio loop can stall on glyph-width plateaus. Keep only a
  // measured fitting lower bound instead of returning an unchecked size.
  var low = 0.0;
  var high = font;
  for (var guard = 0; guard < 20; guard++) {
    final mid = (low + high) / 2;
    if (fittedWidth(mid) <= target) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return low;
}

double measureComboTextWidth({
  required String text,
  required double fontSize,
  required int fontWeight,
  double textScale = 1,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight >= 900 ? FontWeight.w900 : FontWeight.w800,
        fontStyle: FontStyle.italic,
        letterSpacing: 0.6,
      ),
    ),
    textDirection: TextDirection.ltr,
    textScaler: TextScaler.linear(textScale <= 0 ? 1 : textScale),
    maxLines: 1,
  )..layout();
  return painter.width;
}

double comboMeasuredPeakWidth({
  required double boardWidth,
  required int wave,
  required String text,
  double textScale = 1,
}) {
  final tier = ComboEscalationProfile.of(wave);
  final font = comboHeadlineFontSize(
    boardWidth: boardWidth,
    wave: wave,
    text: text,
    textScale: textScale,
  );
  return measureComboTextWidth(
        text: text,
        fontSize: font,
        fontWeight: tier.fontWeight,
        textScale: textScale,
      ) *
      math.max(tier.overshoot, 1.06);
}

String comboSupportingCopy(int wave) => wave >= 2 ? '$wave× COMBO' : '';
