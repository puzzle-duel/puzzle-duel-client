/// Strict parser for core-001.v4 game state and pieces.
library;

import 'failure.dart';
import 'match.dart';
import 'types.dart';

V4Piece parseV4Piece(Object? raw, V4Issues issues) {
  if (raw is! Map) {
    issues.add(V4ValidationCode.malformedPiece);
    return V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.up);
  }
  final map = Map<String, Object?>.from(raw);
  final kind = V4PieceKind.tryParse(map['kind']);
  if (kind == null) {
    // Legacy shape+direction without kind → treat as normal for generator
    // migration helpers only when explicitly allowed. Strict v4 requires kind.
    if (map.containsKey('shape') &&
        map.containsKey('direction') &&
        !map.containsKey('kind')) {
      issues.add(V4ValidationCode.malformedKind);
    } else {
      issues.add(V4ValidationCode.malformedKind);
    }
    return V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.up);
  }

  final direction = V4Direction.tryParse(map['direction']);
  if (direction == null) {
    issues.add(V4ValidationCode.malformedDirection);
    return V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.up);
  }

  switch (kind) {
    case V4PieceKind.wild:
      if (map.containsKey('shape') ||
          map.containsKey('axis') ||
          map.containsKey('factor')) {
        issues.add(V4ValidationCode.malformedPiece);
      }
      return V4Piece.wild(direction: direction);
    case V4PieceKind.normal:
      final shape = V4Shape.tryParse(map['shape']);
      if (shape == null) {
        issues.add(V4ValidationCode.malformedShape);
        return V4Piece.normal(shape: V4Shape.circle, direction: direction);
      }
      if (map.containsKey('axis') || map.containsKey('factor')) {
        issues.add(V4ValidationCode.malformedPiece);
      }
      return V4Piece.normal(shape: shape, direction: direction);
    case V4PieceKind.bomb:
      final shape = V4Shape.tryParse(map['shape']);
      if (shape == null) {
        issues.add(V4ValidationCode.malformedShape);
        return V4Piece.bomb(shape: V4Shape.circle, direction: direction);
      }
      if (map.containsKey('axis') || map.containsKey('factor')) {
        issues.add(V4ValidationCode.malformedPiece);
      }
      return V4Piece.bomb(shape: shape, direction: direction);
    case V4PieceKind.lightning:
      final shape = V4Shape.tryParse(map['shape']);
      final axis = V4Axis.tryParse(map['axis']);
      if (shape == null) issues.add(V4ValidationCode.malformedShape);
      if (axis == null) issues.add(V4ValidationCode.malformedAxis);
      if (map.containsKey('factor'))
        issues.add(V4ValidationCode.malformedPiece);
      return V4Piece.lightning(
        shape: shape ?? V4Shape.circle,
        direction: direction,
        axis: axis ?? V4Axis.horizontal,
      );
    case V4PieceKind.multiplier:
      final shape = V4Shape.tryParse(map['shape']);
      if (shape == null) issues.add(V4ValidationCode.malformedShape);
      if (map['factor'] != 2) issues.add(V4ValidationCode.malformedPiece);
      if (map.containsKey('axis')) issues.add(V4ValidationCode.malformedPiece);
      return V4Piece.multiplier(
        shape: shape ?? V4Shape.circle,
        direction: direction,
      );
  }
}

V4OfferSlot parseV4Offer(Object? raw, V4Issues issues) {
  if (raw is! Map) {
    issues.add(V4ValidationCode.malformedOfferSlot);
    return const V4OfferSpent();
  }
  final map = Map<String, Object?>.from(raw);
  final kind = map['kind'];
  if (kind == 'spent') {
    if (map.length != 1) issues.add(V4ValidationCode.malformedOfferSlot);
    return const V4OfferSpent();
  }
  if (kind == 'piece') {
    // Allow either nested piece or flattened fields.
    if (map.containsKey('piece')) {
      return V4OfferLive(parseV4Piece(map['piece'], issues));
    }
    final pieceMap = Map<String, Object?>.from(map)..remove('kind');
    // Flattened: kind was offer kind; piece kind is separate field.
    if (!pieceMap.containsKey('kind')) {
      // offer kind consumed; need piece kind in remaining — if shape present
      // without piece kind, invalid for v4.
      issues.add(V4ValidationCode.malformedKind);
      return V4OfferLive(
        V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.up),
      );
    }
    return V4OfferLive(parseV4Piece(pieceMap, issues));
  }
  issues.add(V4ValidationCode.malformedOfferSlot);
  return const V4OfferSpent();
}

