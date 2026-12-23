import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_fusion_splash.dart';
import 'package:puzzle_duel_mobile/presentation/startup/home_presentation_gate.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Reference atmosphere. The handoff itself uses the four cloud masses below.
const String midnightVioletCloudscapeAsset =
    'assets/branding/midnight_violet_cloudscape.png';

const String cloudUpperLeftAsset = 'assets/branding/cloud_upper_left.png';
const String cloudUpperRightAsset = 'assets/branding/cloud_upper_right.png';
const String cloudLowerLeftAsset = 'assets/branding/cloud_lower_left.png';
const String cloudLowerRightAsset = 'assets/branding/cloud_lower_right.png';

const List<String> celestialCloudMassAssets = <String>[
  cloudUpperLeftAsset,
  cloudUpperRightAsset,
  cloudLowerLeftAsset,
  cloudLowerRightAsset,
];

/// Four decoded cloud masses kept alive for the whole close/hold/open handoff.
final class CelestialCloudTextures {
  CelestialCloudTextures._();

  static final CelestialCloudTextures instance = CelestialCloudTextures._();

  ui.Image? upperLeft;
  ui.Image? upperRight;
  ui.Image? lowerLeft;
  ui.Image? lowerRight;
  Future<bool>? _load;

  bool get ready =>
      upperLeft != null &&
      upperRight != null &&
      lowerLeft != null &&
      lowerRight != null;

  Future<bool> ensureLoaded() {
    return _load ??= _decodeAll();
  }

  Future<bool> _decodeAll() async {
    try {
      final images = await Future.wait(celestialCloudMassAssets.map(_decode));
      if (images.any((image) => image == null)) {
        for (final image in images) {
          image?.dispose();
        }
        return false;
      }
      upperLeft = images[0];
      upperRight = images[1];
      lowerLeft = images[2];
      lowerRight = images[3];
      return true;
    } on Object {
      return false;
    }
  }

  Future<ui.Image?> _decode(String asset) async {
    final data = await rootBundle.load(asset);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
    );
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  void release() {
    upperLeft?.dispose();
    upperRight?.dispose();
    lowerLeft?.dispose();
    lowerRight?.dispose();
    upperLeft = null;
    upperRight = null;
    lowerLeft = null;
    lowerRight = null;
    _load = null;
  }

  void restart() => release();

  @visibleForTesting
  void reset() => restart();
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (revealed && !cloudsVisible) {
        CelestialCloudTextures.instance.release();
      }
    });
  }

  void restart() {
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

  @visibleForTesting
  void reset() => restart();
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
    unawaited(CelestialCloudTextures.instance.ensureLoaded());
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

/// Four-mass cloud handoff. Close and open share one progress value.
final class CelestialCloudFlow extends StatefulWidget {
  const CelestialCloudFlow({
    super.key,
    required this.closing,
    required this.reduceMotion,
    this.onCovered,
    this.onRevealed,
    this.progress,
    this.playbackScale = 1,
  });

  final bool closing;
  final bool reduceMotion;
  final VoidCallback? onCovered;
  final VoidCallback? onRevealed;

  /// When set, the production painter is frozen at this progress for preview.
  final double? progress;

  /// Preview-only slow motion. Production always uses 1.
  final double playbackScale;

  static const Duration travel = Duration(milliseconds: 800);
  static const Duration reducedTravel = Duration(milliseconds: 220);

  @override
  State<CelestialCloudFlow> createState() => _CelestialCloudFlowState();
}

final class _CelestialCloudFlowState extends State<CelestialCloudFlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  var _ready = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _scaled(
        widget.reduceMotion
            ? CelestialCloudFlow.reducedTravel
            : CelestialCloudFlow.travel,
      ),
    );
    _controller.addStatusListener(_onStatus);
    _ready = CelestialCloudTextures.instance.ready;
    if (widget.progress == null) {
      unawaited(_prepareAndClose());
    } else {
      unawaited(_prepareOnly());
    }
  }

  Duration _scaled(Duration duration) {
    final scale = widget.playbackScale <= 0 ? 1.0 : widget.playbackScale;
    return Duration(milliseconds: (duration.inMilliseconds * scale).round());
  }

  Future<void> _prepareOnly() async {
    final ready = await CelestialCloudTextures.instance.ensureLoaded();
    if (!mounted) return;
    setState(() => _ready = ready);
  }

  Future<void> _prepareAndClose() async {
    final ready = await CelestialCloudTextures.instance.ensureLoaded();
    if (!mounted) return;
    setState(() => _ready = ready);
    if (!ready) return;
    if (widget.closing && _controller.value == 0) {
      await _controller.forward();
    }
  }

  @override
  void didUpdateWidget(covariant CelestialCloudFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.progress != null) return;
    if (oldWidget.closing && !widget.closing && _ready) {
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
    final frozen = widget.progress;
    return IgnorePointer(
      child: RepaintBoundary(
        child: frozen == null
            ? AnimatedBuilder(
                animation: _controller,
                builder: (context, _) => _paint(_controller.value),
              )
            : _paint(frozen),
      ),
    );
  }

  Widget _paint(double progress) {
    final textures = CelestialCloudTextures.instance;
    return CustomPaint(
      key: const Key('celestial-cloud-flow'),
      painter: CelestialCloudPainter(
        upperLeft: textures.upperLeft,
        upperRight: textures.upperRight,
        lowerLeft: textures.lowerLeft,
        lowerRight: textures.lowerRight,
        progress: progress,
        reduceMotion: widget.reduceMotion,
      ),
      child: const SizedBox.expand(),
    );
  }
}

