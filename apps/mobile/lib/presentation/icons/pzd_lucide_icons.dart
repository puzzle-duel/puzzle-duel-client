import 'package:material_ui/material_ui.dart';

/// Shared Lucide-style stroke icons. Same optical size and stroke weight.
enum PzdLucideGlyph { trophy, zap, dumbbell, medal }

final class PzdLucideIcon extends StatelessWidget {
  const PzdLucideIcon({
    super.key,
    required this.glyph,
    required this.color,
    this.size = 28,
    this.strokeWidth = 1.85,
  });

  final PzdLucideGlyph glyph;
  final Color color;
  final double size;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _PzdLucidePainter(
          glyph: glyph,
          color: color,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

final class _PzdLucidePainter extends CustomPainter {
  const _PzdLucidePainter({
    required this.glyph,
    required this.color,
    required this.strokeWidth,
  });

  final PzdLucideGlyph glyph;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final s = size.shortestSide / 24;
    canvas.save();
    canvas.scale(s, s);
    switch (glyph) {
      case PzdLucideGlyph.trophy:
        _trophy(canvas, paint);
      case PzdLucideGlyph.zap:
        _zap(canvas, paint);
      case PzdLucideGlyph.dumbbell:
        _dumbbell(canvas, paint);
      case PzdLucideGlyph.medal:
        _medal(canvas, paint);
    }
    canvas.restore();
  }

  void _trophy(Canvas canvas, Paint paint) {
    final cup = Path()
      ..moveTo(8, 4)
      ..lineTo(16, 4)
      ..lineTo(16, 9)
      ..cubicTo(16, 12.3, 14.2, 14, 12, 14)
      ..cubicTo(9.8, 14, 8, 12.3, 8, 9)
      ..close();
    canvas.drawPath(cup, paint);
    canvas.drawPath(
      Path()
        ..moveTo(8, 6)
        ..cubicTo(5.5, 6, 4.5, 8.2, 6.2, 10.2)
        ..cubicTo(7.1, 11.2, 8, 11.4, 8, 11.4),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(16, 6)
        ..cubicTo(18.5, 6, 19.5, 8.2, 17.8, 10.2)
        ..cubicTo(16.9, 11.2, 16, 11.4, 16, 11.4),
      paint,
    );
    canvas.drawLine(const Offset(12, 14), const Offset(12, 17), paint);
    canvas.drawLine(const Offset(9, 20), const Offset(15, 20), paint);
    canvas.drawLine(const Offset(10, 17), const Offset(14, 17), paint);
  }

  void _zap(Canvas canvas, Paint paint) {
    final bolt = Path()
      ..moveTo(13, 2)
      ..lineTo(4, 14)
      ..lineTo(12, 14)
      ..lineTo(11, 22)
      ..lineTo(20, 10)
      ..lineTo(12, 10)
      ..close();
    canvas.drawPath(bolt, paint);
  }

  void _dumbbell(Canvas canvas, Paint paint) {
    canvas.drawRRect(
      RRect.fromLTRBR(2.5, 8, 6.5, 16, const Radius.circular(1.4)),
      paint,
    );
    canvas.drawRRect(
      RRect.fromLTRBR(17.5, 8, 21.5, 16, const Radius.circular(1.4)),
      paint,
    );
    canvas.drawLine(const Offset(6.5, 12), const Offset(17.5, 12), paint);
    canvas.drawLine(const Offset(4.5, 7), const Offset(4.5, 17), paint);
    canvas.drawLine(const Offset(19.5, 7), const Offset(19.5, 17), paint);
  }

  void _medal(Canvas canvas, Paint paint) {
    canvas.drawCircle(const Offset(12, 14.5), 5.2, paint);
    canvas.drawPath(
      Path()
        ..moveTo(8.2, 4)
        ..lineTo(10.4, 10.2)
        ..moveTo(15.8, 4)
        ..lineTo(13.6, 10.2)
        ..moveTo(8.2, 4)
        ..lineTo(15.8, 4),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _PzdLucidePainter oldDelegate) {
    return oldDelegate.glyph != glyph ||
        oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}
