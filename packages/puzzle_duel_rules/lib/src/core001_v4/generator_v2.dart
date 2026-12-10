/// Candidate gen-001.v2 challenge generator (special schedule + domain seeds).
///
/// Raw single-candidate S0 generator. Prefer
/// `generateChallengeV2WithOpportunity` / public `generateChallengeV2` for
/// Combo Opportunity Engine selection (§8).
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

import 'match.dart';
import 'pcg32.dart';
import 'types.dart';

const String kGen001V2 = 'gen-001.v2';
const String kBalanceV1 = 'gameplay2.balance.v1';

/// Owner-approved physical UAT occupancy candidate (PZD-64).
/// Production [V4Difficulty] defaults remain 10/15/22 until cutover approval.
const int kGameplay2UatOccupiedEasy = 16;
const int kGameplay2UatOccupiedMedium = 15;
const int kGameplay2UatOccupiedHard = 18;

const String kGameplay2UatBalanceLabel = 'gameplay2.uat.occupied.16/15/18';

enum V4Difficulty {
  easy(
    wire: 'easy',
    boardSize: 5,
    baseMoveLimit: 25,
    bonusCap: 8,
    occupied: 10,
    obstacles: 1,
    specials: 5,
  ),
  medium(
    wire: 'medium',
    boardSize: 6,
    baseMoveLimit: 22,
    bonusCap: 6,
    occupied: 15,
    obstacles: 2,
    specials: 4,
  ),
  hard(
    wire: 'hard',
    boardSize: 7,
    baseMoveLimit: 20,
    bonusCap: 5,
    occupied: 22,
    obstacles: 4,
    specials: 3,
  );

  const V4Difficulty({
    required this.wire,
    required this.boardSize,
    required this.baseMoveLimit,
    required this.bonusCap,
    required this.occupied,
    required this.obstacles,
    required this.specials,
  });

  final String wire;
  final int boardSize;
  final int baseMoveLimit;
  final int bonusCap;
  final int occupied;
  final int obstacles;
  final int specials;

  int get maxTurns => baseMoveLimit + bonusCap;
  int get supplyLength => maxTurns + 2;

  /// Ephemeral UAT occupancy (does not mutate production enum defaults).
  int get uatOccupied => switch (this) {
        V4Difficulty.easy => kGameplay2UatOccupiedEasy,
        V4Difficulty.medium => kGameplay2UatOccupiedMedium,
        V4Difficulty.hard => kGameplay2UatOccupiedHard,
      };
}

int domainSeed(String domain, int seed) {
  final digest = sha256.convert(utf8.encode('PZD|gen-001.v2|$domain|$seed'));
  final bytes = digest.bytes;
  return ByteData.sublistView(
    Uint8List.fromList(bytes),
  ).getUint32(0, Endian.big);
}

final class GenV2Result {
  const GenV2Result.ok(this.state, this.specialIndices)
    : ok = true,
      error = null;

  const GenV2Result.fail(this.error)
    : ok = false,
      state = null,
      specialIndices = null;

  final bool ok;
  final V4GameState? state;
  final List<int>? specialIndices;
  final String? error;
}

