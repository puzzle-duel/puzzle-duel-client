import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_flow_queue.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';

/// Queue rows behind the one that is entering. The entering row is not drawn.
final class CelestialQueueFlight extends StatelessWidget {
  const CelestialQueueFlight({
    super.key,
    required this.pose,
    required this.boardSide,
    required this.turkish,
  });

  final CelestialRowEntryPose pose;
  final double boardSide;
  final bool turkish;

  @override
  Widget build(BuildContext context) {
    final before = pose.beforeQueue;
    if (before.isEmpty || before.first.isEmpty) return const SizedBox.shrink();
    final columns = before.first.length;
    final after = pose.afterQueue;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
            boardSide,
            constraints.maxHeight /
                CelestialFlowQueue.heightRatio(columns, before.length),
          );
          final height =
              width * CelestialFlowQueue.heightRatio(columns, before.length);
          return Semantics(
            container: true,
            label: turkish ? 'Sıradaki satırlar' : 'Incoming rows',
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    for (var index = 1; index < before.length; index++)
                      _placedRow(
                        key: ValueKey('celestial-queue-flight-$index'),
                        pieces: before[index],
                        width: width,
                        columns: columns,
                        count: before.length,
                        from: index,
                        to: index - 1,
                        queueT: pose.queue,
                        opacity: queueSlotOpacity(
                          from: index,
                          to: index - 1,
                          queueT: pose.queue,
                        ),
                      ),
                    if (after.isNotEmpty)
                      _placedRow(
                        key: const ValueKey('celestial-queue-flight-new'),
                        pieces: after.last,
                        width: width,
                        columns: columns,
                        count: before.length,
                        from: before.length - 1,
                        to: before.length - 1,
                        queueT: 1,
                        opacity: pose.queue.clamp(0.0, 1.0),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _placedRow({
    required Key key,
    required List<Piece?> pieces,
    required double width,
    required int columns,
    required int count,
    required int from,
    required int to,
    required double queueT,
    required double opacity,
  }) {
    final scale = queueSlotScale(from: from, to: to, queueT: queueT);
    final cell = width * scale / columns;
    final rowHeight = cell * CelestialFlowQueue.visibleFraction;
    final top = _lerp(
      restingQueueTop(
        index: from,
        width: width,
        columns: columns,
        count: count,
      ),
      restingQueueTop(index: to, width: width, columns: columns, count: count),
      queueT.clamp(0.0, 1.0),
    );
    final rowWidth = cell * pieces.length;
    return Positioned(
      key: key,
      left: (width - rowWidth) / 2,
      top: top,
      width: rowWidth,
      height: rowHeight,
      child: Opacity(
        opacity: opacity,
        child: _CroppedPieces(pieces: pieces, cell: cell),
      ),
    );
  }
}

/// The row crossing from the queue plane into board row 0.
final class CelestialEnteringRow extends StatelessWidget {
  const CelestialEnteringRow({
    super.key,
    required this.bus,
    required this.boardSide,
  });

  final CelestialRowEntryBus bus;
  final double boardSide;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: bus,
      builder: (context, _) {
        final pose = bus.pose;
        if (!pose.active || pose.entering.isEmpty) {
          return const SizedBox.shrink();
        }
        return IgnorePointer(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final gridSide = constraints.maxWidth;
              final side = boardSide > 0
                  ? boardSide
                  : gridSide + CelestialMotion.gridPadding * 2;
              final frame = enteringRowFrame(
                z: pose.z,
                y: pose.y,
                gridSide: gridSide,
                boardSide: side,
                columns: pose.entering.length,
              );
              final cell = frame.columns == 0
                  ? 0.0
                  : frame.width / frame.columns;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: frame.left,
                    top: frame.top,
                    width: frame.width,
                    height: frame.height,
                    child: Opacity(
                      opacity: frame.opacity,
                      child: ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topCenter,
                          minHeight: cell,
                          maxHeight: cell,
                          minWidth: frame.width,
                          maxWidth: frame.width,
                          child: Row(
                            children: [
                              for (final piece in pose.entering)
                                SizedBox.square(
                                  dimension: cell,
                                  child: Padding(
                                    padding: EdgeInsets.all(
                                      _lerp(1, 1.5, pose.z),
                                    ),
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: GameTokens.cellEmpty,
                                        border: Border.all(
                                          color: GameTokens.gridLine,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          _lerp(4, 6, pose.z),
                                        ),
                                      ),
                                      child: Align(
                                        alignment: Alignment(
                                          0,
                                          _lerp(-0.35, 0, pose.z),
                                        ),
                                        child: piece == null
                                            ? const SizedBox.shrink()
                                            : PieceGlyph(
                                                piece: piece,
                                                size: cell * frame.pieceScale,
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

final class _CroppedPieces extends StatelessWidget {
  const _CroppedPieces({required this.pieces, required this.cell});

  final List<Piece?> pieces;
  final double cell;

  @override
  Widget build(BuildContext context) {
    final width = cell * pieces.length;
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.topCenter,
        minWidth: width,
        maxWidth: width,
        minHeight: cell,
        maxHeight: cell,
        child: Row(
          children: [
            for (final piece in pieces)
              SizedBox.square(
                dimension: cell,
                child: Padding(
                  padding: const EdgeInsets.all(1),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: GameTokens.cellEmpty,
                      border: Border.all(color: GameTokens.gridLine),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Align(
                      alignment: const Alignment(0, -0.35),
                      child: piece == null
                          ? const SizedBox.shrink()
                          : PieceGlyph(piece: piece, size: cell * 0.64),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

double _lerp(double a, double b, double t) => a + (b - a) * t.clamp(0.0, 1.0);
