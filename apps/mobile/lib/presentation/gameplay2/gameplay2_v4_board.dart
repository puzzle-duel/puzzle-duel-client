import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_escalation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_explosion_layer.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_piece_adapter.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_shift_layer.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_studio_session.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/special_stone_mark.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// V4 board grid + three-slot offer tray using production [PieceGlyph] chrome.
final class Gameplay2V4Board extends StatelessWidget {
  const Gameplay2V4Board({
    super.key,
    required this.state,
    required this.selectedOfferIndex,
    required this.enabled,
    required this.onSelectOffer,
    required this.onTapCell,
    this.presentationCells,
    this.explosionFlash,
    this.shiftCue,
    this.comboCue,
    this.comboTurkish = false,
    this.celestialImpact = true,
    this.reducedMotion = false,
  });

  final V4GameState state;

  /// Intermediate authoritative board during resolution (overrides [state.cells]).
  final List<List<V4Piece?>>? presentationCells;
  final int? selectedOfferIndex;
  final bool enabled;
  final ValueChanged<int> onSelectOffer;
  final void Function(int row, int col) onTapCell;
  final Gameplay2ExplosionFlash? explosionFlash;
  final Gameplay2ShiftCue? shiftCue;
  final Gameplay2ComboCue? comboCue;
  final bool comboTurkish;
  final bool celestialImpact;
  final bool reducedMotion;

  @override
  Widget build(BuildContext context) {
    final size = state.boardSize;
    final cells = presentationCells ?? state.cells;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final side = constraints.maxWidth;
              final gap = 4.0;
              final cell = (side - gap * (size + 1)) / size;
              final blocked = {
                for (final c in state.blocked) (c.row, c.column),
              };
              final flashSet = {
                if (explosionFlash != null)
                  for (final f in explosionFlash!.cells) (f.row, f.col),
              };
              final tier = ComboEscalationProfile.of(explosionFlash?.wave ?? 1);
              final shakeDp = !celestialImpact || reducedMotion
                  ? 0.0
                  : tier.shakeDp;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  Gameplay2VisualShake(
                    shakeDp: shakeDp,
                    token: explosionFlash?.identity,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Column(
                        children: [
                          for (var r = 0; r < size; r++)
                            Expanded(
                              child: Row(
                                children: [
                                  for (var c = 0; c < size; c++)
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.all(gap / 2),
                                        child: _V4Cell(
                                          key: ValueKey(
                                            'v4-cell-$r-$c-${cells[r][c]?.kind.wire ?? "e"}',
                                          ),
                                          piece: cells[r][c],
                                          blocked: blocked.contains((r, c)),
                                          enabled: enabled,
                                          flashing: flashSet.contains((r, c)),
                                          reducedMotion: reducedMotion,
                                          onTap: () => onTapCell(r, c),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  if (explosionFlash != null && !reducedMotion)
                    Gameplay2ExplosionLayer(
                      key: ValueKey(explosionFlash!.identity),
                      boardSize: size,
                      cellExtent: cell,
                      gap: gap,
                      padding: 4,
                      flashes: explosionFlash!.cells,
                      wave: explosionFlash!.wave,
                      celestial: celestialImpact,
                    ),
                  if (shiftCue != null &&
                      shiftCue!.moved.isNotEmpty &&
                      !reducedMotion)
                    Gameplay2ShiftLayer(
                      key: ValueKey(shiftCue!.identity),
                      boardSize: size,
                      cellExtent: cell,
                      gap: gap,
                      padding: 4,
                      moved: shiftCue!.moved,
                      identity: shiftCue!.identity,
                    ),
                  if (comboCue != null)
                    Positioned.fill(
                      child: Center(
                        child: Gameplay2ComboOverlay(
                          key: ValueKey(
                            'combo-${comboCue!.generation}-${comboCue!.resolutionId}-${comboCue!.previewIdentity}',
                          ),
                          wave: comboCue!.wave,
                          bonusPoints: comboCue!.bonusPoints,
                          localeTurkish: comboTurkish,
                          celestial: celestialImpact,
                          reducedMotion: reducedMotion,
                          boardWidth: side,
                          generation: comboCue!.generation,
                          resolutionId: comboCue!.resolutionId,
                          previewIdentity: comboCue!.previewIdentity,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 16),
        _Gameplay2OfferTray(
          offers: state.offers,
          selectedIndex: selectedOfferIndex,
          enabled: enabled,
          onSelect: onSelectOffer,
        ),
      ],
    );
  }
}

final class _V4Cell extends StatelessWidget {
  const _V4Cell({
    super.key,
    required this.piece,
    required this.blocked,
    required this.enabled,
    required this.flashing,
    required this.reducedMotion,
    required this.onTap,
  });

  final V4Piece? piece;
  final bool blocked;
  final bool enabled;
  final bool flashing;
  final bool reducedMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selected = enabled && piece == null && !blocked;
    return Semantics(
      button: selected,
      enabled: selected,
      label: blocked
          ? 'Blocked cell'
          : piece == null
          ? 'Empty cell'
          : PieceGlyph.semanticsLabel(legacyPieceForV4Glyph(piece!)),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: selected ? onTap : null,
          borderRadius: BorderRadius.circular(GameTokens.radiusSm),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            decoration: BoxDecoration(
              color: blocked
                  ? GameTokens.cellBlocked
                  : flashing && reducedMotion
                  ? GameTokens.cellFlash
                  : GameTokens.cellEmpty,
              borderRadius: BorderRadius.circular(GameTokens.radiusSm),
              border: Border.all(
                color: selected
                    ? GameTokens.accent.withValues(alpha: 0.7)
                    : GameTokens.gridLine,
                width: selected ? 2 : 1,
              ),
            ),
            child: Center(
              child: piece == null
                  ? null
                  : _V4PieceStack(piece: piece!, size: 40),
            ),
          ),
        ),
      ),
    );
  }
}

final class _V4PieceStack extends StatelessWidget {
  const _V4PieceStack({required this.piece, required this.size});

  final V4Piece piece;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      children: [
        PieceGlyph(piece: legacyPieceForV4Glyph(piece), size: size),
        if (piece.kind != V4PieceKind.normal)
          SpecialStoneMark(kind: piece.kind, size: size, axis: piece.axis),
      ],
    );
  }
}

final class _Gameplay2OfferTray extends StatelessWidget {
  const _Gameplay2OfferTray({
    required this.offers,
    required this.selectedIndex,
    required this.enabled,
    required this.onSelect,
  });

