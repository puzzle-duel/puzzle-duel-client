import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_escalation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';

/// Score text that pulses when a flight is credited. One controller.
final class HudScoreReadout extends StatefulWidget {
  const HudScoreReadout({
    super.key,
    required this.score,
    required this.pulse,
    required this.style,
    this.textKey,
  });

  final int score;
  final int pulse;
  final TextStyle style;
  final Key? textKey;

  @override
  State<HudScoreReadout> createState() => _HudScoreReadoutState();
}

final class _HudScoreReadoutState extends State<HudScoreReadout>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: CelestialMotion.hudPulseMs),
  );

  @override
  void didUpdateWidget(covariant HudScoreReadout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.pulse != oldWidget.pulse && widget.pulse != 0) {
      _pulse.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final t = _pulse.value;
        final scale = t == 0 ? 1.0 : 1 + 0.08 * math.sin(t * math.pi);
        return Transform.scale(
          scale: scale,
          alignment: Alignment.centerRight,
          child: child,
        );
      },
      child: Text('${widget.score}', key: widget.textKey, style: widget.style),
    );
  }
}

/// Parabolic flights from match centroids to [scoreKey]. Does not take hits.
final class ScoreFlightLayer extends StatefulWidget {
  const ScoreFlightLayer({
    super.key,
    required this.session,
    required this.boardKey,
    required this.scoreKey,
    this.turkish = false,
  });

  final GameSession session;
  final GlobalKey boardKey;
  final GlobalKey scoreKey;
  final bool turkish;

  @override
  State<ScoreFlightLayer> createState() => _ScoreFlightLayerState();
}

final class _ScoreFlightLayerState extends State<ScoreFlightLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;
  final List<_Flight> _flights = [];
  final Set<String> _seen = {};
  var _lastMs = 0;
  var _rebuildQueued = false;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      duration: const Duration(minutes: 1),
    )..repeat();
    _clock.addListener(_onTick);
    widget.session.attachScoreFlightHost();
    widget.session.addListener(_sync);
  }

  @override
  void didUpdateWidget(covariant ScoreFlightLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.session != widget.session) {
      oldWidget.session.removeListener(_sync);
      oldWidget.session.detachScoreFlightHost();
      widget.session.attachScoreFlightHost();
      widget.session.addListener(_sync);
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    widget.session.removeListener(_sync);
    widget.session.detachScoreFlightHost();
    super.dispose();
  }

  bool get _reduced {
    final media = MediaQuery.maybeOf(context);
    return (media?.disableAnimations ?? false) ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .reduceMotion;
  }

  void _sync() {
    final epoch = widget.session.view.scoreEpoch;
    _flights.removeWhere((flight) => flight.launch.epoch != epoch);
    for (final launch in widget.session.view.scoreFlights) {
      if (launch.epoch != epoch || !_seen.add('${launch.epoch}:${launch.id}')) {
        continue;
      }
      _flights.add(_Flight(launch));
    }
    _rebuildAfterSession();
  }

  /// Session notifies from board `didUpdateWidget`. Rebuilding this sibling
  /// during that build is illegal; the flight list is already updated, so
  /// the paint waits until the frame ends. Score values are unchanged.
  void _rebuildAfterSession() {
    if (!mounted) return;
    final phase = WidgetsBinding.instance.schedulerPhase;
    final duringBuild =
        phase == SchedulerPhase.persistentCallbacks ||
        phase == SchedulerPhase.midFrameMicrotasks;
    if (!duringBuild) {
      setState(() {});
      return;
    }
    if (_rebuildQueued) return;
    _rebuildQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _rebuildQueued = false;
      if (mounted) setState(() {});
    });
  }

  void _onTick() {
    final elapsed = _clock.lastElapsedDuration?.inMilliseconds ?? 0;
    final dt = _lastMs == 0 ? 16.0 : (elapsed - _lastMs).toDouble();
    _lastMs = elapsed;
    final step = dt.isFinite ? dt.clamp(0.0, 48.0) : 16.0;
    final reduced = _reduced;
    final hold = reduced
        ? CelestialMotion.reducedScoreHoldMs
        : CelestialMotion.scoreHoldMs;
    final fly = reduced
        ? CelestialMotion.reducedScoreFlightMs
        : CelestialMotion.scoreFlightMs;
    final done = <_Flight>[];
    for (final flight in _flights) {
      flight.elapsedMs += step;
      final end = flight.launch.spawnDelayMs + hold + fly;
      if (!flight.credited && flight.elapsedMs >= end) {
        flight.credited = true;
        widget.session.creditScoreFlight(flight.launch.id, flight.launch.epoch);
        done.add(flight);
      }
    }
    _flights.removeWhere(done.contains);
    if (mounted && _flights.isNotEmpty) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, _) {
          final overlay = context.findRenderObject();
          if (overlay is! RenderBox || !overlay.hasSize) {
            return const SizedBox.expand();
          }
          final reduced = _reduced;
          final hold =
              (reduced
                      ? CelestialMotion.reducedScoreHoldMs
                      : CelestialMotion.scoreHoldMs)
                  .toDouble();
          final fly =
              (reduced
                      ? CelestialMotion.reducedScoreFlightMs
                      : CelestialMotion.scoreFlightMs)
                  .toDouble();
          return Stack(
            clipBehavior: Clip.none,
            children: [
              for (final flight in _flights)
                _paintFlight(overlay, flight, hold, fly),
            ],
          );
        },
      ),
    );
  }

  Widget _paintFlight(
    RenderBox overlay,
    _Flight flight,
    double hold,
    double fly,
  ) {
    final launch = flight.launch;
    final local = flight.elapsedMs - launch.spawnDelayMs;
    if (local < 0) return const SizedBox.shrink();
    final anchors = _anchors(overlay, launch);
    if (anchors == null) return const SizedBox.shrink();
    final travel = local <= hold ? 0.0 : ((local - hold) / fly).clamp(0.0, 1.0);
    final at = parabolicFlight(
      start: anchors.start,
      end: anchors.end,
      t: travel,
    );
    final scale = scoreFlightScale(t: travel, multiplier: launch.multiplier);
    final tier = ComboEscalationProfile.of(launch.multiplier);
    final label = launch.multiplier <= 1
        ? '1× NORMAL'
        : '${launch.multiplier}× ${widget.turkish ? comboCopyTr(launch.multiplier) : comboCopyEn(launch.multiplier)}'
              .replaceAll('!', '');
    return Positioned(
      left: at.dx,
      top: at.dy,
      child: FractionalTranslation(
        translation: const Offset(-0.5, -0.5),
        child: Transform.scale(
          scale: scale,
          child: _FlightChip(
            points: launch.points,
            label: label,
            core: tier.core,
            glow: tier.glow,
            travel: travel,
            start: anchors.start,
            end: anchors.end,
          ),
        ),
      ),
    );
  }

  ({Offset start, Offset end})? _anchors(
    RenderBox overlay,
    ScoreFlightLaunch launch,
  ) {
    final board = widget.boardKey.currentContext?.findRenderObject();
    final score = widget.scoreKey.currentContext?.findRenderObject();
    if (board is! RenderBox || score is! RenderBox) return null;
    if (!board.hasSize || !score.hasSize || launch.boardSize <= 0) return null;
    final gridOrigin = board.localToGlobal(
      const Offset(CelestialMotion.gridPadding, CelestialMotion.gridPadding),
    );
    final gridSide = board.size.width - CelestialMotion.gridPadding * 2;
    final cell = gridSide / launch.boardSize;
    var sx = 0.0;
    var sy = 0.0;
    final cells = launch.cells;
    if (cells.isEmpty) {
      sx = gridSide / 2;
      sy = gridSide / 2;
    } else {
      for (final cellPoint in cells) {
        sx += (cellPoint.column + 0.5) * cell;
        sy += (cellPoint.row + 0.5) * cell;
      }
      sx /= cells.length;
      sy /= cells.length;
    }
    final startGlobal = gridOrigin + Offset(sx, sy);
    final endGlobal = score.localToGlobal(score.size.center(Offset.zero));
    return (
      start: overlay.globalToLocal(startGlobal),
      end: overlay.globalToLocal(endGlobal),
    );
  }
}

