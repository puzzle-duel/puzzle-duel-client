import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_fusion_splash.dart';
import 'package:puzzle_duel_mobile/presentation/startup/home_presentation_gate.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Canonical Splash → Home transition texture. Do not reuse the static
/// ArcadeBackdrop WebP for this handoff.
const String midnightVioletCloudscapeAsset =
    'assets/branding/midnight_violet_cloudscape.png';

/// One decoded cloudscape for the whole cold-start handoff.
final class CelestialCloudTexture {
  CelestialCloudTexture._();

  static final CelestialCloudTexture instance = CelestialCloudTexture._();

  ui.Image? image;
  Future<ui.Image?>? _load;

  Future<ui.Image?> ensureLoaded() {
    return _load ??= _decode();
  }

  Future<ui.Image?> _decode() async {
    try {
      final data = await rootBundle.load(midnightVioletCloudscapeAsset);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      image = frame.image;
      return image;
    } on Object {
      return null;
    }
  }

  @visibleForTesting
  void reset() {
    image?.dispose();
    image = null;
    _load = null;
  }
}

/// Persistent cold-start host. One MaterialApp, one overlay, one controller.
final class CelestialStartupController extends ChangeNotifier {
  CelestialStartupController._();

  static final CelestialStartupController instance =
      CelestialStartupController._();

  Widget? home;
  Widget? error;
  var reduceMotion = false;
  var cloudsVisible = false;
  var closing = false;
  var covered = false;
  var revealed = false;

  Completer<void>? _closed;
  Completer<void>? _opened;

  Future<void> closeClouds({required bool reduceMotion}) async {
    this.reduceMotion = reduceMotion;
    cloudsVisible = true;
    closing = true;
    covered = false;
    revealed = false;
    _closed = Completer<void>();
    notifyListeners();
    try {
      await _closed!.future.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      markCovered();
    }
  }

  void mountHome(Widget child) {
    home = child;
    error = null;
    notifyListeners();
  }

  void showError(Widget child) {
    error = child;
    home = null;
    cloudsVisible = false;
    notifyListeners();
  }

  Future<void> openClouds() async {
    if (!cloudsVisible || revealed) return;
    closing = false;
    _opened = Completer<void>();
    notifyListeners();
    try {
      await _opened!.future.timeout(const Duration(seconds: 3));
    } on TimeoutException {
      markRevealed();
    }
  }

  void markCovered() {
    covered = true;
    final closed = _closed;
    if (closed != null && !closed.isCompleted) closed.complete();
    notifyListeners();
  }

  void markRevealed() {
    revealed = true;
    cloudsVisible = false;
    final opened = _opened;
    if (opened != null && !opened.isCompleted) opened.complete();
    notifyListeners();
  }

  @visibleForTesting
  void reset() {
    home = null;
    error = null;
    reduceMotion = false;
    cloudsVisible = false;
    closing = false;
    covered = false;
    revealed = false;
    _closed = null;
    _opened = null;
  }
}

/// Single persistent startup surface used from the first Flutter frame.
final class CelestialStartupHost extends StatefulWidget {
  const CelestialStartupHost({super.key});

  @override
  State<CelestialStartupHost> createState() => _CelestialStartupHostState();
}

final class _CelestialStartupHostState extends State<CelestialStartupHost> {
  @override
  void initState() {
    super.initState();
    CelestialStartupController.instance.addListener(_onTick);
    unawaited(CelestialCloudTexture.instance.ensureLoaded());
  }

  @override
  void dispose() {
    CelestialStartupController.instance.removeListener(_onTick);
    super.dispose();
  }

