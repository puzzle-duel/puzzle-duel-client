import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Read-only preview. Index 0 is the next row, shown closest to the board.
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

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final rowHeight = constraints.maxHeight / rows.length;
          return Semantics(
            container: true,
            label: turkish ? 'Sıradaki satırlar' : 'Incoming rows',
            child: Column(
              children: [
                for (var index = rows.length - 1; index >= 0; index--)
                  SizedBox(
                    key: ValueKey('celestial-queue-$index'),
                    width: boardSide * (1.0 - 0.11 * index),
                    height: rowHeight,
                    child: Opacity(
                      opacity: 1.0 - 0.14 * index,
                      child: Row(
                        children: [
                          for (final piece in rows[index])
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.all(1),
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: GameTokens.cellEmpty,
                                    border: Border.all(
                                      color: GameTokens.gridLine,
                                    ),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Center(
                                    child: piece == null
                                        ? const SizedBox.shrink()
                                        : PieceGlyph(
                                            piece: piece,
                                            size: rowHeight * 0.72,
                                          ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
