import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Read-only perspective preview. Each cell stays square; the lower quarter
/// is clipped rather than compressed. Index zero is nearest the board.
final class CelestialFlowQueue extends StatelessWidget {
  const CelestialFlowQueue({
    super.key,
    required this.rows,
    required this.boardSide,
    required this.turkish,
  });

  final List<List<Piece?>> rows;
  final double boardSide;
  final bool turkish;

  static const visibleFraction = 0.75;

  /// Approved prototype curvature. Presentation only; board geometry is unchanged.
  static const curveStrength = 9;

  static double rowScale(int index) => 0.9 - 0.11 * index;

  static double heightRatio(int columns, int count) {
    var sum = 0.0;
    for (var i = 0; i < count; i++) {
      sum += rowScale(i);
    }
    return visibleFraction * sum / columns;
  }

  /// Approved square-root depth curve. [z] is normalized depth, not pixels.
  static double depthCurve(double z) {
    if (z <= 0) return 0;
    if (z >= 1) return 1;
    return math.sqrt(2 * z - z * z);
  }

  /// Blend linear depth toward [depthCurve] at the approved Güç = 9 strength.
  static double curvedDepth(double z) {
    final linear = z.clamp(0.0, 1.0);
    const blend = curveStrength / 10;
    return linear + (depthCurve(linear) - linear) * blend;
  }

  static double rowVisibleHeight(int index, double width, int columns) {
    return width * rowScale(index) / columns * visibleFraction;
  }

  /// Top of a resting row inside the reserved queue slot. Rows stay straight.
  /// Index 0 is nearest the board. Adjacent rows overlap; none is fabricated.
  static double rowTop({
    required int index,
    required double width,
    required int columns,
    required int count,
  }) {
    if (count <= 0 || index < 0 || index >= count) return 0;
    final heights = [
      for (var i = 0; i < count; i++) rowVisibleHeight(i, width, columns),
    ];
    final slot = heights.fold<double>(0, (sum, height) => sum + height);
    final linear = List<double>.filled(count, 0);
    var cursor = 0.0;
    for (var i = count - 1; i >= 0; i--) {
      linear[i] = cursor;
      cursor += heights[i];
    }
    if (count == 1) return linear[0];

    final far = linear[count - 1];
    final near = linear[0];
    final tops = List<double>.filled(count, 0);
    tops[count - 1] = far;
    for (var i = count - 2; i >= 0; i--) {
      final t = (count - 1 - i) / (count - 1);
      var proposed = far + (near - far) * curvedDepth(t);
      final touch = tops[i + 1] + heights[i + 1];
      final overlap = heights[i] * 0.28;
      final maxTop = touch - overlap;
      if (proposed > maxTop) proposed = maxTop;
      tops[i] = proposed;
    }
    final shift = slot - (tops[0] + heights[0]);
    return tops[index] + shift;
  }

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty || rows.first.isEmpty) return const SizedBox.shrink();
    final n = rows.first.length;
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(
            boardSide,
            constraints.maxHeight / heightRatio(n, rows.length),
          );
          final height = width * heightRatio(n, rows.length);
          return Semantics(
            container: true,
            label: turkish ? 'Sıradaki satırlar' : 'Incoming rows',
            child: Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    for (var index = rows.length - 1; index >= 0; index--)
                      _placedQueueRow(
                        index: index,
                        pieces: rows[index],
                        width: width,
                        columns: n,
                        count: rows.length,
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
}

Widget _placedQueueRow({
  required int index,
  required List<Piece?> pieces,
  required double width,
  required int columns,
  required int count,
}) {
  final cell = width * CelestialFlowQueue.rowScale(index) / columns;
  final rowWidth = cell * pieces.length;
  return Positioned(
    left: (width - rowWidth) / 2,
    top: CelestialFlowQueue.rowTop(
      index: index,
      width: width,
      columns: columns,
      count: count,
    ),
    width: rowWidth,
    height: cell * CelestialFlowQueue.visibleFraction,
    child: _CroppedQueueRow(index: index, pieces: pieces, cell: cell),
  );
}

final class _CroppedQueueRow extends StatelessWidget {
  const _CroppedQueueRow({
    required this.index,
    required this.pieces,
    required this.cell,
  });

  final int index;
  final List<Piece?> pieces;
  final double cell;

  @override
  Widget build(BuildContext context) {
    final width = cell * pieces.length;
    return SizedBox(
      key: ValueKey('celestial-queue-$index'),
      width: width,
      height: cell * CelestialFlowQueue.visibleFraction,
      child: ClipRect(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minWidth: width,
          maxWidth: width,
          minHeight: cell,
          maxHeight: cell,
          child: Opacity(
            opacity: 1.0 - 0.14 * index,
            child: Row(
              children: [
                for (var column = 0; column < pieces.length; column++)
                  SizedBox.square(
                    key: ValueKey('celestial-cell-$index-$column'),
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
                          child: pieces[column] == null
                              ? const SizedBox.shrink()
                              : PieceGlyph(
                                  piece: pieces[column]!,
                                  size: cell * 0.64,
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
    );
  }
}
