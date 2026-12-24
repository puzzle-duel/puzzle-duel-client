import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_cloud_flow.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/premium/premium_piece_renderer.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Cold-start handoff. Completes the fusion, then holds the formed logo until
/// the minimum display window. Early startup readiness never shortens splash.
final class CelestialFusionSplashGate {
  CelestialFusionSplashGate._();

  static final CelestialFusionSplashGate instance =
      CelestialFusionSplashGate._();

  Completer<void>? _ready;
  DateTime? _shownAt;

  void attach() {
    _shownAt ??= DateTime.now();
    _ready ??= Completer<void>();
  }

  void markSettled() {
    final ready = _ready;
    if (ready != null && !ready.isCompleted) ready.complete();
  }

  Future<void> finishForHandoff() async {
    attach();
    final ready = _ready;
    if (ready != null) await ready.future;
    final shownAt = _shownAt ?? DateTime.now();
    final remaining =
        CelestialFusionSplash.minimumDisplay -
        DateTime.now().difference(shownAt);
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }
  }

  @visibleForTesting
  DateTime? get shownAt => _shownAt;

  void restart() {
    _ready = null;
    _shownAt = null;
  }

  @visibleForTesting
  void reset() => restart();
}

/// Premium ~1100 ms fusion, then a 400 ms completed-logo hold.
/// Total minimum display is 1500 ms. Network delay never extends this window.
/// Reduced Motion paints a static brand frame for the same minimum window.
final class CelestialFusionSplash extends StatefulWidget {
  const CelestialFusionSplash({
    super.key,
    this.reduceMotion,
    this.holdCompleted = false,
  });

  final bool? reduceMotion;
  final bool holdCompleted;

  static const Duration targetDuration = Duration(milliseconds: 1100);
  static const Duration logoHold = Duration(milliseconds: 400);
  static const Duration minimumDisplay = Duration(milliseconds: 1500);

  @override
  State<CelestialFusionSplash> createState() => _CelestialFusionSplashState();
}

final class _CelestialFusionSplashState extends State<CelestialFusionSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  var _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: CelestialFusionSplash.targetDuration,
    );
    CelestialFusionSplashGate.instance.attach();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(
        precacheImage(const AssetImage(ArcadeBackdrop.cloudAssetPath), context),
      );
      for (final asset in celestialCloudMassAssets) {
        unawaited(precacheImage(AssetImage(asset), context));
      }
      unawaited(CelestialCloudTextures.instance.ensureLoaded());
    });
    if (widget.holdCompleted) {
      _controller.value = 1;
      CelestialFusionSplashGate.instance.markSettled();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _reduceMotion =
          widget.reduceMotion ??
          (MediaQuery.disableAnimationsOf(context) ||
              WidgetsBinding
                  .instance
                  .platformDispatcher
                  .accessibilityFeatures
                  .reduceMotion);
      if (_reduceMotion) {
        _controller.value = 1;
        CelestialFusionSplashGate.instance.markSettled();
        setState(() {});
        return;
      }
      unawaited(
        _controller.forward().whenComplete(
          CelestialFusionSplashGate.instance.markSettled,
        ),
      );
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      key: const Key('celestial-fusion-splash'),
      color: GameTokens.bgDeep,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _reduceMotion ? 1.0 : _controller.value;
          return CustomPaint(
            painter: _CelestialFusionPainter(
              progress: t,
              reduceMotion: _reduceMotion,
            ),
            child: _SplashForeground(progress: t, reduceMotion: _reduceMotion),
          );
        },
      ),
    );
  }
}

final class _SplashForeground extends StatelessWidget {
  const _SplashForeground({required this.progress, required this.reduceMotion});

  final double progress;
  final bool reduceMotion;

