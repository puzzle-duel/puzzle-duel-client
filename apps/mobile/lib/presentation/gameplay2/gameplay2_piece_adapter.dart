import 'package:puzzle_duel_rules/core001_v4.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Maps authoritative [V4Piece] descriptors to legacy [Piece] for [PieceGlyph].
///
/// Wild stones use a circle base glyph; special identity is overlaid via
/// [SpecialStoneMark] in the board/tray chrome.
Piece legacyPieceForV4Glyph(V4Piece piece) {
  final shape = switch (piece.kind) {
    V4PieceKind.wild => Shape.circle,
    V4PieceKind.normal => _legacyShape(piece.requireShape),
    V4PieceKind.bomb => _legacyShape(piece.requireShape),
    V4PieceKind.lightning => _legacyShape(piece.requireShape),
    V4PieceKind.multiplier => _legacyShape(piece.requireShape),
  };
  return Piece(shape: shape, direction: _legacyDirection(piece.direction));
}

Shape _legacyShape(V4Shape shape) => switch (shape) {
  V4Shape.circle => Shape.circle,
  V4Shape.diamond => Shape.diamond,
  V4Shape.triangle => Shape.triangle,
};

Direction _legacyDirection(V4Direction direction) => switch (direction) {
  V4Direction.up => Direction.up,
  V4Direction.right => Direction.right,
  V4Direction.down => Direction.down,
  V4Direction.left => Direction.left,
};
