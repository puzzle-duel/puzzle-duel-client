import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_piece_adapter.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/special_stone_mark.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// Presentation-only survivor flight from engine [V4MovedPiece] descriptors.
final class Gameplay2ShiftLayer extends StatefulWidget {
  const Gameplay2ShiftLayer({
    super.key,
    required this.boardSize,
    required this.cellExtent,
    required this.gap,
    required this.padding,
    required this.moved,
    required this.identity,
  });

  final int boardSize;
  final double cellExtent;
  final double gap;
  final double padding;
  final List<V4MovedPiece> moved;
  final String identity;

  @override
  State<Gameplay2ShiftLayer> createState() => _Gameplay2ShiftLayerState();
}

final class _Gameplay2ShiftLayerState extends State<Gameplay2ShiftLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
    )..forward();
  }

  @override
  void didUpdateWidget(covariant Gameplay2ShiftLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.identity != widget.identity) {
      _controller
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Offset _cellCenter(int row, int col) {
    final x =
        widget.padding +
        widget.gap +
        col * (widget.cellExtent + widget.gap) +
        widget.cellExtent / 2;
    final y =
        widget.padding +
        widget.gap +
        row * (widget.cellExtent + widget.gap) +
        widget.cellExtent / 2;
    return Offset(x, y);
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.cellExtent * 0.85;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(_controller.value);
        return Stack(
          children: [
            for (final m in widget.moved)
              Builder(
                builder: (context) {
                  final from = _cellCenter(m.from.row, m.from.column);
                  final to = _cellCenter(m.to.row, m.to.column);
                  final pos = Offset.lerp(from, to, t)!;
                  return Positioned(
                    left: pos.dx - size / 2,
                    top: pos.dy - size / 2,
                    width: size,
                    height: size,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieceGlyph(
                          piece: legacyPieceForV4Glyph(m.piece),
                          size: size,
                        ),
                        if (m.piece.kind != V4PieceKind.normal)
                          SpecialStoneMark(
                            kind: m.piece.kind,
                            size: size,
                            axis: m.piece.axis,
                          ),
                      ],
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}
