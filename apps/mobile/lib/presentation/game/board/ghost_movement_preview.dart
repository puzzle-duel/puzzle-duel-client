import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Approved ghost preview cycle. Presentation only.
const Duration kGhostPreviewCycle = Duration(milliseconds: 2400);

/// Maximum ghost opacity. Transparency is 70%.
const double kGhostPreviewMaxOpacity = 0.30;

/// Tournament hard (5×5) is the only disabled combination in the approved matrix.
bool ghostMovementPreviewEnabled({
  required bool ranked,
  required int boardSize,
}) {
  if (boardSize < 5 || boardSize > 8) return false;
  if (ranked && boardSize == 5) return false;
  return true;
}

/// Legal destinations come only from the authoritative simultaneous shift.
List<MovedPiece> ghostPreviewMoves({
  required List<List<Piece?>> cells,
  required List<Coordinate> blocked,
}) {
  return applyShift(cells, blocked: blocked).moved;
}

/// Decorative duplicate of each engine-approved move. Never receives hits.
final class GhostMovementPreviewLayer extends StatefulWidget {
  const GhostMovementPreviewLayer({
    super.key,
    required this.moves,
    required this.boardSize,
    required this.reducedMotion,
    required this.revision,
  });

  final List<MovedPiece> moves;
  final int boardSize;
  final bool reducedMotion;
  final int revision;

  @override
  State<GhostMovementPreviewLayer> createState() =>
      _GhostMovementPreviewLayerState();
}

final class _GhostMovementPreviewLayerState
    extends State<GhostMovementPreviewLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(vsync: this, duration: kGhostPreviewCycle);
    _syncClock();
  }

  @override
  void didUpdateWidget(covariant GhostMovementPreviewLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.revision != widget.revision ||
        oldWidget.reducedMotion != widget.reducedMotion ||
        !_sameMoves(oldWidget.moves, widget.moves)) {
      _clock.value = 0;
      _syncClock();
    }
  }

  void _syncClock() {
    if (widget.reducedMotion || widget.moves.isEmpty) {
      _clock.stop();
      return;
    }
    if (!_clock.isAnimating) _clock.repeat();
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.moves.isEmpty || widget.boardSize <= 0) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = constraints.biggest.shortestSide;
            final cell = side / widget.boardSize;
            if (widget.reducedMotion) {
              return Stack(
                children: [
                  for (final move in widget.moves)
                    _ghost(
                      move: move,
                      cell: cell,
                      progress: 1,
                      opacity: kGhostPreviewMaxOpacity,
                    ),
                ],
              );
            }
            return AnimatedBuilder(
              animation: _clock,
              builder: (context, _) {
                final sample = ghostPreviewSample(_clock.value);
                if (sample.opacity <= 0) return const SizedBox.shrink();
                return Stack(
                  children: [
                    for (final move in widget.moves)
                      _ghost(
                        move: move,
                        cell: cell,
                        progress: sample.travel,
                        opacity: sample.opacity,
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Widget _ghost({
    required MovedPiece move,
    required double cell,
    required double progress,
    required double opacity,
  }) {
    final left = _lerp(move.from.column, move.to.column, progress) * cell;
    final top = _lerp(move.from.row, move.to.row, progress) * cell;
    final piece = Piece(shape: move.shape, direction: move.direction);
    return Positioned(
      key: ValueKey('ghost-move-${move.sourceIndex}'),
      left: left,
      top: top,
      width: cell,
      height: cell,
      child: Opacity(
        opacity: opacity,
        child: Center(
          child: PieceGlyph(piece: piece, size: cell * 0.9),
        ),
      ),
    );
  }
}

final class GhostPreviewSample {
  const GhostPreviewSample({required this.travel, required this.opacity});

  final double travel;
  final double opacity;
}

/// One shared cycle: appear, travel, hold, fade, then a short rest.
GhostPreviewSample ghostPreviewSample(double t) {
  final u = t.clamp(0.0, 1.0);
  if (u < 0.08) {
    return GhostPreviewSample(
      travel: 0,
      opacity: kGhostPreviewMaxOpacity * _ease(u / 0.08),
    );
  }
  if (u < 0.55) {
    return GhostPreviewSample(
      travel: _ease((u - 0.08) / 0.47),
      opacity: kGhostPreviewMaxOpacity,
    );
  }
  if (u < 0.72) {
    return const GhostPreviewSample(
      travel: 1,
      opacity: kGhostPreviewMaxOpacity,
    );
  }
  if (u < 0.90) {
    return GhostPreviewSample(
      travel: 1,
      opacity: kGhostPreviewMaxOpacity * (1 - _ease((u - 0.72) / 0.18)),
    );
  }
  return const GhostPreviewSample(travel: 1, opacity: 0);
}

double _ease(double t) {
  final u = t.clamp(0.0, 1.0);
  return u * u * (3 - 2 * u);
}

double _lerp(num a, num b, double t) => a + (b - a) * t;

bool _sameMoves(List<MovedPiece> a, List<MovedPiece> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
