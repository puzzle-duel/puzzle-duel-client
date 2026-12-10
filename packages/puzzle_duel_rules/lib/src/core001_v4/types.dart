/// CORE-001.v4 value types. Independent from legacy Piece/GameState.
library;

const String kCore001V4 = 'core-001.v4';

enum V4Shape {
  circle('circle'),
  diamond('diamond'),
  triangle('triangle');

  const V4Shape(this.wire);
  final String wire;

  static V4Shape? tryParse(Object? value) {
    for (final s in values) {
      if (s.wire == value) return s;
    }
    return null;
  }

  /// Lexicographic order used by wild tie-break: circle < diamond < triangle.
  int get lexRank => index;
}

enum V4Direction {
  up('up'),
  right('right'),
  down('down'),
  left('left');

  const V4Direction(this.wire);
  final String wire;

  static V4Direction? tryParse(Object? value) {
    for (final d in values) {
      if (d.wire == value) return d;
    }
    return null;
  }

  (int, int) get delta => switch (this) {
    V4Direction.up => (-1, 0),
    V4Direction.right => (0, 1),
    V4Direction.down => (1, 0),
    V4Direction.left => (0, -1),
  };
}

enum V4PieceKind {
  normal('normal'),
  wild('wild'),
  bomb('bomb'),
  lightning('lightning'),
  multiplier('multiplier');

  const V4PieceKind(this.wire);
  final String wire;

  static V4PieceKind? tryParse(Object? value) {
    for (final k in values) {
      if (k.wire == value) return k;
    }
    return null;
  }

  bool get hasActivationEffect =>
      this == V4PieceKind.bomb ||
      this == V4PieceKind.lightning ||
      this == V4PieceKind.multiplier;
}

enum V4Axis {
  horizontal('horizontal'),
  vertical('vertical');

  const V4Axis(this.wire);
  final String wire;

  static V4Axis? tryParse(Object? value) {
    for (final a in values) {
      if (a.wire == value) return a;
    }
    return null;
  }
}

enum V4GameStatus {
  inProgress('in_progress'),
  ended('ended');

  const V4GameStatus(this.wire);
  final String wire;

  static V4GameStatus? tryParse(Object? value) {
    for (final s in values) {
      if (s.wire == value) return s;
    }
    return null;
  }
}

enum V4TerminalReason {
  moveLimitReached('move_limit_reached'),
  noLegalMoves('no_legal_moves');

  const V4TerminalReason(this.wire);
  final String wire;

  static V4TerminalReason? tryParse(Object? value) {
    for (final r in values) {
      if (r.wire == value) return r;
    }
    return null;
  }
}

final class V4Coord {
  const V4Coord(this.row, this.column);
  final int row;
  final int column;

  String get key => '$row,$column';

  List<int> toJson() => [row, column];

  @override
  bool operator ==(Object other) =>
      other is V4Coord && other.row == row && other.column == column;

  @override
  int get hashCode => Object.hash(row, column);

  @override
  String toString() => '[$row,$column]';
}

/// Immutable v4 piece descriptor.
final class V4Piece {
  const V4Piece._({
    required this.kind,
    required this.direction,
    this.shape,
    this.axis,
    this.factor,
  });

  factory V4Piece.normal({
    required V4Shape shape,
    required V4Direction direction,
  }) => V4Piece._(
    kind: V4PieceKind.normal,
    shape: shape,
    direction: direction,
  );

  factory V4Piece.wild({required V4Direction direction}) =>
      V4Piece._(kind: V4PieceKind.wild, direction: direction);

  factory V4Piece.bomb({
    required V4Shape shape,
    required V4Direction direction,
  }) => V4Piece._(kind: V4PieceKind.bomb, shape: shape, direction: direction);

  factory V4Piece.lightning({
    required V4Shape shape,
    required V4Direction direction,
    required V4Axis axis,
  }) => V4Piece._(
    kind: V4PieceKind.lightning,
    shape: shape,
    direction: direction,
    axis: axis,
  );

  factory V4Piece.multiplier({
    required V4Shape shape,
    required V4Direction direction,
  }) => V4Piece._(
    kind: V4PieceKind.multiplier,
    shape: shape,
    direction: direction,
    factor: 2,
  );

  final V4PieceKind kind;
  final V4Shape? shape;
  final V4Direction direction;
  final V4Axis? axis;
  final int? factor;

  bool get isWild => kind == V4PieceKind.wild;

  /// Shape used for normal match equality when not wild.
  V4Shape get requireShape {
    final s = shape;
    if (s == null) {
      throw StateError('wild has no persistent shape');
    }
    return s;
  }