const Set<String> _kV4StateKeys = {
  'rulesVersion',
  'boardSize',
  'moveLimit',
  'baseMoveLimit',
  'bonusCap',
  'bonusGranted',
  'blocked',
  'cells',
  'offers',
  'futurePieces',
  'turnsUsed',
  'score',
  'status',
  'terminalReason',
};

const int _kJsonMaxSafeInteger = 9007199254740991;

/// Parses fixture/offer flattened form used in ENG fixtures:
/// `{"kind":"piece","piece":{...}}` OR offer with embedded piece fields where
/// first kind is piece and inner kind is stone kind — handled above.
V4GameState parseV4GameState(
  Map<String, Object?> object, {
  bool initial = false,
}) {
  final issues = V4Issues();
  for (final key in object.keys) {
    if (!_kV4StateKeys.contains(key)) {
      issues.add(V4ValidationCode.unexpectedProperty);
    }
  }
  if (object['rulesVersion'] != kCore001V4) {
    issues.add(V4ValidationCode.unknownRulesVersion);
  }

  int reqInt(String key) {
    final v = object[key];
    if (v is! int || v < 0 || v > _kJsonMaxSafeInteger) {
      issues.add(V4ValidationCode.integerOutOfRange);
      return 0;
    }
    return v;
  }

  final boardSize = reqInt('boardSize');
  final baseMoveLimit = reqInt('baseMoveLimit');
  final bonusCap = reqInt('bonusCap');
  final bonusGranted = reqInt('bonusGranted');
  if (bonusGranted > bonusCap || bonusCap < 0) {
    issues.add(V4ValidationCode.bonusInvariant);
  }
  if (baseMoveLimit < 1) issues.add(V4ValidationCode.illegalTurnCount);
  if (object.containsKey('moveLimit')) {
    final moveLimit = object['moveLimit'];
    if (moveLimit is! int ||
        moveLimit < 0 ||
        moveLimit > _kJsonMaxSafeInteger) {
      issues.add(V4ValidationCode.integerOutOfRange);
    } else if (moveLimit != baseMoveLimit + bonusGranted) {
      issues.add(V4ValidationCode.bonusInvariant);
    }
  }

  final blockedRaw = object['blocked'];
  final blocked = <V4Coord>[];
  if (blockedRaw is List) {
    for (final item in blockedRaw) {
      if (item is List &&
          item.length == 2 &&
          item[0] is int &&
          item[1] is int) {
        blocked.add(V4Coord(item[0] as int, item[1] as int));
      } else {
        issues.add(V4ValidationCode.malformedCoordinate);
      }
    }
  } else {
    issues.add(V4ValidationCode.malformedBoard);
  }

  final cellsRaw = object['cells'];
  final cells = <List<V4Piece?>>[];
  if (cellsRaw is List) {
    for (final row in cellsRaw) {
      if (row is! List) {
        issues.add(V4ValidationCode.malformedBoard);
        continue;
      }
      final out = <V4Piece?>[];
      for (final cell in row) {
        if (cell == null) {
          out.add(null);
        } else {
          out.add(parseV4Piece(cell, issues));
        }
      }
      cells.add(out);
    }
  } else {
    issues.add(V4ValidationCode.malformedBoard);
  }

  final offersRaw = object['offers'];
  final offers = <V4OfferSlot>[];
  if (offersRaw is List && offersRaw.length == 3) {
    for (final o in offersRaw) {
      offers.add(parseV4Offer(o, issues));
    }
  } else {
    issues.add(V4ValidationCode.malformedOffers);
    offers.addAll(const [V4OfferSpent(), V4OfferSpent(), V4OfferSpent()]);
  }

  // Fix flattened ENG fixture offers: {"kind":"piece", "piece": {...}}
  // already handled. Also support {"kind":"piece","kind" conflict} —
  // our fixtures use nested piece.

  final futureRaw = object['futurePieces'];
  final future = <V4Piece>[];
  if (futureRaw is List) {
    for (final p in futureRaw) {
      future.add(parseV4Piece(p, issues));
    }
  } else {
    issues.add(V4ValidationCode.missingField);
  }

  final turnsUsed = reqInt('turnsUsed');
  final score = reqInt('score');
  final status = V4GameStatus.tryParse(object['status']);
  if (status == null) issues.add(V4ValidationCode.inconsistentStatus);

  V4TerminalReason? terminal;
  final tr = object['terminalReason'];
  if (tr != null) {
    terminal = V4TerminalReason.tryParse(tr);
    if (terminal == null)
      issues.add(V4ValidationCode.inconsistentTerminalReason);
  }

  if (boardSize < 1 || cells.length != boardSize) {
    issues.add(V4ValidationCode.malformedBoard);
  } else {
    for (final row in cells) {
      if (row.length != boardSize) {
        issues.add(V4ValidationCode.malformedBoard);
        break;
      }
    }
  }

  final seenBlocked = <String>{};
  for (var index = 0; index < blocked.length; index++) {
    final coord = blocked[index];
    final key = '${coord.row},${coord.column}';
    if (!seenBlocked.add(key)) issues.add(V4ValidationCode.duplicateBlocked);
    if (coord.row < 0 ||
        coord.column < 0 ||
        boardSize < 1 ||
        coord.row >= boardSize ||
        coord.column >= boardSize) {
      issues.add(V4ValidationCode.blockedOutOfRange);
    } else if (cells.length == boardSize &&
        cells[coord.row].length == boardSize &&
        cells[coord.row][coord.column] != null) {
      issues.add(V4ValidationCode.blockedCellOccupied);
    }
    if (index > 0) {
      final previous = blocked[index - 1];
      final ordered =
          coord.row > previous.row ||
          (coord.row == previous.row && coord.column > previous.column);
      if (!ordered) issues.add(V4ValidationCode.blockedNotRowMajor);
    }
  }

  final budget = baseMoveLimit + bonusGranted;
  if (turnsUsed > budget) issues.add(V4ValidationCode.illegalTurnCount);
  if (status == V4GameStatus.ended && terminal == null) {
    issues.add(V4ValidationCode.inconsistentTerminalReason);
  }
  if (status == V4GameStatus.inProgress && terminal != null) {
    issues.add(V4ValidationCode.inconsistentStatus);
  }

  // Fail-closed: more than boardSize*boardSize wilds is nonsensical / adversarial.
  var wildCount = 0;
  for (final row in cells) {
    for (final cell in row) {
      if (cell?.kind == V4PieceKind.wild) wildCount++;
    }
  }
  if (boardSize > 0 && wildCount > boardSize * boardSize) {
    issues.add(V4ValidationCode.malformedBoard);
  }

  issues.throwIfNeeded();

  final state = V4GameState(
    boardSize: boardSize,
    baseMoveLimit: baseMoveLimit,
    bonusCap: bonusCap,
    bonusGranted: bonusGranted,
    blocked: blocked,
    cells: cells,
    offers: offers,
    futurePieces: future,
    turnsUsed: turnsUsed,
    score: score,
    status: status ?? V4GameStatus.inProgress,
    terminalReason: terminal,
  );

  if (initial) {
    if (state.turnsUsed != 0 ||
        state.score != 0 ||
        state.status != V4GameStatus.inProgress ||
        state.terminalReason != null ||
        state.bonusGranted != 0 ||
        state.offers.any((slot) => slot is! V4OfferLive)) {
      throw V4ValidationFailure([V4ValidationCode.inconsistentStatus]);
    }
    if (findMatchesV4(state.cells).isNotEmpty) {
      throw V4ValidationFailure([V4ValidationCode.unresolvedInitialMatch]);
    }
  }
  return state;
}
