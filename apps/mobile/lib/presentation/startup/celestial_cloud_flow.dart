import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/startup/home_presentation_gate.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Canonical Splash → Home transition texture. Do not reuse the static
/// ArcadeBackdrop WebP for this handoff.
const String midnightVioletCloudscapeAsset =
    'assets/branding/midnight_violet_cloudscape.png';

/// Full-screen cover used only for Splash → Home. Starts the close motion.
final class CelestialCloudCoverApp extends StatelessWidget {
  const CelestialCloudCoverApp({
    super.key,
    required this.splash,
    required this.reduceMotion,
    required this.onCovered,
  });

  final Widget splash;
  final bool reduceMotion;
  final VoidCallback onCovered;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Puzzle Duel',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: GameTokens.bgDeep,
        canvasColor: GameTokens.bgDeep,
      ),
      home: Scaffold(
        backgroundColor: GameTokens.bgDeep,
        body: Stack(
          fit: StackFit.expand,
          children: [
            splash,
            CelestialCloudFlow(
              closing: true,
              reduceMotion: reduceMotion,
              onCovered: onCovered,
            ),
          ],
        ),
      ),
    );
  }
}

/// Home is mounted under a fully closed cloud cover, then clouds reverse open.
final class CelestialCloudRevealApp extends StatefulWidget {
  const CelestialCloudRevealApp({
    super.key,
    required this.child,
    required this.reduceMotion,
  });

  final Widget child;
  final bool reduceMotion;

  @override
  State<CelestialCloudRevealApp> createState() =>
      _CelestialCloudRevealAppState();
}

final class _CelestialCloudRevealAppState
    extends State<CelestialCloudRevealApp> {
  var _opening = false;
  var _revealed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_openWhenHomeReady());
  }

  Future<void> _openWhenHomeReady() async {
    await HomePresentationGate.instance.waitUntilReady();
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    setState(() => _opening = true);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_revealed)
          CelestialCloudFlow(
            closing: !_opening,
            startCovered: true,
            reduceMotion: widget.reduceMotion,
            onRevealed: () {
              if (mounted) setState(() => _revealed = true);
            },
          ),
      ],
    );
  }
}

/// Layered Midnight Violet Cloudscape handoff.
/// Close and open share one progress value; open plays it in reverse.
final class CelestialCloudFlow extends StatefulWidget {
  const CelestialCloudFlow({
    super.key,
    required this.closing,
    required this.reduceMotion,
    this.startCovered = false,
    this.onCovered,
    this.onRevealed,
  });

  final bool closing;
  final bool reduceMotion;
  final bool startCovered;
  final VoidCallback? onCovered;
  final VoidCallback? onRevealed;

  static const Duration travel = Duration(milliseconds: 800);
  static const Duration reducedTravel = Duration(milliseconds: 220);

  @override
  State<CelestialCloudFlow> createState() => _CelestialCloudFlowState();
}

final class _CelestialCloudFlowState extends State<CelestialCloudFlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  ui.Image? _image;
  Future<void>? _decode;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.reduceMotion
          ? CelestialCloudFlow.reducedTravel
          : CelestialCloudFlow.travel,
      value: widget.startCovered ? 1 : 0,
    );
    _controller.addStatusListener(_onStatus);
    _decode = _decodeTexture();
    if (!widget.startCovered && widget.closing) {
      unawaited(_controller.forward());
    }
  }

  @override
  void didUpdateWidget(covariant CelestialCloudFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.closing && !widget.closing) {
      unawaited(_controller.reverse());
    }
  }

  Future<void> _decodeTexture() async {
    try {
      final data = await rootBundle.load(midnightVioletCloudscapeAsset);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!mounted) {
        frame.image.dispose();
        return;
      }
      setState(() => _image = frame.image);
    } on Object {
      // Fail open: a missing texture must not strand splash or Home.
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      unawaited(_notifyCoveredWhenReady());
    } else if (status == AnimationStatus.dismissed && !widget.closing) {
      widget.onRevealed?.call();
    }
  }

  Future<void> _notifyCoveredWhenReady() async {
    await _decode;
    if (!mounted) return;
    widget.onCovered?.call();
  }

  @override
  void dispose() {
    _controller.dispose();
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return CustomPaint(
              key: const Key('celestial-cloud-flow'),
              painter: _CloudAtmospherePainter(
                image: _image,
                progress: _controller.value,
                reduceMotion: widget.reduceMotion,
              ),
              child: const SizedBox.expand(),
            );
          },
        ),
      ),
    );
  }
}