/// Single-candidate S0 generator (no multi-candidate beam ranking).
///
/// [occupiedOverride] is ephemeral (UAT/experiment). Production callers omit it
/// so [V4Difficulty.occupied] defaults (10/15/22) remain authoritative.
GenV2Result generateChallengeV2Raw({
  required V4Difficulty profile,
  required int seed,
  int maxAttempts = 256,
  int? occupiedOverride,
}) {
  final occupied = occupiedOverride ?? profile.occupied;
  final freeSlots = profile.boardSize * profile.boardSize - profile.obstacles;
  if (occupied < 1 || occupied >= freeSlots) {
    return GenV2Result.fail('occupied_invalid:$occupied');
  }

  final boardRng = V4Pcg32()..seed32(domainSeed('board', seed));
  final scheduleRng = V4Pcg32()..seed32(domainSeed('schedule', seed));
  final typeRng = V4Pcg32()..seed32(domainSeed('type', seed));
  final descRng = V4Pcg32()..seed32(domainSeed('descriptor', seed));

  final specialIndices = _pickSpecialIndices(
    scheduleRng,
    profile: profile,
  );
  if (specialIndices.length != profile.specials) {
    return const GenV2Result.fail('special_schedule_corrupt');
  }

  for (var attempt = 0; attempt < maxAttempts; attempt++) {
    // Mix attempt into board stream without host time.
    final attemptSeed = domainSeed('board|$attempt', seed);
    boardRng.seed32(attemptSeed);

    final blocked = _selectBlocked(boardRng, profile);
    final cells = List.generate(
      profile.boardSize,
      (_) => List<V4Piece?>.filled(profile.boardSize, null),
    );
    final free = <V4Coord>[
      for (var r = 0; r < profile.boardSize; r++)
        for (var c = 0; c < profile.boardSize; c++)
          if (!blocked.any((b) => b.row == r && b.column == c)) V4Coord(r, c),
    ];
    if (free.length < occupied + 1) {
      continue;
    }
    final occupiedCells = _selectK(boardRng, free, occupied);
    for (final cell in occupiedCells) {
      cells[cell.row][cell.column] = _normalPiece(boardRng);
    }
    if (findMatchesV4(cells).isNotEmpty) continue;

    final supply = <V4Piece>[
      for (var i = 0; i < profile.supplyLength; i++) _normalPiece(descRng),
    ];
    // First three always normal (already). Overlay specials at indices.
    final kinds = _specialKinds(typeRng, profile);
    for (var i = 0; i < specialIndices.length; i++) {
      final idx = specialIndices[i];
      if (idx < 3 || idx >= supply.length) {
        return const GenV2Result.fail('special_index_out_of_range');
      }
      supply[idx] = _specialPiece(descRng, kinds[i]);
    }

    // Joker budget ≤ 3
    final jokers = supply.where((p) => p.isWild).length;
    if (jokers > 3) continue;

    final offers = [
      V4OfferLive(supply[0]),
      V4OfferLive(supply[1]),
      V4OfferLive(supply[2]),
    ];
    final future = supply.sublist(3);

    final state = V4GameState(
      boardSize: profile.boardSize,
      baseMoveLimit: profile.baseMoveLimit,
      bonusCap: profile.bonusCap,
      bonusGranted: 0,
      blocked: blocked,
      cells: cells,
      offers: offers,
      futurePieces: future,
      turnsUsed: 0,
      score: 0,
      status: V4GameStatus.inProgress,
    );

    // S0: first offer has at least one scoring legal move (smoke).
    if (!_hasScoringFirstMove(state)) continue;

    return GenV2Result.ok(state, specialIndices);
  }
  return const GenV2Result.fail('generation_exhausted');
}

List<int> _pickSpecialIndices(
  V4Pcg32 rng, {
  required V4Difficulty profile,
}) {
  // Candidate windows from spec §7 (accepted-move k → supply index k+2).
  final windows = switch (profile) {
    V4Difficulty.easy => [
      [2, 4],
      [6, 8],
      [10, 12],
      [14, 16],
      [18, 20],
    ],
    V4Difficulty.medium => [
      [3, 5],
      [7, 9],
      [11, 13],
      [15, 17],
    ],
    V4Difficulty.hard => [
      [4, 6],
      [9, 11],
      [14, 16],
    ],
  };
  final indices = <int>[];
  for (final w in windows) {
    final lo = w[0];
    final hi = w[1];
    final k = lo + rng.randBound(hi - lo + 1);
    indices.add(k + 2); // supply index
  }
  // Enforce min gap of 2 accepted moves between specials via index gap ≥ 2.
  indices.sort();
  return indices;
}