  @override
  Widget build(BuildContext context) {
    final appear = _interval(progress, 0, 250 / 1100);
    final fuse = _interval(progress, 250 / 1100, 650 / 1100);
    final logoIn = _interval(progress, 650 / 1100, 850 / 1100);
    final sweep = _interval(progress, 850 / 1100, 1);
    final pieceOpacity = reduceMotion ? 0.0 : (appear * (1 - logoIn));
    final logoOpacity = reduceMotion ? 1.0 : logoIn;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (pieceOpacity > 0) ...[
          _flyingPiece(
            progress: fuse,
            appear: appear,
            from: const Alignment(-1.15, 0.55),
            shape: Shape.circle,
            direction: Direction.up,
          ),
          _flyingPiece(
            progress: fuse,
            appear: appear,
            from: const Alignment(0, -1.2),
            shape: Shape.diamond,
            direction: Direction.right,
          ),
          _flyingPiece(
            progress: fuse,
            appear: appear,
            from: const Alignment(1.15, 0.55),
            shape: Shape.triangle,
            direction: Direction.left,
          ),
        ],
        if (reduceMotion)
          const Align(
            alignment: Alignment(0, 0.42),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ProtoPremiumPiece(
                  shape: Shape.circle,
                  direction: Direction.up,
                  size: 36,
                ),
                SizedBox(width: 10),
                ProtoPremiumPiece(
                  shape: Shape.diamond,
                  direction: Direction.right,
                  size: 36,
                ),
                SizedBox(width: 10),
                ProtoPremiumPiece(
                  shape: Shape.triangle,
                  direction: Direction.left,
                  size: 36,
                ),
              ],
            ),
          ),
        Center(
          child: Opacity(
            opacity: logoOpacity,
            child: _LogoSweep(sweep: reduceMotion ? 0 : sweep),
          ),
        ),
      ],
    );
  }

  Widget _flyingPiece({
    required double progress,
    required double appear,
    required Alignment from,
    required Shape shape,
    required Direction direction,
  }) {
    final alignment = Alignment.lerp(from, Alignment.center, progress)!;
    return Align(
      alignment: alignment,
      child: Opacity(
        opacity: appear,
        child: ProtoPremiumPiece(shape: shape, direction: direction, size: 72),
      ),
    );
  }
}

final class _LogoSweep extends StatelessWidget {
  const _LogoSweep({required this.sweep});

  final double sweep;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      height: 220,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/branding/share_logo_transparent.png',
            key: const Key('celestial-fusion-logo'),
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
          if (sweep > 0 && sweep < 1)
            IgnorePointer(
              child: ShaderMask(
                blendMode: BlendMode.srcATop,
                shaderCallback: (rect) {
                  final x = ui.lerpDouble(-0.4, 1.4, sweep)!;
                  return LinearGradient(
                    begin: Alignment(x - 0.25, -1),
                    end: Alignment(x + 0.25, 1),
                    colors: const [
                      Color(0x00FFFFFF),
                      Color(0x66FFF4C8),
                      Color(0x00FFFFFF),
                    ],
                  ).createShader(rect);
                },
                child: Image.asset(
                  'assets/branding/share_logo_transparent.png',
                  fit: BoxFit.contain,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

final class _CelestialFusionPainter extends CustomPainter {
  const _CelestialFusionPainter({
    required this.progress,
    required this.reduceMotion,
  });

  final double progress;
  final bool reduceMotion;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bg = Paint()
      ..shader = const RadialGradient(
        center: Alignment(0, -0.1),
        radius: 1.05,
        colors: [Color(0xFF15203A), GameTokens.bgDeep],
      ).createShader(rect);
    canvas.drawRect(rect, bg);

    final ringT = reduceMotion
        ? 0.0
        : _interval(progress, 650 / 1100, 850 / 1100);
    if (ringT <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = 28 + 54 * Curves.easeOut.transform(ringT);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = Color.fromRGBO(255, 214, 140, 0.15 + 0.55 * (1 - ringT * 0.35));
    canvas.drawCircle(center, radius, ring);
    canvas.drawCircle(
      center,
      radius * 0.72,
      ring..color = Color.fromRGBO(120, 210, 255, 0.18 + 0.25 * ringT),
    );
  }

  @override
  bool shouldRepaint(covariant _CelestialFusionPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.reduceMotion != reduceMotion;
}

double _interval(double t, double start, double end) {
  if (t <= start) return 0;
  if (t >= end) return 1;
  return (t - start) / (end - start);
}