/// Progress 0 is fully open, 1 is fully covered. Every layer is a pure
/// function of [progress], so reverse playback retraces the same path.
final class _CloudAtmospherePainter extends CustomPainter {
  const _CloudAtmospherePainter({
    required this.image,
    required this.progress,
    required this.reduceMotion,
  });

  final ui.Image? image;
  final double progress;
  final bool reduceMotion;

  static const _layers = <_CloudLayer>[
    _CloudLayer(
      delay: 0.00,
      src: Rect.fromLTWH(0.00, 0.00, 0.72, 0.58),
      from: Offset(-0.42, -0.28),
      maskCenter: Alignment(-0.55, -0.62),
      maskRadius: 1.05,
    ),
    _CloudLayer(
      delay: 0.06,
      src: Rect.fromLTWH(0.28, 0.00, 0.72, 0.56),
      from: Offset(0.46, -0.22),
      maskCenter: Alignment(0.62, -0.48),
      maskRadius: 1.02,
    ),
    _CloudLayer(
      delay: 0.10,
      src: Rect.fromLTWH(0.00, 0.38, 0.70, 0.62),
      from: Offset(-0.38, 0.34),
      maskCenter: Alignment(-0.58, 0.55),
      maskRadius: 1.08,
    ),
    _CloudLayer(
      delay: 0.14,
      src: Rect.fromLTWH(0.30, 0.40, 0.70, 0.60),
      from: Offset(0.40, 0.30),
      maskCenter: Alignment(0.58, 0.62),
      maskRadius: 1.04,
    ),
    _CloudLayer(
      delay: 0.18,
      src: Rect.fromLTWH(0.12, 0.18, 0.76, 0.64),
      from: Offset(0.00, 0.18),
      maskCenter: Alignment(0.0, 0.08),
      maskRadius: 1.18,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final texture = image;
    if (texture == null || progress <= 0 || size.isEmpty) return;

    final bounds = Offset.zero & size;
    final travel = reduceMotion ? 0.22 : 1.0;
    for (final layer in _layers) {
      final t = layer.localT(progress);
      if (t <= 0) continue;
      _paintLayer(canvas, size, texture, layer, t, travel);
    }

    // Seal remaining seams with the full cloudscape. This fade is also a
    // pure function of progress, so the open path dissolves it first.
    final seal = ((progress - 0.62) / 0.38).clamp(0.0, 1.0);
    if (seal > 0) {
      final eased = Curves.easeInOutCubic.transform(seal);
      canvas.drawImageRect(
        texture,
        Rect.fromLTWH(
          0,
          0,
          texture.width.toDouble(),
          texture.height.toDouble(),
        ),
        bounds,
        Paint()
          ..filterQuality = FilterQuality.high
          ..color = Color.fromRGBO(255, 255, 255, eased),
      );
    }
  }

  void _paintLayer(
    Canvas canvas,
    Size size,
    ui.Image texture,
    _CloudLayer layer,
    double t,
    double travel,
  ) {
    final eased = Curves.easeInOutCubic.transform(t);
    final fade = Curves.easeOut.transform(t);
    final dx = layer.from.dx * (1 - eased) * travel * size.width;
    final dy = layer.from.dy * (1 - eased) * travel * size.height;
    final dst = Rect.fromLTWH(dx, dy, size.width, size.height);
    final src = Rect.fromLTWH(
      layer.src.left * texture.width,
      layer.src.top * texture.height,
      layer.src.width * texture.width,
      layer.src.height * texture.height,
    );

    canvas.saveLayer(
      Offset.zero & size,
      Paint()..color = Color.fromRGBO(255, 255, 255, fade),
    );
    canvas.drawImageRect(
      texture,
      src,
      dst,
      Paint()..filterQuality = FilterQuality.high,
    );
    canvas.drawRect(
      dst,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = RadialGradient(
          center: layer.maskCenter,
          radius: layer.maskRadius,
          colors: const [
            Color(0xFFFFFFFF),
            Color(0xF2FFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(dst),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CloudAtmospherePainter oldDelegate) =>
      oldDelegate.image != image ||
      oldDelegate.progress != progress ||
      oldDelegate.reduceMotion != reduceMotion;
}

final class _CloudLayer {
  const _CloudLayer({
    required this.delay,
    required this.src,
    required this.from,
    required this.maskCenter,
    required this.maskRadius,
  });

  final double delay;
  final Rect src;
  final Offset from;
  final Alignment maskCenter;
  final double maskRadius;

  double localT(double progress) {
    if (progress <= delay) return 0;
    return ((progress - delay) / (1 - delay)).clamp(0.0, 1.0);
  }
}
