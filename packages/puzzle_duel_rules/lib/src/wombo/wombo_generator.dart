part of '../../puzzle_duel_rules.dart';

const int kWomboOfferSeedSalt = 0x9e3779b9;

final class WomboGeneratedChallenge {
  WomboGeneratedChallenge({
    required this.seed,
    required this.profile,
    required this.state,
    required this.opportunityScore,
    required this.attempts,
    required this.metrics,
  });

  final int seed;
  final WomboGeneratorProfile profile;
  final WomboCoreState state;
  final int opportunityScore;
  final int attempts;
  final WomboOpportunityMetrics metrics;
}

final class WomboOpportunityMetrics {
  const WomboOpportunityMetrics({
    required this.score,
    required this.completingCells,
    required this.nearGroups3,
    required this.nearGroups2,
    required this.regions,
    required this.legalEmpties,
    required this.shiftHints,
    required this.adjacency,
  });

  final int score;
  final int completingCells;
  final int nearGroups3;
  final int nearGroups2;
  final int regions;
  final int legalEmpties;
  final int shiftHints;
  final int adjacency;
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

const _womboNearGroupTemplates = <List<(int, int)>>[
  [(0, 0), (0, 1), (0, 2)],
  [(0, 0), (1, 0), (2, 0)],
  [(0, 0), (0, 1), (1, 0)],
  [(0, 0), (0, 1), (1, 1)],
  [(0, 0), (1, 0), (1, 1)],
  [(0, 1), (1, 0), (1, 1)],
];

/// Deterministic `gen-001.wombo.v1` board. Offer stream uses a separate seed.
WomboGenerationResult generateWomboChallenge(
  int seed, {
  WomboGeneratorProfile profile = WomboPlayableCandidate.defaultProfile,
}) => _generateWomboWithConfig(
  seed,
  profile,
  WomboPlayableCandidate.rulesetFor(profile),
);

/// Offline shared-pattern generator; historical v1 path remains unchanged.
WomboGenerationResult generateSharedPatternWomboChallenge(
  int seed, {
  WomboGeneratorProfile profile = WomboPlayableCandidate.uatProfile,
}) => _generateWomboWithConfig(
  seed,
  profile,
  WomboPlayableCandidate.sharedRulesetFor(profile),
);

WomboGenerationResult generateFinalPatternWomboChallenge(
  int seed, {
  bool extendedBonus = false,
}) => _generateWomboWithConfig(
  seed,
  WomboPlayableCandidate.finalProfile,
  WomboPlayableCandidate.finalRuleset(extendedBonus: extendedBonus),
);

WomboGenerationResult _generateWomboWithConfig(
  int seed,
  WomboGeneratorProfile profile,
  WomboRulesetConfig config,
) {
  if (seed < 0 || seed > 4294967295) {
    return const WomboGenerationFailed('seed');
  }
  if (profile.obstacleCount < 0 ||
      profile.occupiedCount < 1 ||
      profile.obstacleCount + profile.occupiedCount > 64) {
    return const WomboGenerationFailed('profile');
  }
  if (profile.layout == WomboGeneratorLayout.nearGroups ||
      profile.layout == WomboGeneratorLayout.chainGroups) {
    return _generateNearGroups(seed, profile, config);
  }
  return _generateScatter(seed, profile, config);
}

WomboGenerationResult _generateScatter(
  int seed,
  WomboGeneratorProfile profile,
  WomboRulesetConfig config,
) {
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
    if (scanWomboGroups(cells, config: config).foundGroup) continue;
    _clusterSameShapes(rng, cells, config);
    if (scanWomboGroups(cells, config: config).foundGroup) continue;
    final metrics = measureWomboOpportunity(cells, blocked, config: config);
    final candidate = _challengeFromBoard(
      seed: seed,
      profile: profile,
      config: config,
      cells: cells,
      blocked: blocked,
      metrics: metrics,
      attempts: attempt,
      opportunityScore: metrics.adjacency,
    );
    if (best == null || candidate.opportunityScore > best.opportunityScore) {
      best = candidate;
    }
    // Keep searching a bounded window so the chosen board has several chances.
    if (best.opportunityScore >= 8 && attempt >= 8) break;
  }
  if (best == null) return const WomboGenerationFailed('exhausted');
  return WomboGenerated(best);
}

