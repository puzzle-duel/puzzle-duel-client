import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';

/// Atmosphere painted from one ticker inside [GameplayAtmosphereScaffold].
///
/// The layer ignores pointers and repaints on its own boundary. Its canvas
/// top is the navigation bar's bottom, so the status bar and Dynamic Island
/// stay outside the effect. It does not wrap the board, the score flight, or
/// the input lock.
final class CelestialComboAtmosphereOverlay extends StatefulWidget {
  const CelestialComboAtmosphereOverlay({
    super.key,
    required this.source,
    required this.readCue,
  });

  final Listenable source;
  final AtmosphereCue? Function() readCue;

  @override
  State<CelestialComboAtmosphereOverlay> createState() =>
      _CelestialComboAtmosphereOverlayState();
}

final class _CelestialComboAtmosphereOverlayState
    extends State<CelestialComboAtmosphereOverlay>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _clock;
  final List<AtmosphereParticleSeed> _pool = buildAtmosphereParticles(
    AtmosphereLedger.seenCap,
    salt: 3,
  );
  AtmosphereCue? _cue;
  var _dismissing = false;
  var _paintProgress = 0.0;
  var _sourceUpdateQueued = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = AnimationController(vsync: this)
      ..addListener(_onTick)
      ..addStatusListener(_onStatus);
    widget.source.addListener(_onSource);
    final initial = widget.readCue();
    if (initial != null) {
      _cue = initial;
      _clock.duration = Duration(milliseconds: initial.durationMs);
      _clock.forward(from: 0);
    }
  }

  @override
  void didUpdateWidget(CelestialComboAtmosphereOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.source, widget.source)) {
      oldWidget.source.removeListener(_onSource);
      widget.source.addListener(_onSource);
      _onSource();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.source.removeListener(_onSource);
    _clock
      ..removeListener(_onTick)
      ..removeStatusListener(_onStatus)
      ..dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_cue == null) return;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _clock.stop();
      case AppLifecycleState.resumed:
        if (_clock.value < 1) _clock.forward();
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _onTick() {
    if (!_dismissing) _paintProgress = _clock.value;
  }

  void _onStatus(AnimationStatus status) {
    if (!mounted || !_dismissing || status != AnimationStatus.completed) {
      return;
    }
    _setStateSafely(() {
      _cue = null;
      _dismissing = false;
    });
  }

  void _setStateSafely(VoidCallback update) {
    if (!mounted) return;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      setState(update);
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(update);
    });
  }

  void _onSource() {
    if (!mounted) return;
    // Reduced-motion resolution can emit all cues while the board is building.
    // AnimationController.forward/value notify AnimatedBuilder synchronously,
    // so defer the entire update, not just the overlay's setState.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      if (_sourceUpdateQueued) return;
      _sourceUpdateQueued = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _sourceUpdateQueued = false;
        if (mounted) _onSource();
      });
      return;
    }
    final next = widget.readCue();
    if (next == null) {
      _beginDismiss();
      return;
    }
    if (!_dismissing && next.serial == _cue?.serial) return;
    _setStateSafely(() {
      _dismissing = false;
      _cue = next;
    });
    if (next.action == AtmosphereAction.reinforce && _clock.isAnimating) {
      final elapsedMs = _paintProgress * _clock.duration!.inMilliseconds;
      final duration = Duration(milliseconds: next.durationMs);
      _clock.duration = duration;
      _paintProgress = (elapsedMs / next.durationMs).clamp(0.0, 0.92);
      _clock.value = _paintProgress;
      if (!_clock.isAnimating) _clock.forward();
      return;
    }
    _clock.duration = Duration(milliseconds: next.durationMs);
    _paintProgress = 0;
    _clock.forward(from: 0);
  }

  void _beginDismiss() {
    if (_cue == null || _dismissing) return;
    _setStateSafely(() => _dismissing = true);
    _clock.duration = const Duration(
      milliseconds: CelestialMotion.atmosphereFadeOutMs,
    );
    _clock.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final cue = _cue;
    final reduced =
        (cue?.reducedMotion ?? false) ||
        MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      key: const Key('celestial-combo-atmosphere'),
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: AnimatedBuilder(
            animation: _clock,
            builder: (context, _) {
              if (cue == null) return const SizedBox.expand();
              final ghost =
                  cue.action == AtmosphereAction.takeover && !_dismissing
                  ? atmosphereGhostOpacity(_clock.value)
                  : 0.0;
              final fade = _dismissing ? 1 - _clock.value : 1.0;
              return CustomPaint(
                key: Key(
                  reduced
                      ? 'celestial-atmosphere-reduced'
                      : 'celestial-atmosphere-${cue.kind.name}',
                ),
                painter: _AtmospherePainter(
                  cue: cue,
                  progress: _dismissing ? _paintProgress : _clock.value,
                  fade: fade,
                  ghost: ghost,
                  reducedMotion: reduced,
                  particles: _pool,
                ),
                child: const SizedBox.expand(),
              );
            },
          ),
        ),
      ),
    );
  }
}

