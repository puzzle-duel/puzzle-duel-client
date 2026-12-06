import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';

/// Staging-only artwork candidates. Not production profile frames.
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

  String get title => switch (this) {
        ProfileFramePrototypeId.proto01Hairline => 'Hairline Ring',
        ProfileFramePrototypeId.proto02DualBand => 'Dual Band',
        ProfileFramePrototypeId.proto03BeveledCoin => 'Beveled Coin',
        ProfileFramePrototypeId.proto04FacetedOctagon => 'Faceted Octagon',
        ProfileFramePrototypeId.proto05LaurelNotch => 'Laurel Notch',
        ProfileFramePrototypeId.proto06OrbitDots => 'Orbit Dots',
        ProfileFramePrototypeId.proto07CrestShield => 'Crest Shield',
        ProfileFramePrototypeId.proto08PrismSplit => 'Prism Split',
        ProfileFramePrototypeId.proto09HaloArc => 'Halo Arc',
        ProfileFramePrototypeId.proto10InfinityRibbon => 'Infinity Ribbon',
      };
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
            primary: Color(0xFF9DB7C8),
            secondary: Color(0xFF5E7585),
            accent: Color(0xFFD7E7F1),
          ),
        ProfileFrameTier.diamond => const ProfileFramePrototypePalette(
            primary: Color(0xFF7EC8E3),
            secondary: Color(0xFF3A7FA0),
            accent: Color(0xFFD6F3FF),
          ),
        ProfileFrameTier.legendary => const ProfileFramePrototypePalette(
            primary: Color(0xFFE4572E),
            secondary: Color(0xFF8E1F0E),
            accent: Color(0xFFFFC857),
          ),
        ProfileFrameTier.mythic => const ProfileFramePrototypePalette(
            primary: Color(0xFF9B5DE5),
            secondary: Color(0xFF4C1D95),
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

final class ProfileFramePrototypePainter extends CustomPainter {
  ProfileFramePrototypePainter({
    required this.prototype,
    required this.palette,
  });

  final ProfileFramePrototypeId prototype;
  final ProfileFramePrototypePalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2;
    switch (prototype) {
      case ProfileFramePrototypeId.proto01Hairline:
        _strokeCircle(canvas, center, radius * 0.92, palette.primary, 2.5);
      case ProfileFramePrototypeId.proto02DualBand:
        _strokeCircle(canvas, center, radius * 0.94, palette.secondary, 5);
        _strokeCircle(canvas, center, radius * 0.86, palette.accent, 1.5);
      case ProfileFramePrototypeId.proto03BeveledCoin:
        _strokeCircle(canvas, center, radius * 0.94, palette.secondary, 7);
        _strokeCircle(canvas, center, radius * 0.90, palette.primary, 3);
        _arc(
          canvas,
          center,
          radius * 0.90,
          -math.pi * 0.85,
          math.pi * 0.55,
          palette.accent,
          2,
        );
      case ProfileFramePrototypeId.proto04FacetedOctagon:
        _polygon(canvas, center, radius * 0.95, 8, palette.primary, 3.5);
        _strokeCircle(canvas, center, radius * 0.78, palette.secondary, 1.5);
      case ProfileFramePrototypeId.proto05LaurelNotch:
        _strokeCircle(canvas, center, radius * 0.88, palette.primary, 3);
        for (var i = 0; i < 8; i++) {
          final a = -math.pi / 2 + i * (math.pi / 4);
          final inner = Offset(
            center.dx + math.cos(a) * radius * 0.88,
            center.dy + math.sin(a) * radius * 0.88,
          );
          final outer = Offset(
            center.dx + math.cos(a) * radius * 0.98,
            center.dy + math.sin(a) * radius * 0.98,
          );
          canvas.drawLine(
            inner,
            outer,
            Paint()
              ..color = palette.accent
              ..strokeWidth = 2.2
              ..strokeCap = StrokeCap.round,
          );
        }
      case ProfileFramePrototypeId.proto06OrbitDots:
        _strokeCircle(canvas, center, radius * 0.82, palette.primary, 3);
        for (var i = 0; i < 6; i++) {
          final a = -math.pi / 2 + i * (math.pi / 3);
          canvas.drawCircle(
            Offset(
              center.dx + math.cos(a) * radius * 0.94,
              center.dy + math.sin(a) * radius * 0.94,
            ),
            radius * 0.055,
            Paint()..color = palette.accent,
          );
        }
      case ProfileFramePrototypeId.proto07CrestShield:
        final path = Path()
          ..moveTo(center.dx, center.dy - radius * 0.95)
          ..cubicTo(
            center.dx + radius * 0.85,
            center.dy - radius * 0.75,
            center.dx + radius * 0.88,
            center.dy + radius * 0.15,
            center.dx,
            center.dy + radius * 0.98,
          )
          ..cubicTo(
            center.dx - radius * 0.88,
            center.dy + radius * 0.15,
            center.dx - radius * 0.85,
            center.dy - radius * 0.75,
            center.dx,
            center.dy - radius * 0.95,
          )
          ..close();
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.5
            ..color = palette.primary,
        );
        _strokeCircle(canvas, center, radius * 0.72, palette.secondary, 1.5);
      case ProfileFramePrototypeId.proto08PrismSplit:
        final rect = Rect.fromCircle(center: center, radius: radius * 0.92);
        canvas.drawArc(
          rect,
          math.pi,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = palette.primary,
        );
        canvas.drawArc(
          rect,
          0,
          math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = palette.secondary,
        );
      case ProfileFramePrototypeId.proto09HaloArc:
        _strokeCircle(canvas, center, radius * 0.86, palette.secondary, 3);
        _arc(
          canvas,
          center,
          radius * 0.96,
          -math.pi * 0.95,
          math.pi * 0.9,
          palette.accent,
          4,
        );
      case ProfileFramePrototypeId.proto10InfinityRibbon:
        _strokeCircle(canvas, center, radius * 0.84, palette.secondary, 2.5);
        final ribbon = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..color = palette.accent
          ..strokeCap = StrokeCap.round;
        for (final sign in [-1.0, 1.0]) {
          final c = Offset(center.dx + sign * radius * 0.22, center.dy);
          canvas.drawOval(
            Rect.fromCenter(
              center: c,
              width: radius * 0.42,
              height: radius * 0.28,
            ),
            ribbon,
          );
        }
    }

    // Photo well placeholder (studio only).
    canvas.drawCircle(
      center,
      radius * 0.70,
      Paint()..color = const Color(0xFF1B222C),
    );
  }

  void _strokeCircle(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double width,
  ) {
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  void _arc(
    Canvas canvas,
    Offset center,
    double radius,
    double start,
    double sweep,
    Color color,
    double width,
  ) {
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
  }

  void _polygon(
    Canvas canvas,
    Offset center,
    double radius,
    int sides,
    Color color,
    double width,
  ) {
    final path = Path();
    for (var i = 0; i < sides; i++) {
      final a = -math.pi / 2 + i * (2 * math.pi / sides);
      final p = Offset(
        center.dx + math.cos(a) * radius,
        center.dy + math.sin(a) * radius,
      );
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant ProfileFramePrototypePainter oldDelegate) =>
      oldDelegate.prototype != prototype ||
      oldDelegate.palette.primary != palette.primary ||
      oldDelegate.palette.secondary != palette.secondary ||
      oldDelegate.palette.accent != palette.accent;
}
