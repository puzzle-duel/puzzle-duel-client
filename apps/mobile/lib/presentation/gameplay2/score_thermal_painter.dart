import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Owner-approved thermal escalation; the glyph face is kept opaque above FX.
final class ScoreThermalPalette {
  const ScoreThermalPalette(this.face, this.glow, this.edge);

  final Color face;
  final Color glow;
  final Color edge;

  static const _iron = ScoreThermalPalette(
    Color(0xFFFF9181), Color(0xFFDA291C), Color(0xFF481710),
  );
  static const _sparks = ScoreThermalPalette(
    Color(0xFFFFBE87), Color(0xFFFF531D), Color(0xFF592711),
  );
  static const _fire = ScoreThermalPalette(
    Color(0xFFFFF3DB), Color(0xFFFF7A26), Color(0xFF49220D),
  );

  static ScoreThermalPalette forTier(double tier) {
    if (tier <= 4) return _iron;
    final from = tier < 5 ? _iron : _sparks;
    final to = tier < 5 ? _sparks : _fire;
    final t = (tier - (tier < 5 ? 4 : 5)).clamp(0.0, 1.0).toDouble();
    return ScoreThermalPalette(
      Color.lerp(from.face, to.face, t)!,
      Color.lerp(from.glow, to.glow, t)!,
      Color.lerp(from.edge, to.edge, t)!,
    );
  }
}

/// Owns a single shader and a cached mask of the actual score glyphs. The
/// mask is refreshed only when the text/typography/size changes, not per tick.
final class ScoreThermalRenderer {
  static const shaderAsset = 'shaders/score_thermal.frag';
  static final Future<ui.FragmentProgram> _program =
      ui.FragmentProgram.fromAsset(shaderAsset);
  ui.FragmentShader? _shader;
  ui.Image? _mask;
  Object? _maskKey;
  bool _disposed = false;

  Future<void> prepare() async {
    try {
      final program = await _program;
      if (!_disposed && _shader == null) _shader = program.fragmentShader();
    } catch (_) {
      // A renderer without runtime-effect support still gets glyph-based
      // hot glow and sparks, never the rejected individual candle shapes.
      // Native compilation and owner device UAT verify the shader path.
    }
  }

  TextPainter _text(
    String score, TextStyle style, TextDirection direction, TextScaler scaler,
    Size size,
  ) => TextPainter(
    text: TextSpan(text: score, style: style),
    textDirection: direction,
    textScaler: scaler,
    maxLines: 1,
  )..layout(maxWidth: size.width);

  Offset _origin(TextPainter painter, Size size) => Offset(
    (size.width - painter.width) / 2,
    (size.height - painter.height) / 2,
  );

  void paintFire({
    required Canvas canvas, required Size size, required String score,
    required TextStyle style, required TextDirection direction,
    required TextScaler scaler, required double time, required double heat,
  }) {
    if (heat <= 0 || size.isEmpty) return;
    final shader = _shader;
    if (shader == null) {
      _paintFallback(canvas, size, score, style, direction, scaler, time, heat);
      return;
    }
    // Padding allows flames to rise from the glyphs; it is paint-only.
    final px = size.height * .35;
    final py = size.height * .85;
    const rasterScale = 2.0;
    final w = ((size.width + 2 * px) * rasterScale).ceil();
    final h = ((size.height + py + size.height * .15) * rasterScale).ceil();
    final key = (score, style, direction, scaler, size, w, h);
    if (_maskKey != key || _mask == null) {
      final recorder = ui.PictureRecorder();
      final maskCanvas = Canvas(recorder)..scale(rasterScale);
      final text = _text(score, style.copyWith(
        color: Colors.white, shadows: const [],
      ), direction, scaler, size);
      text.paint(maskCanvas, Offset(px, py) + _origin(text, size));
      text.dispose();
      final picture = recorder.endRecording();
      final next = picture.toImageSync(w, h);
      picture.dispose();
      _mask?.dispose();
      _mask = next;
      _maskKey = key;
    }
    final width = w / rasterScale;
    final height = h / rasterScale;
    shader
      ..setFloat(0, width)
      ..setFloat(1, height)
      ..setFloat(2, size.height)
      ..setFloat(3, time)
      ..setFloat(4, heat)
      ..setImageSampler(0, _mask!);
    canvas.save();
    canvas.translate(-px, -py);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..shader = shader,
    );
    canvas.restore();
  }

  // Transformed copies of the glyph mask, not one attached fire shape per
  // digit. Kept behind the foreground even when shader initialization is slow.
  void _paintFallback(
    Canvas canvas, Size size, String score, TextStyle style,
    TextDirection direction, TextScaler scaler, double time, double heat,
  ) {
    for (var i = 0; i < 5; i++) {
      final t = (i + 1) / 5;
      final color = Color.lerp(
        const Color(0xFFFFC05E), const Color(0xFFFF5218), t,
      )!.withValues(alpha: heat * (.28 - .045 * i));
      final text = _text(score, style.copyWith(
        color: color,
        shadows: [Shadow(color: color, blurRadius: 3 + i.toDouble())],
      ), direction, scaler, size);
      canvas.save();
      canvas.translate(
        math.sin(time * 11 + i * 2) * size.height * .035,
        -size.height * t * .36,
      );
      text.paint(canvas, _origin(text, size));
      canvas.restore();
      text.dispose();
    }
  }

  void dispose() {
    _disposed = true;
    _shader?.dispose();
    _mask?.dispose();
    _shader = null;
    _mask = null;
  }
}