final class _AtmospherePainter extends CustomPainter {
  const _AtmospherePainter({
    required this.cue,
    required this.progress,
    required this.fade,
    required this.ghost,
    required this.reducedMotion,
    required this.particles,
  });

  final AtmosphereCue cue;
  final double progress;
  final double fade;
  final double ghost;
  final bool reducedMotion;
  final List<AtmosphereParticleSeed> particles;

  @override
  void paint(Canvas canvas, Size size) {
    if (fade <= 0.01 || size.isEmpty) return;
    final band = atmosphereBandHeight(size);
    final envelope = atmosphereEnvelope(progress, reducedMotion: reducedMotion);
    final opacity = atmosphereCurrentOpacity(
      envelope: envelope,
      intensity: cue.intensity,
      ghost: ghost,
    );
    if (opacity <= 0.01 && ghost <= 0.01) return;
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, 0, size.width, band + 8));
    final from = cue.fromKind;
    if (from != null && ghost > 0.01) {
      _paintKind(
        canvas,
        size,
        band: band,
        kind: from,
        opacity: ghost * fade,
        progress: 0.7,
        particles: 0,
      );
    }
    _paintKind(
      canvas,
      size,
      band: band,
      kind: cue.kind,
      opacity: opacity * fade,
      progress: progress,
      particles: atmosphereParticleBudget(
        cue.kind,
        reducedMotion: reducedMotion,
        particleScale: cue.particleScale,
      ),
    );
    canvas.restore();
  }

  void _paintKind(
    Canvas canvas,
    Size size, {
    required double band,
    required CelestialAtmosphereKind kind,
    required double opacity,
    required double progress,
    required int particles,
  }) {
    switch (kind) {
      case CelestialAtmosphereKind.none:
        return;
      case CelestialAtmosphereKind.divinePulse:
        _pulse(canvas, size, band, opacity, progress, particles);
      case CelestialAtmosphereKind.celestialLightning:
        _lightning(canvas, size, band, opacity, progress, particles);
      case CelestialAtmosphereKind.divineSiren:
        _siren(canvas, size, band, opacity, progress, particles);
    }
  }

  /// Canvas Y is local to the field under the navigation bar.
  double get _coreY => 0;

  void _pulse(
    Canvas canvas,
    Size size,
    double band,
    double opacity,
    double progress,
    int particleCount,
  ) {
    final origin = Offset(size.width / 2, _coreY);
    final heads = pulseHeads(
      width: size.width,
      t: progress,
      reducedMotion: reducedMotion,
    );
    final source = RadialGradient(
      colors: [
        CelestialSirenPalette.warmWhite.withValues(alpha: opacity),
        CelestialSirenPalette.divineGold.withValues(alpha: opacity * 0.55),
        CelestialSirenPalette.champagne.withValues(alpha: 0),
      ],
      stops: const [0, 0.35, 1],
    );
    canvas.drawCircle(
      origin,
      36 + 18 * (reducedMotion ? 0 : progress),
      Paint()
        ..shader = source.createShader(
          Rect.fromCircle(center: origin, radius: 72),
        ),
    );
    if (!reducedMotion) {
      _trail(canvas, origin, Offset(heads.left, _coreY), opacity);
      _trail(canvas, origin, Offset(heads.right, _coreY), opacity);
      for (final x in [heads.left, heads.right]) {
        canvas.drawCircle(
          Offset(x, _coreY),
          11,
          Paint()
            ..color = CelestialSirenPalette.warmWhite.withValues(
              alpha: opacity * 0.9,
            ),
        );
      }
    }
    _scatter(
      canvas,
      origin,
      band,
      particleCount,
      progress,
      opacity,
      CelestialSirenPalette.divineGold,
    );
  }

  void _trail(Canvas canvas, Offset origin, Offset head, double opacity) {
    final path = Path()..moveTo(origin.dx, origin.dy);
    const steps = 14;
    for (var i = 1; i <= steps; i++) {
      final t = i / steps;
      final x = origin.dx + (head.dx - origin.dx) * t;
      final y = origin.dy + math.sin(t * math.pi * 3) * 6 * (1 - t);
      path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = CelestialSirenPalette.champagne.withValues(
          alpha: opacity * 0.75,
        ),
    );
  }

  void _lightning(
    Canvas canvas,
    Size size,
    double band,
    double opacity,
    double progress,
    int particleCount,
  ) {
    final reveal = reducedMotion
        ? 1.0
        : celestialEase(progress.clamp(0.0, 1.0));
    final channel = [
      for (final point in celestialLightningChannel())
        Offset(point.dx * size.width, point.dy * band),
    ];
    final shown = math.max(2, (channel.length * reveal).ceil());
    final core = channel.take(shown).toList();
    _stroke(
      canvas,
      core,
      _Lightning.violet.withValues(alpha: opacity * 0.55),
      7,
    );
    _stroke(
      canvas,
      core,
      _Lightning.white.withValues(alpha: opacity * 0.9),
      1.7,
    );
    if (!reducedMotion) {
      for (final branch in celestialLightningBranches()) {
        final path = [
          for (final point in branch)
            if (point.dx <= reveal + 0.08)
              Offset(point.dx * size.width, point.dy * band),
        ];
        _stroke(
          canvas,
          path,
          _Lightning.lavender.withValues(alpha: opacity * 0.45),
          4,
        );
        _stroke(
          canvas,
          path,
          _Lightning.white.withValues(alpha: opacity * 0.7),
          1.1,
        );
      }
    } else {
      canvas.drawRect(
        Rect.fromLTWH(0, 0, size.width, 18),
        Paint()..color = _Lightning.lavender.withValues(alpha: opacity * 0.28),
      );
    }
    _scatter(
      canvas,
      Offset(size.width * 0.5, band * 0.18),
      band,
      particleCount,
      progress,
      opacity * 0.7,
      _Lightning.lavender,
    );
  }

  void _stroke(Canvas canvas, List<Offset> points, Color color, double width) {
    if (points.length < 2) return;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }

  void _siren(
    Canvas canvas,
    Size size,
    double band,
    double opacity,
    double progress,
    int particleCount,
  ) {
    final left = sirenUnit(progress, index: 0, reducedMotion: reducedMotion);
    final right = sirenUnit(progress, index: 1, reducedMotion: reducedMotion);
    _beam(
      canvas,
      size,
      band,
      left,
      CelestialSirenPalette.divineGold,
      opacity * 0.55,
    );
    _beam(
      canvas,
      size,
      band,
      right,
      CelestialSirenPalette.crimson,
      opacity * 0.42,
    );
    _lamp(
      canvas,
      Offset(left * size.width, _coreY),
      CelestialSirenPalette.warmWhite,
      CelestialSirenPalette.amber,
      opacity,
    );
    _lamp(
      canvas,
      Offset(right * size.width, _coreY),
      CelestialSirenPalette.warmWhite,
      CelestialSirenPalette.crimson,
      opacity * 0.85,
    );
    final ribbon = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, _coreY, size.width - 16, 8),
      const Radius.circular(4),
    );
    final shift = reducedMotion ? 0.0 : progress;
    canvas.drawRRect(
      ribbon,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment(-1 + shift * 2, 0),
          end: Alignment(shift * 2, 0),
          colors: [
            CelestialSirenPalette.crimson.withValues(alpha: opacity * 0.15),
            CelestialSirenPalette.divineGold.withValues(alpha: opacity * 0.85),
            CelestialSirenPalette.amber.withValues(alpha: opacity * 0.35),
          ],
        ).createShader(ribbon.outerRect),
    );
    _scatter(
      canvas,
      Offset(size.width * 0.5, _coreY),
      band * 0.7,
      particleCount,
      progress,
      opacity * 0.45,
      CelestialSirenPalette.amber,
    );
  }

  void _beam(
    Canvas canvas,
    Size size,
    double band,
    double unit,
    Color color,
    double opacity,
  ) {
    final x = unit * size.width;
    final path = Path()
      ..moveTo(x - 16, _coreY)
      ..lineTo(x + 16, _coreY)
      ..lineTo(x + 64, band)
      ..lineTo(x - 64, band)
      ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: opacity),
            color.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromLTWH(x - 64, _coreY, 128, band)),
    );
  }

  void _lamp(Canvas canvas, Offset at, Color core, Color glow, double opacity) {
    canvas.drawCircle(
      at,
      46,
      Paint()
        ..shader = RadialGradient(
          colors: [
            core.withValues(alpha: opacity),
            glow.withValues(alpha: opacity * 0.45),
            glow.withValues(alpha: 0),
          ],
        ).createShader(Rect.fromCircle(center: at, radius: 46)),
    );
  }

  void _scatter(
    Canvas canvas,
    Offset origin,
    double band,
    int count,
    double progress,
    double opacity,
    Color color,
  ) {
    if (count <= 0 || reducedMotion) return;
    final budget = math.min(count, particles.length);
    for (var i = 0; i < budget; i++) {
      final seed = particles[i];
      final local = ((progress - seed.delay) / (1 - seed.delay)).clamp(
        0.0,
        1.0,
      );
      if (local <= 0) continue;
      final dist = seed.distance * band * 0.55 * local;
      final pos =
          origin +
          Offset(math.cos(seed.angle), math.sin(seed.angle).abs() * 0.65) *
              dist;
      if (pos.dy > band || pos.dx < 0 || pos.dx > origin.dx * 2 + 40) continue;
      canvas.drawCircle(
        pos,
        seed.size,
        Paint()..color = color.withValues(alpha: opacity * (1 - local) * 0.85),
      );
    }
  }

  @override
  bool shouldRepaint(_AtmospherePainter oldDelegate) {
    return oldDelegate.cue.serial != cue.serial ||
        oldDelegate.progress != progress ||
        oldDelegate.fade != fade ||
        oldDelegate.ghost != ghost ||
        oldDelegate.reducedMotion != reducedMotion;
  }
}

abstract final class _Lightning {
  static const violet = Color(0xFF7B4DFF);
  static const lavender = Color(0xFFC9B6FF);
  static const white = Color(0xFFF4F1FF);
}

/// Places [atmosphere] directly under [navigationBar].
///
/// The bar's height comes from layout, so Practice, Tournament, and Studio
/// share one anchor without a screen-pixel offset. Content paints above the
/// effect. A null atmosphere leaves the column unchanged.
final class GameplayAtmosphereScaffold extends StatelessWidget {
  const GameplayAtmosphereScaffold({
    super.key,
    required this.navigationBar,
    required this.child,
    this.atmosphere,
  });

  final Widget navigationBar;
  final Widget? atmosphere;
  final Widget child;

  static const navigationKey = Key('gameplay-atmosphere-navigation');
  static const fieldKey = Key('gameplay-atmosphere-field');

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KeyedSubtree(key: navigationKey, child: navigationBar),
        Expanded(
          child: atmosphere == null
              ? child
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: KeyedSubtree(key: fieldKey, child: atmosphere!),
                    ),
                    Positioned.fill(child: child),
                  ],
                ),
        ),
      ],
    );
  }
}