List<V4PieceKind> _specialKinds(V4Pcg32 rng, V4Difficulty profile) {
  const all = [
    V4PieceKind.wild,
    V4PieceKind.bomb,
    V4PieceKind.lightning,
    V4PieceKind.multiplier,
  ];
  switch (profile) {
    case V4Difficulty.easy:
      final base = List<V4PieceKind>.from(all);
      _shuffle(rng, base);
      final extra = all[rng.randBound(all.length)];
      return [...base, extra];
    case V4Difficulty.medium:
      final base = List<V4PieceKind>.from(all);
      _shuffle(rng, base);
      return base;
    case V4Difficulty.hard:
      final base = List<V4PieceKind>.from(all);
      _shuffle(rng, base);
      return base.take(3).toList();
  }
}

void _shuffle(V4Pcg32 rng, List<V4PieceKind> items) {
  for (var i = items.length - 1; i > 0; i--) {
    final j = rng.randBound(i + 1);
    final tmp = items[i];
    items[i] = items[j];
    items[j] = tmp;
  }
}

V4Piece _specialPiece(V4Pcg32 rng, V4PieceKind kind) {
  final dir = V4Direction.values[rng.randBound(4)];
  final shape = V4Shape.values[rng.randBound(3)];
  switch (kind) {
    case V4PieceKind.wild:
      return V4Piece.wild(direction: dir);
    case V4PieceKind.bomb:
      return V4Piece.bomb(shape: shape, direction: dir);
    case V4PieceKind.lightning:
      final axis = rng.randBound(2) == 0 ? V4Axis.horizontal : V4Axis.vertical;
      return V4Piece.lightning(shape: shape, direction: dir, axis: axis);
    case V4PieceKind.multiplier:
      return V4Piece.multiplier(shape: shape, direction: dir);
    case V4PieceKind.normal:
      return V4Piece.normal(shape: shape, direction: dir);
  }
}

V4Piece _normalPiece(V4Pcg32 rng) => V4Piece.normal(
  shape: V4Shape.values[rng.randBound(3)],
  direction: V4Direction.values[rng.randBound(4)],
);

List<V4Coord> _selectBlocked(V4Pcg32 rng, V4Difficulty profile) {
  final cells = <V4Coord>[
    for (var r = 0; r < profile.boardSize; r++)
      for (var c = 0; c < profile.boardSize; c++) V4Coord(r, c),
  ];
  return _selectK(rng, cells, profile.obstacles)
    ..sort((a, b) {
      final byRow = a.row.compareTo(b.row);
      return byRow != 0 ? byRow : a.column.compareTo(b.column);
    });
}

List<V4Coord> _selectK(V4Pcg32 rng, List<V4Coord> pool, int k) {
  final copy = List<V4Coord>.from(pool);
  final out = <V4Coord>[];
  for (var i = 0; i < k; i++) {
    final idx = rng.randBound(copy.length);
    out.add(copy.removeAt(idx));
  }
  return out;
}

bool _hasScoringFirstMove(V4GameState state) {
  // Bounded smoke: try all legal empty cells for offer 0 only.
  for (var r = 0; r < state.boardSize; r++) {
    for (var c = 0; c < state.boardSize; c++) {
      if (state.blocked.any((b) => b.row == r && b.column == c)) continue;
      if (state.cells[r][c] != null) continue;
      // Import apply via resolution would create cycle; use match after manual place.
      final cells = copyCells(state.cells);
      final piece = state.offers[0].pieceOrNull;
      if (piece == null) return false;
      final (dr, dc) = piece.direction.delta;
      var lr = r;
      var lc = c;
      final fr = r + dr;
      final fc = c + dc;
      final obstacles = blockedKeySet(state.blocked);
      if (inBounds(fr, fc, state.boardSize) &&
          !obstacles.contains('$fr,$fc') &&
          cells[fr][fc] == null) {
        lr = fr;
        lc = fc;
      }
      cells[lr][lc] = piece;
      if (findMatchesV4(cells).isNotEmpty) return true;
    }
  }
  return false;
}
