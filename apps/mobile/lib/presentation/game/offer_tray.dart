import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Three-slot offer tray with tactile selection chrome.
final class OfferTray extends StatelessWidget {
  const OfferTray({
    super.key,
    required this.offers,
    required this.selectedIndex,
    required this.enabled,
    required this.onSelect,
    this.selectionLabel,
    this.translucentChrome = false,
    this.guidedIndex,
  });

  /// Versioned tray slots (`OfferLive` / `OfferEmpty` / `OfferSpent`).
  ///
  /// UI treats non-selectable slots (historical v2 null / v3 spent) as empty.
  final List<OfferSlot> offers;
  final int? selectedIndex;
  final bool enabled;
  final ValueChanged<int> onSelect;

  /// When set, a selected slot shows this label under the piece.
  final String? selectionLabel;

  /// Practice and Tournament play pass true and draw no shared outer tray.
  final bool translucentChrome;

  /// Tutorial-only highlight for the piece the player should select.
  final int? guidedIndex;

  @override
  Widget build(BuildContext context) {
    assert(offers.length == 3);
    final slots = Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
      child: Row(
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: _OfferSlot(
                  key: ValueKey('offer-slot-$i'),
                  index: i,
                  piece: offers[i].pieceOrNull,
                  selected: selectedIndex == i,
                  guided: guidedIndex == i && selectedIndex == null,
                  enabled: enabled && offers[i].isSelectable,
                  onSelect: onSelect,
                  selectionLabel: selectionLabel,
                ),
              ),
            ),
        ],
      ),
    );
    return Semantics(
      container: true,
      label: 'Offer tray, three pieces',
      child: translucentChrome
          ? slots
          : DecoratedBox(
              decoration: BoxDecoration(
                color: GameTokens.surface.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(GameTokens.radiusLg),
                border: Border.all(color: GameTokens.border),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: slots,
            ),
    );
  }
}

final class _OfferSlot extends StatelessWidget {
  const _OfferSlot({
    super.key,
    required this.index,
    required this.piece,
    required this.selected,
    required this.guided,
    required this.enabled,
    required this.onSelect,
    required this.selectionLabel,
  });

  final int index;
  final Piece? piece;
  final bool selected;
  final bool guided;
  final bool enabled;
  final ValueChanged<int> onSelect;
  final String? selectionLabel;

  @override
  Widget build(BuildContext context) {
    final label = piece == null
        ? 'Offer slot ${index + 1}, empty'
        : 'Offer slot ${index + 1}, ${PieceGlyph.semanticsLabel(piece!)}'
              '${selected ? ', selected' : ''}';
    final glyph = piece == null
        ? const Text(
            '—',
            style: TextStyle(
              fontSize: 28,
              color: GameTokens.textMuted,
              fontWeight: FontWeight.w600,
            ),
          )
        : PieceGlyph(
            piece: piece!,
            size: selectionLabel == null ? 56 : 48,
            selected: selected,
            muted: !enabled && !selected,
          );
    return Semantics(
      button: true,
      enabled: enabled,
      selected: selected,
      label: label,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOut,
        height: selectionLabel == null ? 100 : 118,
        transform: selected
            ? Matrix4.translationValues(0, -3, 0)
            : Matrix4.identity(),
        decoration: BoxDecoration(
          color: selected
              ? GameTokens.surfaceHigh
              : GameTokens.bgMid.withValues(alpha: 0.7),
          borderRadius: BorderRadius.circular(GameTokens.radiusMd),
          border: Border.all(
            width: selected || guided ? 3 : 1.2,
            color: selected
                ? GameTokens.accent
                : guided
                ? GameTokens.success
                : GameTokens.border,
          ),
          boxShadow: selected || guided
              ? [
                  BoxShadow(
                    color: (selected ? GameTokens.accent : GameTokens.success)
                        .withValues(alpha: 0.4),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: enabled ? () => onSelect(index) : null,
            borderRadius: BorderRadius.circular(GameTokens.radiusMd),
            child: selectionLabel == null
                ? Center(child: glyph)
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      glyph,
                      if (selected)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            selectionLabel!,
                            style: const TextStyle(
                              color: GameTokens.accent,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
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
