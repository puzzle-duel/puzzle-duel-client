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
  static double rowScale(int index) => 0.9 - 0.11 * index;

  static double heightRatio(int columns, int count) {
    var sum = 0.0;
    for (var i = 0; i < count; i++) {
      sum += rowScale(i);
    }
    return visibleFraction * sum / columns;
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
          return Semantics(
            container: true,
            label: turkish ? 'Sıradaki satırlar' : 'Incoming rows',
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                for (var index = rows.length - 1; index >= 0; index--)
                  _CroppedQueueRow(
                    index: index,
                    pieces: rows[index],
                    cell: width * rowScale(index) / n,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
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
