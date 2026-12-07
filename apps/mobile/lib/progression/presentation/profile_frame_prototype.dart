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
            primary: Color(0xFF8A93A3),
            secondary: Color(0xFF5C6573),
            accent: Color(0xFFB7C0CE),
          ),
        ProfileFrameTier.bronze => const ProfileFramePrototypePalette(
            primary: Color(0xFFB87333),
            secondary: Color(0xFF7A4A1E),
            accent: Color(0xFFE0A66B),
          ),
        ProfileFrameTier.silver => const ProfileFramePrototypePalette(
            primary: Color(0xFFC0C7D1),
            secondary: Color(0xFF7E8794),
            accent: Color(0xFFE8EEF5),
          ),
        ProfileFrameTier.gold => const ProfileFramePrototypePalette(
            primary: Color(0xFFD4A017),
            secondary: Color(0xFF8A6508),
            accent: Color(0xFFF2D56B),
          ),
        ProfileFrameTier.platinum => const ProfileFramePrototypePalette(
            primary: Color(0xFF9FB4C7),
            secondary: Color(0xFF5C6B7A),
            accent: Color(0xFFD7E3EE),
          ),
        ProfileFrameTier.diamond => const ProfileFramePrototypePalette(
            primary: Color(0xFF6EC6FF),
            secondary: Color(0xFF2F6F9E),
            accent: Color(0xFFBDEBFF),
          ),
        ProfileFrameTier.legendary => const ProfileFramePrototypePalette(
            primary: Color(0xFFE4572E),
            secondary: Color(0xFF8C1C13),
            accent: Color(0xFFFFC857),
          ),
        ProfileFrameTier.mythic => const ProfileFramePrototypePalette(
            primary: Color(0xFF9B5DE5),
            secondary: Color(0xFF5A189A),
            accent: Color(0xFFF15BB5),
          ),
        ProfileFrameTier.immortal => const ProfileFramePrototypePalette(
            primary: Color(0xFF00BBF9),
            secondary: Color(0xFF005F73),
            accent: Color(0xFF80FFDB),
          ),
        ProfileFrameTier.infinity => const ProfileFramePrototypePalette(
            primary: Color(0xFF22223B),
            secondary: Color(0xFF4A4E69),
            accent: Color(0xFFC9ADA7),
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