WomboGenerationResult _generateNearGroups(
  int seed,
  WomboGeneratorProfile profile,
  WomboRulesetConfig config,
) {
  final rng = Pcg32()..seed32(seed);
  WomboGeneratedChallenge? best;
  var lastReason = 'exhausted';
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
    final cells = [
      for (var row = 0; row < 8; row++)
        [for (var column = 0; column < 8; column++) null as Piece?],
    ];
    final shapeCounts = <int>[0, 0, 0];
    var remaining = profile.occupiedCount;
    for (var group = 0; group < profile.nearGroupCount; group++) {
      if (remaining < 3) break;
      final shape = Shape.values[group % 3];
      if (_plantNearGroup(
        rng,
        cells,
        blockedKeys,
        shape,
        config: config,
        preferredQuadrant: group % 4,
      )) {
        remaining -= 3;
        shapeCounts[group % 3] += 3;
      }
    }
    if (!_fillPairsThenSingles(
      rng,
      cells,
      blockedKeys,
      remaining,
      shapeCounts,
      config,
    )) {
      lastReason = 'fill';
      continue;
    }
    _assignShiftDirections(cells, blockedKeys);
    if (scanWomboGroups(cells, config: config).foundGroup) {
      lastReason = 'starting_group';
      continue;
    }
    final metrics = measureWomboOpportunity(cells, blocked, config: config);
    if (metrics.completingCells < profile.minCompletingCells) {
      lastReason = 'completing';
      continue;
    }
    if (metrics.regions < profile.minOpportunityRegions) {
      lastReason = 'regions';
      continue;
    }
    if (metrics.legalEmpties < profile.minLegalEmpties) {
      lastReason = 'empties';
      continue;
    }
    if (metrics.completingCells < 2) {
      lastReason = 'single_choice';
      continue;
    }
    final preview = profile.layout == WomboGeneratorLayout.chainGroups
        ? previewWomboChains(
            _challengeFromBoard(
              seed: seed,
              profile: profile,
              config: config,
              cells: cells,
              blocked: blocked,
              metrics: metrics,
              attempts: attempt,
              opportunityScore: metrics.score,
            ).state,
          )
        : const WomboChainPreview(
            bestWaves: 0,
            chainMoves: 0,
            explodingMoves: 0,
          );
    final rankedScore = profile.layout == WomboGeneratorLayout.chainGroups
        ? metrics.score + 40 * preview.bestWaves + 8 * preview.chainMoves
        : metrics.score;
    final candidate = _challengeFromBoard(
      seed: seed,
      profile: profile,
      config: config,
      cells: cells,
      blocked: blocked,
      metrics: metrics,
      attempts: attempt,
      opportunityScore: rankedScore,
    );
    if (best == null || candidate.opportunityScore > best.opportunityScore) {
      best = candidate;
    }
    final chainReady =
        profile.layout != WomboGeneratorLayout.chainGroups ||
        preview.bestWaves >= 3;
    if (chainReady &&
        best.metrics.completingCells >= profile.minCompletingCells + 2 &&
        best.metrics.regions >= profile.minOpportunityRegions &&
        attempt >= 8) {
      break;
    }
  }
  if (best == null) return WomboGenerationFailed(lastReason);
  return WomboGenerated(best);
}

