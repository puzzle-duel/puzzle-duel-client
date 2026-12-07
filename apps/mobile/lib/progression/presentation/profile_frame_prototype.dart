import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/progression/presentation/profile_frame_geometry.dart';

/// UAT artwork candidates for the ten prestige tiers (not owner-approved).
enum ProfileFramePrototypeId {
  proto01Hairline,
  proto02DualBand,
  proto03BeveledCoin,
  proto04FacetedOctagon,
  proto05LaurelNotch,
  proto06OrbitDots,
  proto07CrestShield,
  proto08PrismSplit,
  proto09HaloArc,
  proto10InfinityRibbon;

  String get wire => switch (this) {
        ProfileFramePrototypeId.proto01Hairline => 'proto_01',
        ProfileFramePrototypeId.proto02DualBand => 'proto_02',
        ProfileFramePrototypeId.proto03BeveledCoin => 'proto_03',
        ProfileFramePrototypeId.proto04FacetedOctagon => 'proto_04',
        ProfileFramePrototypeId.proto05LaurelNotch => 'proto_05',
        ProfileFramePrototypeId.proto06OrbitDots => 'proto_06',
        ProfileFramePrototypeId.proto07CrestShield => 'proto_07',
        ProfileFramePrototypeId.proto08PrismSplit => 'proto_08',
        ProfileFramePrototypeId.proto09HaloArc => 'proto_09',
        ProfileFramePrototypeId.proto10InfinityRibbon => 'proto_10',
      };

  String get titleEn => switch (this) {
        ProfileFramePrototypeId.proto01Hairline => 'Hairline Ring',
        ProfileFramePrototypeId.proto02DualBand => 'Dual Band',
        ProfileFramePrototypeId.proto03BeveledCoin => 'Beveled Coin',
        ProfileFramePrototypeId.proto04FacetedOctagon => 'Faceted Octagon',
        ProfileFramePrototypeId.proto05LaurelNotch => 'Laurel Notch',
        ProfileFramePrototypeId.proto06OrbitDots => 'Orbit Dots',
        ProfileFramePrototypeId.proto07CrestShield => 'Crest Shield',
        ProfileFramePrototypeId.proto08PrismSplit => 'Twin Crescent',
        ProfileFramePrototypeId.proto09HaloArc => 'Triple Halo',
        ProfileFramePrototypeId.proto10InfinityRibbon => 'Infinity Ribbon',
      };

  String get titleTr => switch (this) {
        ProfileFramePrototypeId.proto01Hairline => 'İnce Halka',
        ProfileFramePrototypeId.proto02DualBand => 'Çift Bant',
        ProfileFramePrototypeId.proto03BeveledCoin => 'Eğimli Madalyon',
        ProfileFramePrototypeId.proto04FacetedOctagon => 'Kesik Sekizgen',
        ProfileFramePrototypeId.proto05LaurelNotch => 'Defne Çentik',
        ProfileFramePrototypeId.proto06OrbitDots => 'Yörünge Noktaları',
        ProfileFramePrototypeId.proto07CrestShield => 'Taçlı Kalkan',
        ProfileFramePrototypeId.proto08PrismSplit => 'İkiz Hilal',
        ProfileFramePrototypeId.proto09HaloArc => 'Üçlü Hale',
        ProfileFramePrototypeId.proto10InfinityRibbon => 'Sonsuzluk Şeridi',
      };

  @Deprecated('Use titleEn / localized Studio copy')
  String get title => titleEn;
}

/// Approximate metal palette for prototype comparison (not final brand tokens).
final class ProfileFramePrototypePalette {
  const ProfileFramePrototypePalette({
    required this.primary,
    required this.secondary,
    required this.accent,
  });

  final Color primary;
  final Color secondary;
  final Color accent;

  static ProfileFramePrototypePalette forTier(ProfileFrameTier tier) =>
      switch (tier) {
        ProfileFrameTier.neutral => const ProfileFramePrototypePalette(
            primary: Color(0xFF8B95A5),
            secondary: Color(0xFF4E5664),
            accent: Color(0xFFD5DCE6),
          ),
        ProfileFrameTier.bronze => const ProfileFramePrototypePalette(
            primary: Color(0xFFC07A3A),
            secondary: Color(0xFF6E3A14),
            accent: Color(0xFFF0C08A),
          ),
        ProfileFrameTier.silver => const ProfileFramePrototypePalette(
            primary: Color(0xFFC9D0DA),
            secondary: Color(0xFF6F7886),
            accent: Color(0xFFF5F8FC),
          ),
        ProfileFrameTier.gold => const ProfileFramePrototypePalette(
            primary: Color(0xFFE0B13A),
            secondary: Color(0xFF8A6208),
            accent: Color(0xFFFFE9A0),
          ),
        ProfileFrameTier.platinum => const ProfileFramePrototypePalette(
            primary: Color(0xFFB7C9D8),
            secondary: Color(0xFF5A6B7A),
            accent: Color(0xFFF0F7FC),
          ),
        ProfileFrameTier.diamond => const ProfileFramePrototypePalette(
            primary: Color(0xFF7AD0FF),
            secondary: Color(0xFF1F5F8F),
            accent: Color(0xFFE8F7FF),
          ),
        ProfileFrameTier.legendary => const ProfileFramePrototypePalette(
            primary: Color(0xFFC9CED6),
            secondary: Color(0xFF4A5564),
            accent: Color(0xFFFFD27A),
          ),
        ProfileFrameTier.mythic => const ProfileFramePrototypePalette(
            primary: Color(0xFFB08CFF),
            secondary: Color(0xFF4B1D8F),
            accent: Color(0xFFFFB3E0),
          ),
        ProfileFrameTier.immortal => const ProfileFramePrototypePalette(
            primary: Color(0xFFFFD56A),
            secondary: Color(0xFF8A5A10),
            accent: Color(0xFFFFF1B5),
          ),
        ProfileFrameTier.infinity => const ProfileFramePrototypePalette(
            primary: Color(0xFFB8BEC8),
            secondary: Color(0xFF3A3F55),
            accent: Color(0xFFE8D5CF),
          ),
      };
}

/// Thin Studio/debug painter — delegates to the production geometry module.
final class ProfileFramePrototypePainter extends CustomPainter {
  ProfileFramePrototypePainter({
    required this.prototype,
    required this.palette,
    required this.photoRadius,
    this.reduceMotion = false,
    this.simplify = false,
  });

  final ProfileFramePrototypeId prototype;
  final ProfileFramePrototypePalette palette;
  final double photoRadius;
  final bool reduceMotion;
  final bool simplify;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = math.min(size.width, size.height) / 2;
    paintProfileFrameGeometry(
      canvas: canvas,
      center: center,
      outerRadius: outerRadius,
      photoRadius: photoRadius,
      prototype: prototype,
      palette: palette,
      reduceMotion: reduceMotion,
      simplify: simplify,
    );
  }

  @override
  bool shouldRepaint(covariant ProfileFramePrototypePainter oldDelegate) =>
      oldDelegate.prototype != prototype ||
      oldDelegate.palette != palette ||
      oldDelegate.photoRadius != photoRadius ||
      oldDelegate.reduceMotion != reduceMotion ||
      oldDelegate.simplify != simplify;
}