/// Progress 0 is fully open, 1 is fully covered. Reverse retraces the path.
final class CelestialCloudPainter extends CustomPainter {
  const CelestialCloudPainter({
    required this.upperLeft,
    required this.upperRight,
    required this.lowerLeft,
    required this.lowerRight,
    required this.progress,
    required this.reduceMotion,
  });

  final ui.Image? upperLeft;
  final ui.Image? upperRight;
  final ui.Image? lowerLeft;
  final ui.Image? lowerRight;
  final double progress;
  final bool reduceMotion;

  static const layers = <CelestialCloudLayer>[
    CelestialCloudLayer(
      delay: 0.00,
      rest: Offset(0.16, -0.02),
      start: Offset(-0.71, -0.27),
      width: 2.50,
      scaleFrom: 0.96,
    ),
    CelestialCloudLayer(
      delay: 0.05,
      rest: Offset(0.90, -0.04),
      start: Offset(0.73, -0.20),
      width: 2.70,
      scaleFrom: 0.97,
    ),
    CelestialCloudLayer(
      delay: 0.0875,
      rest: Offset(0.14, 0.76),
      start: Offset(-0.67, 0.47),
      width: 2.35,
      scaleFrom: 0.95,
    ),
    CelestialCloudLayer(
      delay: 0.125,
      rest: Offset(0.98, 0.92),
      start: Offset(0.71, 0.23),
      width: 2.75,
      scaleFrom: 0.96,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0 || size.isEmpty) return;
    final images = <ui.Image?>[upperLeft, upperRight, lowerLeft, lowerRight];
    if (images.any((image) => image == null)) return;

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final travel = reduceMotion ? 0.42 : 1.0;
    for (var i = 0; i < layers.length; i++) {
      final layer = layers[i];
      final t = layer.localT(progress);
      if (t <= 0) continue;
      _paintMass(canvas, size, images[i]!, layer, t, travel);
    }
    canvas.restore();
  }

  void _paintMass(
    Canvas canvas,
    Size size,
    ui.Image image,
    CelestialCloudLayer layer,
    double t,
    double travel,
  ) {
    final eased = Curves.easeInOutSine.transform(t);
    // Fade only supports the entrance and exit. Cover itself is the overlap.
    final opacity = t < 0.16 ? Curves.easeOut.transform(t / 0.16) : 1.0;
    final scale = ui.lerpDouble(layer.scaleFrom, 1, eased)!;
    final cx =
        (layer.rest.dx + layer.start.dx * (1 - eased) * travel) * size.width;
    final cy =
        (layer.rest.dy + layer.start.dy * (1 - eased) * travel) * size.height;
    final drawWidth = size.width * layer.width * scale;
    final drawHeight = drawWidth * image.height / image.width;
    final dst = Rect.fromCenter(
      center: Offset(cx, cy),
      width: drawWidth,
      height: drawHeight,
    );
    final src = Rect.fromLTWH(
      0,
      0,
      image.width.toDouble(),
      image.height.toDouble(),
    );
    canvas.drawImageRect(
      image,
      src,
      dst,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..color = Color.fromRGBO(255, 255, 255, opacity),
    );
  }

  @override
  bool shouldRepaint(covariant CelestialCloudPainter oldDelegate) =>
      oldDelegate.upperLeft != upperLeft ||
      oldDelegate.upperRight != upperRight ||
      oldDelegate.lowerLeft != lowerLeft ||
      oldDelegate.lowerRight != lowerRight ||
      oldDelegate.progress != progress ||
      oldDelegate.reduceMotion != reduceMotion;
}

final class CelestialCloudLayer {
  const CelestialCloudLayer({
    required this.delay,
    required this.rest,
    required this.start,
    required this.width,
    required this.scaleFrom,
  });

  final double delay;
  final Offset rest;
  final Offset start;
  final double width;
  final double scaleFrom;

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