WomboGeneratedChallenge _challengeFromBoard({
  required int seed,
  required WomboGeneratorProfile profile,
  required WomboRulesetConfig config,
  required List<List<Piece?>> cells,
  required List<Coordinate> blocked,
  required WomboOpportunityMetrics metrics,
  required int attempts,
  required int opportunityScore,
}) {
  final offers = womboOfferStream(
    seed,
    count: 3 + WomboPlayableCandidate.futurePieceCount,
  );
  return WomboGeneratedChallenge(
    seed: seed,
    profile: profile,
    state: WomboCoreState(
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
      config: config,
    ),
    opportunityScore: opportunityScore,
    attempts: attempts,
    metrics: metrics,
  );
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

final class WomboChainPreview {
  const WomboChainPreview({
    required this.bestWaves,
    required this.chainMoves,
    required this.explodingMoves,
  });

  final int bestWaves;
  final int chainMoves;
  final int explodingMoves;
}

/// Bounded first-move preview. Uses the real offer tray and resolver.
/// Does not consume generator RNG and does not change the board.
WomboChainPreview previewWomboChains(WomboCoreState state) {
  var bestWaves = 0;
  var chainMoves = 0;
  var explodingMoves = 0;
  var tried = 0;
  for (var offer = 0; offer < 3; offer++) {
    final piece = state.offers[offer].pieceOrNull;
    if (piece == null || !state.offers[offer].isSelectable) continue;
    for (var row = 0; row < 8; row++) {
      for (var column = 0; column < 8; column++) {
        if (!canPlaceAt(
          boardSize: 8,
          cells: state.cells,
          blocked: state.blocked,
          piece: piece,
          tap: Coordinate(row: row, column: column),
        )) {
          continue;
        }
        final probe = [
          for (final boardRow in state.cells) [...boardRow],
        ];
        probe[row][column] = piece;
        if (!state.config.usesSharedPatterns &&
            !scanWomboGroups(probe).foundGroup) {
          continue;
        }
        tried += 1;
        final applied = applyWomboCoreMove(
          state,
          Move(
            offerIndex: offer,
            tap: Coordinate(row: row, column: column),
          ),
        );
        if (applied is WomboMoveApplied) {
          if (applied.waveCount > 0) explodingMoves += 1;
          if (applied.waveCount >= 2) chainMoves += 1;
          if (applied.waveCount > bestWaves) bestWaves = applied.waveCount;
        }
        if (tried >= 24 && bestWaves >= 2) {
          return WomboChainPreview(
            bestWaves: bestWaves,
            chainMoves: chainMoves,
            explodingMoves: explodingMoves,
          );
        }
      }
    }
  }
  return WomboChainPreview(
    bestWaves: bestWaves,
    chainMoves: chainMoves,
    explodingMoves: explodingMoves,
  );
}

WomboOpportunityMetrics measureWomboOpportunity(
  List<List<Piece?>> cells,
  List<Coordinate> blocked, {
  WomboRulesetConfig config = WomboRulesetConfig.phase1,
}) {
  final blockedKeys = {
    for (final cell in blocked) '${cell.row},${cell.column}',
  };
  var completingCells = 0;
  var legalEmpties = 0;
  final regionHits = <int>{};
  for (var row = 0; row < 8; row++) {
    for (var column = 0; column < 8; column++) {
      if (blockedKeys.contains('$row,$column')) continue;
      if (cells[row][column] != null) continue;
      legalEmpties += 1;
      var completes = false;
      for (final shape in Shape.values) {
        cells[row][column] = Piece(shape: shape, direction: Direction.up);
        final found = scanWomboGroups(cells, config: config).foundGroup;
        cells[row][column] = null;
        if (found) {
          completes = true;
          break;
        }
      }
      if (completes) {
        completingCells += 1;
        regionHits.add((row < 4 ? 0 : 2) + (column < 4 ? 0 : 1));
      }
    }
  }

  final sizes = _componentSizes(cells);
  var nearGroups3 = 0;
  var nearGroups2 = 0;
  for (final size in sizes) {
    if (size == 3) nearGroups3 += 1;
    if (size == 2) nearGroups2 += 1;
  }

  var shiftHints = 0;
  var adjacency = 0;
  for (var row = 0; row < 8; row++) {
    for (var column = 0; column < 8; column++) {
      final piece = cells[row][column];
      if (piece == null) continue;
      if (column + 1 < 8 && cells[row][column + 1]?.shape == piece.shape) {
        adjacency += 1;
      }
      if (row + 1 < 8 && cells[row + 1][column]?.shape == piece.shape) {
        adjacency += 1;
      }
      if (column + 2 < 8 &&
          cells[row][column + 1] == null &&
          cells[row][column + 2]?.shape == piece.shape) {
        shiftHints += 1;
      }
      if (row + 2 < 8 &&
          cells[row + 1][column] == null &&
          cells[row + 2][column]?.shape == piece.shape) {
        shiftHints += 1;
      }
    }
  }

  final score =
      10 * completingCells +
      5 * nearGroups3 +
      2 * nearGroups2 +
      6 * regionHits.length +
      shiftHints;
  return WomboOpportunityMetrics(
    score: score,
    completingCells: completingCells,
    nearGroups3: nearGroups3,
    nearGroups2: nearGroups2,
    regions: regionHits.length,
    legalEmpties: legalEmpties,
    shiftHints: shiftHints,
    adjacency: adjacency,
  );
}

List<int> _componentSizes(List<List<Piece?>> cells) {
  final seen = List<bool>.filled(64, false);
  final sizes = <int>[];
  const deltas = [(-1, 0), (0, 1), (1, 0), (0, -1)];
  for (var row = 0; row < 8; row++) {
    for (var column = 0; column < 8; column++) {
      final index = row * 8 + column;
      if (seen[index]) continue;
      final piece = cells[row][column];
      if (piece == null) {
        seen[index] = true;
        continue;
      }
      var size = 0;
      final stack = <Coordinate>[Coordinate(row: row, column: column)];
      seen[index] = true;
      while (stack.isNotEmpty) {
        final current = stack.removeLast();
        size += 1;
        for (final delta in deltas) {
          final nextRow = current.row + delta.$1;
          final nextColumn = current.column + delta.$2;
          if (nextRow < 0 || nextColumn < 0 || nextRow > 7 || nextColumn > 7) {
            continue;
          }
          final nextIndex = nextRow * 8 + nextColumn;
          if (seen[nextIndex]) continue;
          final next = cells[nextRow][nextColumn];
          if (next == null || next.shape != piece.shape) continue;
          seen[nextIndex] = true;
          stack.add(Coordinate(row: nextRow, column: nextColumn));
        }
      }
      sizes.add(size);
    }
  }
  return sizes;
}

bool _plantNearGroup(
  Pcg32 rng,
  List<List<Piece?>> cells,
  Set<String> blockedKeys,
  Shape shape, {
  required WomboRulesetConfig config,
  int? preferredQuadrant,
}) {
  for (var attempt = 0; attempt < 24; attempt++) {
    final template =
        _womboNearGroupTemplates[rng.randBound(
          _womboNearGroupTemplates.length,
        )];
    final originRow = rng.randBound(8);
    final originColumn = rng.randBound(8);
    if (preferredQuadrant != null && attempt < 16) {
      final quadrant = (originRow < 4 ? 0 : 2) + (originColumn < 4 ? 0 : 1);
      if (quadrant != preferredQuadrant) continue;
    }
    final placed = <Coordinate>[];
    var valid = true;
    for (final delta in template) {
      final row = originRow + delta.$1;
      final column = originColumn + delta.$2;
      if (row < 0 || column < 0 || row > 7 || column > 7) {
        valid = false;
        break;
      }
      if (blockedKeys.contains('$row,$column') || cells[row][column] != null) {
        valid = false;
        break;
      }
      placed.add(Coordinate(row: row, column: column));
    }
    if (!valid) continue;
    for (final cell in placed) {
      cells[cell.row][cell.column] = Piece(
        shape: shape,
        direction: Direction.values[rng.randBound(4)],
      );
    }
    final grouped = scanWomboGroups(cells, config: config).foundGroup;
    final hasGap = _groupHasEmptyNeighbor(cells, blockedKeys, placed);
    if (grouped || !hasGap) {
      for (final cell in placed) {
        cells[cell.row][cell.column] = null;
      }
      continue;
    }
    return true;
  }
  return false;
}

bool _groupHasEmptyNeighbor(
  List<List<Piece?>> cells,
  Set<String> blockedKeys,
  List<Coordinate> group,
) {
  const deltas = [(-1, 0), (0, 1), (1, 0), (0, -1)];
  for (final cell in group) {
    for (final delta in deltas) {
      final row = cell.row + delta.$1;
      final column = cell.column + delta.$2;
      if (row < 0 || column < 0 || row > 7 || column > 7) continue;
      if (blockedKeys.contains('$row,$column')) continue;
      if (cells[row][column] == null) return true;
    }
  }
  return false;
}

bool _fillPairsThenSingles(
  Pcg32 rng,
  List<List<Piece?>> cells,
  Set<String> blockedKeys,
  int remaining,
  List<int> shapeCounts,
  WomboRulesetConfig config,
) {
  if (remaining <= 0) return true;
  final needed = _neededShapes(remaining, shapeCounts);

  var index = 0;
  while (index + 1 < needed.length && needed[index] == needed[index + 1]) {
    if (_plantPair(rng, cells, blockedKeys, needed[index], config)) {
      index += 2;
    } else {
      break;
    }
  }

  final empties = <Coordinate>[
    for (var row = 0; row < 8; row++)
      for (var column = 0; column < 8; column++)
        if (!blockedKeys.contains('$row,$column') && cells[row][column] == null)
          Coordinate(row: row, column: column),
  ];
  _shuffleCoords(rng, empties);

  for (; index < needed.length; index++) {
    final shape = needed[index];
    var placed = false;
    for (final cell in empties) {
      if (cells[cell.row][cell.column] != null) continue;
      cells[cell.row][cell.column] = Piece(
        shape: shape,
        direction: Direction.values[rng.randBound(4)],
      );
      if (scanWomboGroups(cells, config: config).foundGroup) {
        cells[cell.row][cell.column] = null;
        continue;
      }
      placed = true;
      break;
    }
    if (!placed) return false;
  }
  return true;
}

List<Shape> _neededShapes(int remaining, List<int> shapeCounts) {
  final occupiedNow = shapeCounts[0] + shapeCounts[1] + shapeCounts[2];
  final targetTotal = occupiedNow + remaining;
  final base = targetTotal ~/ 3;
  final extra = targetTotal % 3;
  final needed = <Shape>[];
  for (var i = 0; i < 3; i++) {
    final want = base + (i < extra ? 1 : 0);
    for (var n = shapeCounts[i]; n < want; n++) {
      needed.add(Shape.values[i]);
    }
  }
  while (needed.length < remaining) {
    needed.add(Shape.values[needed.length % 3]);
  }
  if (needed.length > remaining) {
    needed.removeRange(remaining, needed.length);
  }
  needed.sort((a, b) => a.index.compareTo(b.index));
  return needed;
}

bool _plantPair(
  Pcg32 rng,
  List<List<Piece?>> cells,
  Set<String> blockedKeys,
  Shape shape,
  WomboRulesetConfig config,
) {
  for (var attempt = 0; attempt < 16; attempt++) {
    final row = rng.randBound(8);
    final column = rng.randBound(8);
    final horizontal = rng.randBound(2) == 0;
    final nextRow = horizontal ? row : row + 1;
    final nextColumn = horizontal ? column + 1 : column;
    if (nextRow > 7 || nextColumn > 7) continue;
    if (blockedKeys.contains('$row,$column') ||
        blockedKeys.contains('$nextRow,$nextColumn')) {
      continue;
    }
    if (cells[row][column] != null || cells[nextRow][nextColumn] != null) {
      continue;
    }
    cells[row][column] = Piece(
      shape: shape,
      direction: Direction.values[rng.randBound(4)],
    );
    cells[nextRow][nextColumn] = Piece(
      shape: shape,
      direction: Direction.values[rng.randBound(4)],
    );
    if (scanWomboGroups(cells, config: config).foundGroup) {
      cells[row][column] = null;
      cells[nextRow][nextColumn] = null;
      continue;
    }
    return true;
  }
  return false;
}

void _assignShiftDirections(List<List<Piece?>> cells, Set<String> blockedKeys) {
  const deltas = [(-1, 0), (0, 1), (1, 0), (0, -1)];
  for (var row = 0; row < 8; row++) {
    for (var column = 0; column < 8; column++) {
      final piece = cells[row][column];
      if (piece == null) continue;
      var bestDir = piece.direction;
      var bestScore = -1;
      for (var d = 0; d < 4; d++) {
        final nextRow = row + deltas[d].$1;
        final nextColumn = column + deltas[d].$2;
        var score = 0;
        if (nextRow >= 0 &&
            nextColumn >= 0 &&
            nextRow < 8 &&
            nextColumn < 8 &&
            !blockedKeys.contains('$nextRow,$nextColumn') &&
            cells[nextRow][nextColumn] == null) {
          score += 1;
          for (final delta in deltas) {
            final lookRow = nextRow + delta.$1;
            final lookColumn = nextColumn + delta.$2;
            if (lookRow < 0 ||
                lookColumn < 0 ||
                lookRow > 7 ||
                lookColumn > 7) {
              continue;
            }
            if (cells[lookRow][lookColumn]?.shape == piece.shape) score += 3;
          }
        }
        if (score > bestScore) {
          bestScore = score;
          bestDir = Direction.values[d];
        }
      }
      cells[row][column] = Piece(shape: piece.shape, direction: bestDir);
    }
  }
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

void _shuffleCoords(Pcg32 rng, List<Coordinate> items) {
  for (var i = items.length - 1; i > 0; i--) {
    final j = rng.randBound(i + 1);
    final tmp = items[i];
    items[i] = items[j];
    items[j] = tmp;
  }
}

/// Swap occupied cells when the swap raises same-shape adjacency and does not
/// create a starting 4+ group. Global shape counts stay balanced.
void _clusterSameShapes(
  Pcg32 rng,
  List<List<Piece?>> cells,
  WomboRulesetConfig config,
) {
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
        !scanWomboGroups(cells, config: config).foundGroup &&
        _opportunityScore(cells) > before;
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

/// Independent refill batch, matching the TypeScript domain and big-endian
/// seed derivation. The initial 99 pieces remain the historical prefix.
List<Piece> womboRefillBatch(int seed, int batchIndex) {
  if (seed < 0 ||
      seed > 0xffffffff ||
      batchIndex < 1 ||
      batchIndex > 9007199254740991) {
    throw ArgumentError('invalid_wombo_refill_index');
  }
  final digest = sha256
      .convert(utf8.encode('pzd.wombo.offer.refill.v1:$seed:$batchIndex'))
      .bytes;
  final batchSeed = ByteData.sublistView(Uint8List.fromList(digest))
      .getUint32(0, Endian.big);
  return List<Piece>.unmodifiable(
    womboOfferStream(batchSeed, count: WomboPlayableCandidate.futurePieceCount),
  );
}
