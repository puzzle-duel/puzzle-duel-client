import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Transparent hit slot. The light itself is painted once for every cell.
final class DualLineLedSlot extends StatelessWidget {
  const DualLineLedSlot({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

/// Inner core and outer bloom for one legal cell. Clipped to that cell.
void paintDualLineLeds(
  Canvas canvas,
  Size size, {
  required int boardSize,
  required List<Coordinate> cells,
  required Color color,
  required double open,
  required double breath,
}) {
  if (boardSize <= 0 || size.shortestSide <= 0 || open <= 0) return;
  final cell = size.width / boardSize;
  final intensity = open.clamp(0.0, 1.0) * breath.clamp(0.0, 1.0);
  final inner = Color.lerp(color, const Color(0xFFFFFFFF), 0.42)!;
  for (final target in cells) {
    if (target.row < 0 ||
        target.column < 0 ||
        target.row >= boardSize ||
        target.column >= boardSize) {
      continue;
    }
    final rect = Rect.fromLTWH(
      target.column * cell,
      target.row * cell,
      cell,
      cell,
    );
    canvas.save();
    canvas.clipRect(rect);
    final ring = RRect.fromRectAndRadius(
      rect.deflate(cell * 0.11),
      Radius.circular(cell * 0.14),
    );
    canvas.drawRRect(
      ring,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.10
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, cell * 0.045)
        ..color = color.withValues(alpha: 0.30 * intensity),
    );
    canvas.drawRRect(
      ring.deflate(cell * 0.015),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = cell * 0.032
        ..strokeJoin = StrokeJoin.round
        ..color = inner.withValues(alpha: 0.96 * intensity),
    );
    canvas.restore();
  }
}

/// One ticker for every legal-cell lamp. Stroke width and cell size stay fixed.
final class DualLineLedLayer extends StatefulWidget {
  const DualLineLedLayer({
    super.key,
    required this.boardSize,
    required this.cells,
    required this.color,
    required this.reducedMotion,
  });

  final int boardSize;
  final List<Coordinate> cells;
  final Color color;
  final bool reducedMotion;

  @override
  State<DualLineLedLayer> createState() => _DualLineLedLayerState();
}

final class _DualLineLedLayerState extends State<DualLineLedLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;
  var _lastMs = 0;
  var _breathMs = 0.0;
  var _open = 0.0;
  var _wantOpen = false;
  var _colorT = 1.0;
  List<Coordinate> _shown = const [];
  Color _from = const Color(0xFF5CE1E6);
  Color _to = const Color(0xFF5CE1E6);

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: CelestialMotion.ledBreathMs),
    )..repeat();
    _clock.addListener(_onTick);
    _syncTargets(first: true);
  }

  @override
  void didUpdateWidget(covariant DualLineLedLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncTargets(first: false);
  }

  void _syncTargets({required bool first}) {
    final show = widget.cells.isNotEmpty;
    if (show) _shown = widget.cells;
    _wantOpen = show;
    if (widget.color != _to) {
      _from = first ? widget.color : _displayed;
      _to = widget.color;
      _colorT = widget.reducedMotion || first ? 1 : 0;
    }
    if (widget.reducedMotion && show) _open = 1;
  }

  Color get _displayed => Color.lerp(_from, _to, _colorT.clamp(0.0, 1.0))!;

  void _onTick() {
    final elapsed = _clock.lastElapsedDuration?.inMilliseconds ?? 0;
    final dt = _lastMs == 0 ? 16.0 : (elapsed - _lastMs).toDouble();
    _lastMs = elapsed;
    final step = dt.isFinite ? dt.clamp(0.0, 48.0) : 16.0;
    _breathMs += step;
    final openMs = widget.reducedMotion
        ? 70.0
        : CelestialMotion.ledOpenMs.toDouble();
    final colorMs = widget.reducedMotion
        ? 1.0
        : CelestialMotion.ledColorMs.toDouble();
    final openDelta = step / openMs;
    _open = _wantOpen
        ? math.min(1, _open + openDelta)
        : math.max(0, _open - openDelta);
    _colorT = math.min(1, _colorT + step / colorMs);
    if (!_wantOpen && _open == 0 && _shown.isNotEmpty) {
      _shown = const [];
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final breath = widget.reducedMotion
        ? 1.0
        : 0.86 +
              0.14 *
                  (0.5 +
                      0.5 *
                          math.sin(
                            _breathMs /
                                CelestialMotion.ledBreathMs *
                                math.pi *
                                2,
                          ));
    return IgnorePointer(
      child: CustomPaint(
        painter: _DualLineLedPainter(
          boardSize: widget.boardSize,
          cells: _shown,
          color: _displayed,
          open: _open,
          breath: breath,
        ),
        child: const SizedBox.expand(),
      ),
    );
  }
}

final class _DualLineLedPainter extends CustomPainter {
  const _DualLineLedPainter({
    required this.boardSize,
    required this.cells,
    required this.color,
    required this.open,
    required this.breath,
  });

  final int boardSize;
  final List<Coordinate> cells;
  final Color color;
  final double open;
  final double breath;

  @override
  void paint(Canvas canvas, Size size) {
    paintDualLineLeds(
      canvas,
      size,
      boardSize: boardSize,
      cells: cells,
      color: color,
      open: open,
      breath: breath,
    );
  }

  @override
  bool shouldRepaint(covariant _DualLineLedPainter oldDelegate) =>
      oldDelegate.open != open ||
      oldDelegate.breath != breath ||
      oldDelegate.color != color ||
      oldDelegate.boardSize != boardSize ||
      oldDelegate.cells != cells;
}