  final List<V4OfferSlot> offers;
  final int? selectedIndex;
  final bool enabled;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GameTokens.surface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(GameTokens.radiusLg),
        border: Border.all(color: GameTokens.border),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
        child: Row(
          children: [
            for (var i = 0; i < 3; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  child: _OfferSlotV4(
                    index: i,
                    slot: offers[i],
                    selected: selectedIndex == i,
                    enabled: enabled && offers[i].isSelectable,
                    onSelect: onSelect,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

final class _OfferSlotV4 extends StatelessWidget {
  const _OfferSlotV4({
    required this.index,
    required this.slot,
    required this.selected,
    required this.enabled,
    required this.onSelect,
  });

  final int index;
  final V4OfferSlot slot;
  final bool selected;
  final bool enabled;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final piece = slot.pieceOrNull;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      height: 96,
      decoration: BoxDecoration(
        color: selected
            ? GameTokens.surfaceHigh
            : GameTokens.bgMid.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(GameTokens.radiusMd),
        border: Border.all(
          width: selected ? 3 : 1.2,
          color: selected ? GameTokens.accent : GameTokens.border,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: enabled ? () => onSelect(index) : null,
          borderRadius: BorderRadius.circular(GameTokens.radiusMd),
          child: Center(
            child: piece == null
                ? const Text(
                    '—',
                    style: TextStyle(
                      fontSize: 28,
                      color: GameTokens.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  )
                : _V4PieceStack(piece: piece, size: 52),
          ),
        ),
      ),
    );
  }
}