  Map<String, Object?> toJson() {
    final json = <String, Object?>{
      'kind': kind.wire,
      'direction': direction.wire,
    };
    if (shape != null) json['shape'] = shape!.wire;
    if (axis != null) json['axis'] = axis!.wire;
    if (factor != null) json['factor'] = factor;
    return json;
  }

  @override
  bool operator ==(Object other) =>
      other is V4Piece &&
      other.kind == kind &&
      other.shape == shape &&
      other.direction == direction &&
      other.axis == axis &&
      other.factor == factor;

  @override
  int get hashCode => Object.hash(kind, shape, direction, axis, factor);
}

sealed class V4OfferSlot {
  const V4OfferSlot();
  bool get isSelectable;
  V4Piece? get pieceOrNull;
  Map<String, Object?> toJson();
}

final class V4OfferLive extends V4OfferSlot {
  const V4OfferLive(this.piece);
  final V4Piece piece;

  @override
  bool get isSelectable => true;

  @override
  V4Piece? get pieceOrNull => piece;

  @override
  Map<String, Object?> toJson() => {'kind': 'piece', 'piece': piece.toJson()};
}

final class V4OfferSpent extends V4OfferSlot {
  const V4OfferSpent();

  @override
  bool get isSelectable => false;

  @override
  V4Piece? get pieceOrNull => null;

  @override
  Map<String, Object?> toJson() => {'kind': 'spent'};
}

final class V4Move {
  V4Move({required int offerIndex, required this.row, required this.col})
    : offerIndex = _check(offerIndex);

  final int offerIndex;
  final int row;
  final int col;

  static int _check(int i) {
    if (i < 0 || i > 2) {
      throw ArgumentError.value(i, 'offerIndex');
    }
    return i;
  }
}

final class V4GameState {
  V4GameState({
    required this.boardSize,
    required this.baseMoveLimit,
    required this.bonusCap,
    required this.bonusGranted,
    required List<V4Coord> blocked,
    required List<List<V4Piece?>> cells,
    required List<V4OfferSlot> offers,
    required List<V4Piece> futurePieces,
    required this.turnsUsed,
    required this.score,
    required this.status,
    this.terminalReason,
  }) : blocked = List<V4Coord>.unmodifiable(blocked),
       cells = _freeze(cells),
       offers = List<V4OfferSlot>.unmodifiable(offers),
       futurePieces = List<V4Piece>.unmodifiable(futurePieces);

  final String rulesVersion = kCore001V4;
  final int boardSize;
  final int baseMoveLimit;
  final int bonusCap;
  final int bonusGranted;
  final List<V4Coord> blocked;
  final List<List<V4Piece?>> cells;
  final List<V4OfferSlot> offers;
  final List<V4Piece> futurePieces;
  final int turnsUsed;
  final int score;
  final V4GameStatus status;
  final V4TerminalReason? terminalReason;

  int get effectiveMoveLimit => baseMoveLimit + bonusGranted;

  /// Wire alias used by fixture schema (`moveLimit`).
  int get moveLimit => effectiveMoveLimit;

  Map<String, Object?> toJson() => {
    'rulesVersion': rulesVersion,
    'boardSize': boardSize,
    'moveLimit': moveLimit,
    'baseMoveLimit': baseMoveLimit,
    'bonusCap': bonusCap,
    'bonusGranted': bonusGranted,
    'blocked': [for (final b in blocked) b.toJson()],
    'cells': [
      for (final row in cells) [for (final c in row) c?.toJson()],
    ],
    'offers': [for (final o in offers) o.toJson()],
    'futurePieces': [for (final p in futurePieces) p.toJson()],
    'turnsUsed': turnsUsed,
    'score': score,
    'status': status.wire,
    'terminalReason': terminalReason?.wire,
  };
}

List<List<V4Piece?>> _freeze(List<List<V4Piece?>> cells) =>
    List<List<V4Piece?>>.unmodifiable([
      for (final row in cells) List<V4Piece?>.unmodifiable(row),
    ]);

List<List<V4Piece?>> copyCells(List<List<V4Piece?>> cells) => [
  for (final row in cells) [for (final c in row) c],
];

int occupiedCount(List<List<V4Piece?>> cells) {
  var n = 0;
  for (final row in cells) {
    for (final c in row) {
      if (c != null) n++;
    }
  }
  return n;
}

Set<String> blockedKeySet(List<V4Coord> blocked) => {
  for (final b in blocked) b.key,
};

bool inBounds(int row, int col, int size) =>
    row >= 0 && col >= 0 && row < size && col < size;