/// Paints only behind the opaque score. Bounds, text semantics, hit testing,
/// pulse and the authoritative score remain owned by the existing HUD.
final class ScoreThermalPainter extends CustomPainter {
  const ScoreThermalPainter({
    required this.renderer, required this.score, required this.style,
    required this.direction, required this.scaler, required this.tier,
    required this.heat, required this.time, required this.palette,
  });

  final ScoreThermalRenderer renderer;
  final String score;
  final TextStyle style;
  final TextDirection direction;
  final TextScaler scaler;
  final double tier;
  final double heat;
  final double time;
  final ScoreThermalPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    if (heat <= 0 || size.isEmpty) return;
    final height = size.height;
    final warm = (tier - 3).clamp(0.0, 1.0).toDouble() * heat;
    final glow = palette.glow.withValues(alpha: warm * .8);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = height * .065
      ..color = palette.edge.withValues(alpha: warm);
    final glint = TextPainter(
      text: TextSpan(text: score, style: style.copyWith(
        color: glow,
        shadows: [
          Shadow(color: glow, blurRadius: height * .25),
          Shadow(color: glow.withValues(alpha: warm * .4), blurRadius: height * .42),
        ],
      )),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout(maxWidth: size.width);
    final origin = Offset((size.width - glint.width) / 2, (height - glint.height) / 2);
    glint.paint(canvas, origin);
    glint.dispose();

    // 5: rising embers. 6: more embers + a continuous glyph-mask fire field.
    final sparkHeat = (tier - 4).clamp(0.0, 1.0).toDouble() * heat;
    final flameHeat = (tier - 5).clamp(0.0, 1.0).toDouble() * heat;
    if (flameHeat > 0) {
      renderer.paintFire(
        canvas: canvas, size: size, score: score, style: style,
        direction: direction, scaler: scaler, time: time, heat: flameHeat,
      );
    }
    if (sparkHeat > 0) {
      final count = 9 + (flameHeat * 6).round();
      for (var i = 0; i < count; i++) {
        final phase = (time * (.66 + (i % 4) * .12) + i * .173) % 1;
        final spread = math.sin(i * 49.3);
        final x = size.width * (.5 + spread * .46) +
            spread * height * phase * .30;
        final y = height * .45 - phase * height * (.9 + (i % 4) * .17);
        final opacity = math.sin(phase * math.pi) * sparkHeat * .88;
        final paint = Paint()
          ..color = (i % 3 == 0 ? const Color(0xFFFFF1B9) : const Color(0xFFFF883B))
              .withValues(alpha: opacity)
          ..strokeWidth = height * (.027 + (i % 3) * .007)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(x, y),
          Offset(x - spread * height * .07, y + height * (.05 + phase * .08)),
          paint,
        );
      }
    }
    // A narrow dark contour separates the opaque digit from the fire.
    final outline = TextPainter(
      text: TextSpan(text: score, style: style.copyWith(
        foreground: stroke, shadows: const [],
      )),
      textDirection: direction,
      textScaler: scaler,
      maxLines: 1,
    )..layout(maxWidth: size.width);
    outline.paint(canvas, Offset((size.width - outline.width) / 2, (height - outline.height) / 2));
    outline.dispose();
  }

  @override
  bool shouldRepaint(covariant ScoreThermalPainter oldDelegate) =>
      oldDelegate.renderer != renderer ||
      oldDelegate.score != score ||
      oldDelegate.style != style ||
      oldDelegate.direction != direction ||
      oldDelegate.scaler != scaler ||
      oldDelegate.tier != tier ||
      oldDelegate.heat != heat ||
      oldDelegate.time != time;
}
