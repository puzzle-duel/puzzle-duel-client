import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Bundled identity mark. Vector only; no downloaded or generated bitmap.
final class BundledAvatar extends StatelessWidget {
  const BundledAvatar({super.key, required this.avatarKey, this.size = 40});

  final String avatarKey;
  final double size;

  @override
  Widget build(BuildContext context) {
    final index = int.tryParse(avatarKey.replaceAll(RegExp(r'\D'), '')) ?? 1;
    return Semantics(
      label: avatarKey,
      child: CustomPaint(
        size: Size.square(size),
        painter: _BundledAvatarPainter(index: index.clamp(1, 12)),
      ),
    );
  }
}

final class _BundledAvatarPainter extends CustomPainter {
  const _BundledAvatarPainter({required this.index});

  final int index;

  static const _colors = [
    GameTokens.accent,
    GameTokens.circleFill,
    GameTokens.diamondFill,
    GameTokens.triangleFill,
    GameTokens.scoreGlow,
    GameTokens.notifyInfo,
    GameTokens.success,
    Color(0xFFE07A5F),
    Color(0xFF8ECAE6),
    Color(0xFFB8F2E6),
    Color(0xFFFFB4A2),
    Color(0xFFD4A5FF),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final color = _colors[(index - 1) % _colors.length];
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    canvas.drawCircle(center, radius, Paint()..color = color.withValues(alpha: 0.22));
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = color,
    );
    final paint = Paint()..color = color;
    switch (index % 4) {
      case 1:
        canvas.drawCircle(center, radius * 0.38, paint);
      case 2:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: center, width: radius, height: radius),
            Radius.circular(radius * 0.18),
          ),
          paint,
        );
      case 3:
        final path = Path()
          ..moveTo(center.dx, center.dy - radius * 0.46)
          ..lineTo(center.dx + radius * 0.42, center.dy + radius * 0.34)
          ..lineTo(center.dx - radius * 0.42, center.dy + radius * 0.34)
          ..close();
        canvas.drawPath(path, paint);
      default:
        canvas.drawOval(
          Rect.fromCenter(center: center, width: radius * 1.05, height: radius * 0.62),
          paint,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _BundledAvatarPainter oldDelegate) =>
      oldDelegate.index != index;
}