final class _Flight {
  _Flight(this.launch);

  final ScoreFlightLaunch launch;
  double elapsedMs = 0;
  bool credited = false;
}

final class _FlightChip extends StatelessWidget {
  const _FlightChip({
    required this.points,
    required this.label,
    required this.core,
    required this.glow,
    required this.travel,
    required this.start,
    required this.end,
  });

  final int points;
  final String label;
  final Color core;
  final Color glow;
  final double travel;
  final Offset start;
  final Offset end;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _TrailPainter(
        start: start,
        end: end,
        travel: travel,
        glow: glow,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '+$points',
            style: TextStyle(
              color: core,
              fontWeight: FontWeight.w900,
              fontSize: 18,
              shadows: [
                Shadow(color: glow.withValues(alpha: 0.9), blurRadius: 8),
              ],
            ),
          ),
          Text(
            label,
            style: TextStyle(
              color: glow,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.4,
            ),
          ),
        ],
      ),
    );
  }
}

final class _TrailPainter extends CustomPainter {
  const _TrailPainter({
    required this.start,
    required this.end,
    required this.travel,
    required this.glow,
  });

  final Offset start;
  final Offset end;
  final double travel;
  final Color glow;

  @override
  void paint(Canvas canvas, Size size) {
    if (travel <= 0) return;
    final origin = Offset(size.width / 2, size.height / 2);
    for (var i = 1; i <= 3; i++) {
      final t = math.max(0.0, travel - i * 0.06);
      final at = parabolicFlight(start: start, end: end, t: t);
      final delta = at - parabolicFlight(start: start, end: end, t: travel);
      canvas.drawCircle(
        origin + delta,
        3.2 - i * 0.6,
        Paint()..color = glow.withValues(alpha: 0.22 / i),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrailPainter oldDelegate) =>
      oldDelegate.travel != travel ||
      oldDelegate.start != start ||
      oldDelegate.end != end;
}