  void _onTick() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final startup = CelestialStartupController.instance;
    final underlay =
        startup.error ?? startup.home ?? const CelestialFusionSplash();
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
            underlay,
            if (startup.cloudsVisible)
              CelestialCloudFlow(
                key: const Key('celestial-cloud-flow-host'),
                closing: startup.closing,
                reduceMotion: startup.reduceMotion,
                onCovered: startup.markCovered,
                onRevealed: startup.markRevealed,
              ),
          ],
        ),
      ),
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
    this.onCovered,
    this.onRevealed,
  });

  final bool closing;
  final bool reduceMotion;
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

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.reduceMotion
          ? CelestialCloudFlow.reducedTravel
          : CelestialCloudFlow.travel,
    );
    _controller.addStatusListener(_onStatus);
    _image = CelestialCloudTexture.instance.image;
    unawaited(_prepareAndClose());
  }

  Future<void> _prepareAndClose() async {
    final image = await CelestialCloudTexture.instance.ensureLoaded();
    if (!mounted) return;
    setState(() => _image = image);
    if (widget.closing && _controller.value == 0) {
      await _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant CelestialCloudFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.closing && !widget.closing) {
      unawaited(_controller.reverse());
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      widget.onCovered?.call();
    } else if (status == AnimationStatus.dismissed && !widget.closing) {
      widget.onRevealed?.call();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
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
      from: Offset(-1.18, -0.62),
      overscan: 1.46,
      parallax: 1.00,
      maskCenter: Alignment(-0.72, -0.58),
      maskRadius: 1.22,
    ),
    _CloudLayer(
      delay: 0.05,
      from: Offset(1.22, -0.44),
      overscan: 1.40,
      parallax: 0.84,
      maskCenter: Alignment(0.74, -0.42),
      maskRadius: 1.18,
    ),
    _CloudLayer(
      delay: 0.10,
      from: Offset(-1.08, 0.74),
      overscan: 1.52,
      parallax: 1.14,
      maskCenter: Alignment(-0.66, 0.70),
      maskRadius: 1.26,
    ),
    _CloudLayer(
      delay: 0.14,
      from: Offset(1.12, 0.66),
      overscan: 1.44,
      parallax: 0.92,
      maskCenter: Alignment(0.70, 0.64),
      maskRadius: 1.20,
    ),
    _CloudLayer(
      delay: 0.20,
      from: Offset(0.18, -1.12),
      overscan: 1.58,
      parallax: 0.70,
      maskCenter: Alignment(0.04, -0.18),
      maskRadius: 1.34,
    ),
    _CloudLayer(
      delay: 0.28,
      from: Offset(-0.12, 1.16),
      overscan: 1.68,
      parallax: 0.62,
      maskCenter: Alignment(-0.02, 0.16),
      maskRadius: 1.42,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final texture = image;
    if (texture == null || progress <= 0 || size.isEmpty) return;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final travel = reduceMotion ? 0.28 : 1.0;
    for (final layer in _layers) {
      final t = layer.localT(progress);
      if (t <= 0) continue;
      _paintLayer(canvas, size, texture, layer, t, travel);
    }
    canvas.restore();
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
    // Motion carries the cover. A short edge fade only prevents a hard pop.
    final fade = t < 0.18 ? Curves.easeOut.transform(t / 0.18) : 1.0;
    final dx =
        layer.from.dx * (1 - eased) * travel * layer.parallax * size.width;
    final dy =
        layer.from.dy * (1 - eased) * travel * layer.parallax * size.height;
    final dst = Rect.fromCenter(
      center: Offset(size.width / 2 + dx, size.height / 2 + dy),
      width: size.width * layer.overscan,
      height: size.height * layer.overscan,
    );
    final src = _coverSrc(texture, dst);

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
            Color(0xF5FFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: const [0.0, 0.62, 1.0],
        ).createShader(dst),
    );
    canvas.restore();
  }

  Rect _coverSrc(ui.Image texture, Rect dst) {
    final imageAspect = texture.width / texture.height;
    final dstAspect = dst.width / dst.height;
    if (imageAspect > dstAspect) {
      final width = texture.height * dstAspect;
      return Rect.fromLTWH(
        (texture.width - width) / 2,
        0,
        width,
        texture.height.toDouble(),
      );
    }
    final height = texture.width / dstAspect;
    return Rect.fromLTWH(
      0,
      (texture.height - height) / 2,
      texture.width.toDouble(),
      height,
    );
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
    required this.from,
    required this.overscan,
    required this.parallax,
    required this.maskCenter,
    required this.maskRadius,
  });

  final double delay;
  final Offset from;
  final double overscan;
  final double parallax;
  final Alignment maskCenter;
  final double maskRadius;

  double localT(double progress) {
    if (progress <= delay) return 0;
    return ((progress - delay) / (1 - delay)).clamp(0.0, 1.0);
  }
}

/// Mount Home behind a fully closed cloud cover, then reverse the same motion.
Future<void> presentHomeBehindClouds(Widget home) async {
  HomePresentationGate.instance.prepare();
  CelestialStartupController.instance.mountHome(home);
  await HomePresentationGate.instance.waitUntilReady();
  final frame = Completer<void>();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!frame.isCompleted) frame.complete();
  });
  WidgetsBinding.instance.scheduleFrame();
  await frame.future;
  await CelestialStartupController.instance.openClouds();
}
