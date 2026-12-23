import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/startup/home_presentation_gate.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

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

/// Realistic purple cloud cover using the approved celestial cloudscape.
/// Close and open share one curve; open plays it in reverse.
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
    if (!widget.startCovered && widget.closing) {
      unawaited(_controller.forward());
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_precache());
    });
  }

  @override
  void didUpdateWidget(covariant CelestialCloudFlow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.closing && !widget.closing) {
      unawaited(_controller.reverse());
    }
  }

  Future<void> _precache() async {
    if (!mounted) return;
    await precacheImage(
      const AssetImage(ArcadeBackdrop.cloudAssetPath),
      context,
    );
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
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeInOutCubic.transform(_controller.value);
          return KeyedSubtree(
            key: const Key('celestial-cloud-flow'),
            child: _CloudCover(progress: t, reduceMotion: widget.reduceMotion),
          );
        },
      ),
    );
  }
}

final class _CloudCover extends StatelessWidget {
  const _CloudCover({required this.progress, required this.reduceMotion});

  final double progress;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0) return const SizedBox.expand();
    return Opacity(
      opacity: progress.clamp(0.0, 1.0),
      child: Stack(
        fit: StackFit.expand,
        children: [
          _cloudLayer(
            alignment: Alignment(-1.15 + 0.55 * progress, -0.85),
            scale: 1.35,
            dx: reduceMotion ? 0 : -90 * (1 - progress),
            dy: reduceMotion ? 0 : -70 * (1 - progress),
          ),
          _cloudLayer(
            alignment: Alignment(1.2 - 0.6 * progress, -0.55),
            scale: 1.28,
            dx: reduceMotion ? 0 : 110 * (1 - progress),
            dy: reduceMotion ? 0 : -40 * (1 - progress),
          ),
          _cloudLayer(
            alignment: Alignment(-1.05 + 0.4 * progress, 0.95),
            scale: 1.42,
            dx: reduceMotion ? 0 : -80 * (1 - progress),
            dy: reduceMotion ? 0 : 90 * (1 - progress),
          ),
          _cloudLayer(
            alignment: Alignment(1.1 - 0.45 * progress, 0.8),
            scale: 1.3,
            dx: reduceMotion ? 0 : 100 * (1 - progress),
            dy: reduceMotion ? 0 : 70 * (1 - progress),
          ),
          _cloudLayer(
            alignment: Alignment(0, 0.05 * (1 - progress)),
            scale: 1.55 + 0.2 * progress,
            dx: 0,
            dy: reduceMotion ? 0 : 24 * (1 - progress),
          ),
        ],
      ),
    );
  }

  Widget _cloudLayer({
    required Alignment alignment,
    required double scale,
    required double dx,
    required double dy,
  }) {
    return Transform.translate(
      offset: Offset(dx, dy),
      child: Transform.scale(
        scale: scale,
        child: Image.asset(
          ArcadeBackdrop.cloudAssetPath,
          fit: BoxFit.cover,
          alignment: alignment,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          excludeFromSemantics: true,
        ),
      ),
    );
  }
}
