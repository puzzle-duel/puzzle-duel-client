part of '../../puzzle_duel_rules.dart';

const int kWomboOfferSeedSalt = 0x9e3779b9;

final class WomboGeneratedChallenge {
  WomboGeneratedChallenge({
    required this.seed,
    required this.profile,
    required this.state,
    required this.opportunityScore,
    required this.attempts,
  });

  final int seed;
  final WomboGeneratorProfile profile;
  final WomboCoreState state;
  final int opportunityScore;
  final int attempts;
}

sealed class WomboGenerationResult {
  const WomboGenerationResult();
}

final class WomboGenerated extends WomboGenerationResult {
  const WomboGenerated(this.challenge);
  final WomboGeneratedChallenge challenge;
}

final class WomboGenerationFailed extends WomboGenerationResult {
  const WomboGenerationFailed(this.reason);
  final String reason;
}

/// Deterministic `gen-001.wombo.v1` board. Offer stream uses a separate seed.
WomboGenerationResult generateWomboChallenge(
  int seed, {
  WomboGeneratorProfile profile = WomboPlayableCandidate.defaultProfile,
}) {
  if (seed < 0 || seed > 4294967295) {
    return const WomboGenerationFailed('seed');
  }
  if (profile.obstacleCount < 0 ||
      profile.occupiedCount < 1 ||
      profile.obstacleCount + profile.occupiedCount > 64) {
    return const WomboGenerationFailed('profile');
  }

  final rng = Pcg32()..seed32(seed);
  WomboGeneratedChallenge? best;
  for (
    var attempt = 1;
    attempt <= WomboPlayableCandidate.generationAttempts;
    attempt++
  ) {
    final blocked = _sampleCells(rng, profile.obstacleCount, const {})
      ..sort((a, b) {
        final row = a.row.compareTo(b.row);
        return row != 0 ? row : a.column.compareTo(b.column);
      });
    final blockedKeys = {
      for (final cell in blocked) '${cell.row},${cell.column}',
    };
    final occupied = _sampleCells(rng, profile.occupiedCount, blockedKeys);
    final cells = [
      for (var row = 0; row < 8; row++)
        [for (var column = 0; column < 8; column++) null as Piece?],
    ];
    final shapes = <Shape>[
      for (var i = 0; i < occupied.length; i++) Shape.values[i % 3],
    ];
    _shuffle(rng, shapes);
    for (var i = 0; i < occupied.length; i++) {
      final cell = occupied[i];
      cells[cell.row][cell.column] = Piece(
        shape: shapes[i],
        direction: Direction.values[rng.randBound(4)],
      );
    }
    if (scanWomboGroups(cells).foundGroup) continue;
    _clusterSameShapes(rng, cells);
    if (scanWomboGroups(cells).foundGroup) continue;
    final opportunity = _opportunityScore(cells);
    final offers = womboOfferStream(
      seed,
      count: 3 + WomboPlayableCandidate.futurePieceCount,
    );
    final state = WomboCoreState(
      cells: cells,
      blocked: blocked,
      offers: [
        OfferLive(offers[0]),
        OfferLive(offers[1]),
        OfferLive(offers[2]),
      ],
      futurePieces: offers.sublist(3),
      turnsUsed: 0,
      score: 0,
      status: GameStatus.inProgress,
      moveLimit: WomboPlayableCandidate.initialMoveCount,
      config: WomboPlayableCandidate.rulesetFor(profile),
    );
    final candidate = WomboGeneratedChallenge(
      seed: seed,
      profile: profile,
      state: state,
      opportunityScore: opportunity,
      attempts: attempt,
    );
    if (best == null || opportunity > best.opportunityScore) {
      best = candidate;
    }
    // Keep searching a bounded window so the chosen board has several chances.
    if (best.opportunityScore >= 8 && attempt >= 8) break;
  }
  if (best == null) return const WomboGenerationFailed('exhausted');
  return WomboGenerated(best);
}

/// Wombo-only offer stream. Independent of Dynamic Fun and of board retries.
List<Piece> womboOfferStream(int seed, {required int count}) {
  final rng = Pcg32()..seed32((seed ^ kWomboOfferSeedSalt) & 0xffffffff);
  final pieces = <Piece>[];
  for (var i = 0; i < count; i++) {
    pieces.add(
      Piece(
        shape: Shape.values[i % 3],
        direction: Direction.values[rng.randBound(4)],
      ),
    );
  }
  // Shuffle in bags of 3 so the tray stays balanced without Dynamic Fun.
  for (var start = 0; start + 3 <= pieces.length; start += 3) {
    for (var i = 2; i > 0; i--) {
      final j = rng.randBound(i + 1);
      final tmp = pieces[start + i];
      pieces[start + i] = pieces[start + j];
      pieces[start + j] = tmp;
    }
  }
  return pieces;
}

List<Coordinate> _sampleCells(Pcg32 rng, int count, Set<String> excluded) {
  final pool = <Coordinate>[
    for (var row = 0; row < 8; row++)
      for (var column = 0; column < 8; column++)
        if (!excluded.contains('$row,$column'))
          Coordinate(row: row, column: column),
  ];
  for (var i = pool.length - 1; i > 0; i--) {
    final j = rng.randBound(i + 1);
    final tmp = pool[i];
    pool[i] = pool[j];
    pool[j] = tmp;
  }
  return pool.take(count).toList(growable: false);
}

void _shuffle<T>(Pcg32 rng, List<T> items) {
  for (var i = items.length - 1; i > 0; i--) {
    final j = rng.randBound(i + 1);
    final tmp = items[i];
    items[i] = items[j];
    items[j] = tmp;
  }
}

/// Swap occupied cells when the swap raises same-shape adjacency and does not
/// create a starting 4+ group. Global shape counts stay balanced.
void _clusterSameShapes(Pcg32 rng, List<List<Piece?>> cells) {
  final occupied = <Coordinate>[
    for (var row = 0; row < 8; row++)
      for (var column = 0; column < 8; column++)
        if (cells[row][column] != null) Coordinate(row: row, column: column),
  ];
  if (occupied.length < 2) return;
  for (var attempt = 0; attempt < 64; attempt++) {
    final left = occupied[rng.randBound(occupied.length)];
    final right = occupied[rng.randBound(occupied.length)];
    if (left == right) continue;
    final before = _opportunityScore(cells);
    final leftPiece = cells[left.row][left.column];
    cells[left.row][left.column] = cells[right.row][right.column];
    cells[right.row][right.column] = leftPiece;
    final improved =
        !scanWomboGroups(cells).foundGroup && _opportunityScore(cells) > before;
    if (!improved) {
      cells[right.row][right.column] = cells[left.row][left.column];
      cells[left.row][left.column] = leftPiece;
    }
  }
}

int _opportunityScore(List<List<Piece?>> cells) {
  var score = 0;
  for (var row = 0; row < 8; row++) {
    for (var column = 0; column < 8; column++) {
      final piece = cells[row][column];
      if (piece == null) continue;
      if (column + 1 < 8 && cells[row][column + 1]?.shape == piece.shape) {
        score += 1;
      }
      if (row + 1 < 8 && cells[row + 1][column]?.shape == piece.shape) {
        score += 1;
      }
    }
  }
  return score;
}
