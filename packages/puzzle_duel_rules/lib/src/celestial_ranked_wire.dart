part of '../puzzle_duel_rules.dart';

/// Presentation-only ranked contract. The server hash is an opaque checkpoint
/// token: this public envelope deliberately omits private supply and seed.
const kCelestialRankedRules = 'core-001.v3.celestial-flow.v1';
const kCelestialRankedGenerator = 'gen-001.tournament.celestial-flow.v1';
const kCelestialRankedBalance = 'tournament.celestial-flow.balance.v1';
const kCelestialRankedPresentation = 'celestial-flow.presentation.v1';
const kFinalCelestialRankedRules = 'core-001.v3.celestial-flow.geometric.v2';
const kFinalCelestialRankedGenerator =
    'gen-001.tournament.celestial-flow.geometric.v2';
const kFinalCelestialRankedBalance =
    'tournament.celestial-flow.balance.geometric.v2';
const kFinalCelestialRankedPresentation =
    'celestial-flow.presentation.geometric.v2';

// Explicit candidate receipt identity. Never accepted by legacy live dispatch.
const kSharedPatternCelestialRankedRules =
    'core-001.v3.celestial-flow.geometric.candidate.v1';
const kSharedPatternCelestialRankedGenerator =
    'gen-001.tournament.celestial-flow.geometric.candidate.v1';
const kSharedPatternCelestialRankedPresentation =
    'celestial-flow.presentation.geometric.candidate.v1';

Never _rankedWireFail() =>
    throw const FormatException('invalid_celestial_ranked_wire');

Map<String, Object?> _rankedWireObject(Object? raw, Set<String> keys) {
  final map = _map(raw);
  if (map == null ||
      map.length != keys.length ||
      !keys.every(map.containsKey)) {
    _rankedWireFail();
  }
  return map;
}

int _rankedWireInt(Object? raw, int min, int max) {
  if (raw is! int || raw < min || raw > max) _rankedWireFail();
  return raw;
}

String _rankedWireHash(Object? raw) {
  if (raw is! String || !RegExp(r'^[a-f0-9]{64}$').hasMatch(raw)) {
    _rankedWireFail();
  }
  return raw;
}

List<Piece?> _rankedWireRow(Object? raw, int size) {
  if (raw is! List || raw.length != size) _rankedWireFail();
  return List.unmodifiable([
    for (final item in raw) item == null ? null : parsePiece(item),
  ]);
}

List<List<Piece?>> _rankedWirePreview(Object? raw, int size) {
  if (raw is! List || raw.length != kCelestialQueueDepth) _rankedWireFail();
  return List.unmodifiable([for (final row in raw) _rankedWireRow(row, size)]);
}

bool _rankedWireRowEqual(List<Piece?> a, List<Piece?> b) =>
    a.length == b.length &&
    List.generate(a.length, (i) => a[i] == b[i]).every((v) => v);

bool _rankedWireRowsEqual(List<List<Piece?>> a, List<List<Piece?>> b) =>
    a.length == b.length &&
    List.generate(
      a.length,
      (i) => _rankedWireRowEqual(a[i], b[i]),
    ).every((v) => v);

Coordinate _rankedEventCoordinate(Object? raw, int size) {
  final map = _rankedWireObject(raw, {'row', 'column'});
  return Coordinate(
    row: _rankedWireInt(map['row'], 0, size - 1),
    column: _rankedWireInt(map['column'], 0, size - 1),
  );
}

List<Coordinate> _rankedEventCoordinates(Object? raw, int size) {
  if (raw is! List || raw.length > size * size) _rankedWireFail();
  return [for (final item in raw) _rankedEventCoordinate(item, size)];
}

final class CelestialRankedPublicBoard {
  const CelestialRankedPublicBoard._(
    this.board,
    this.cursor,
    this.preview,
    this.planDigest,
    this.stateHash,
    this._sharedPattern,
    this._finalPattern,
  );
  final GameState board;
  final int cursor;
  final List<List<Piece?>> preview;
  final String planDigest;
  final String stateHash;
  final bool _sharedPattern;
  final bool _finalPattern;
}

CelestialRankedPublicBoard parseCelestialRankedPublicBoard(Object? raw) =>
    _parseCelestialRankedPublicBoard(
      raw,
      sharedPattern: false,
      finalPattern: raw is Map && raw['contract'] == kFinalCelestialRankedRules,
    );

/// Explicit offline candidate entry. The active ranked parser remains pinned
/// to the legacy wire identity until replay and fairness gates are approved.
CelestialRankedPublicBoard parseSharedPatternCelestialRankedPublicBoard(
  Object? raw,
) => _parseCelestialRankedPublicBoard(raw, sharedPattern: true);

CelestialRankedPublicBoard _parseCelestialRankedPublicBoard(
  Object? raw, {
  required bool sharedPattern,
  bool finalPattern = false,
}) {
  final map = _rankedWireObject(raw, {
    'contract',
    'generatorVersion',
    'balanceVersion',
    'rowPlanDigest',
    'cursor',
    'preview',
    'board',
    'stateHash',
  });
  final contract = finalPattern
      ? kFinalCelestialRankedRules
      : sharedPattern
      ? kSharedPatternCelestialRankedRules
      : kCelestialRankedRules;
  final generator = finalPattern
      ? kFinalCelestialRankedGenerator
      : sharedPattern
      ? kSharedPatternCelestialRankedGenerator
      : kCelestialRankedGenerator;
  if (map['contract'] != contract ||
      map['generatorVersion'] != generator ||
      map['balanceVersion'] !=
          (finalPattern
              ? kFinalCelestialRankedBalance
              : kCelestialRankedBalance)) {
    _rankedWireFail();
  }
  final visible = _rankedWireObject(map['board'], {
    'rulesVersion',
    'boardSize',
    'moveLimit',
    'blocked',
    'cells',
    'offers',
    'turnsUsed',
    'score',
    'status',
    'terminalReason',
  });
  final size = _rankedWireInt(visible['boardSize'], 5, 7);
  final budget = switch (size) {
    5 => 15,
    6 => 18,
    _ => 21,
  };
  if (visible['rulesVersion'] != RulesVersion.core001V3.id ||
      visible['moveLimit'] != budget)
    _rankedWireFail();
  final turns = _rankedWireInt(visible['turnsUsed'], 0, budget);
  // Only fixed CORE-001 placeholders for geometry/offer validation.
  // They are not future offers and must never be used to predict a ranked move.
  final placeholders = _tournamentPlaceholders(budget);
  final board = parseGameState({
    ...visible,
    'futurePieces': [
      for (final piece in placeholders.skip(turns)) piece.toJson(),
    ],
  });
  if (finalPattern &&
      (board.blocked.isNotEmpty ||
          scanSharedPatternGroupsV2(board.cells).foundMatch)) {
    _rankedWireFail();
  }
  if (sharedPattern && scanSharedPatternGroups(board.cells).foundMatch) {
    _rankedWireFail();
  }
  final cursor = _rankedWireInt(
    map['cursor'],
    0,
    turns * kCelestialMaxRowsPerTurn,
  );
  return CelestialRankedPublicBoard._(
    board,
    cursor,
    _rankedWirePreview(map['preview'], size),
    _rankedWireHash(map['rowPlanDigest']),
    _rankedWireHash(map['stateHash']),
    sharedPattern,
    finalPattern,
  );
}

/// Validated animation data, never a private ranked engine state.
final class CelestialRankedPresentation implements CelestialFlowPresentation {
  CelestialRankedPresentation._({
    required this.applied,
    required this.beforeHash,
    required this.placedPiece,
    required this.beforeFlow,
    required this.snapshot,
    required List<CelestialFlowStep<CelestialCell>> flowSteps,
    required List<CelestialSeamWave> seamWaves,
  }) : flowSteps = List.unmodifiable(flowSteps),
       seamWaves = List.unmodifiable(seamWaves);

  final MoveApplied applied;
  final String beforeHash;
  final Piece placedPiece;
  @override
  GameState get finalBoard => snapshot.board;
  @override
  final MoveApplied beforeFlow;
  final CelestialRankedPublicBoard snapshot;
  @override
  final List<CelestialFlowStep<CelestialCell>> flowSteps;
  @override
  final List<CelestialSeamWave> seamWaves;
}

/// Verify chronological server events using only revealed rows. Never generate
/// a row or replacement offer. The authoritative board is the sole score source.
/// Failure means the caller must settle to a separately validated server board,
/// without a fabricated success animation.
CelestialRankedPresentation parseCelestialRankedPresentation(
  Object? raw, {
  required CelestialRankedPublicBoard pre,
  required Move move,
  required String expectedAfterHash,
}) => _parseCelestialRankedPresentation(
  raw,
  pre: pre,
  move: move,
  expectedAfterHash: expectedAfterHash,
  sharedPattern: false,
  finalPattern: pre._finalPattern,
);

/// Candidate-only receipt verifier, using the same chronology as legacy
/// ranked play and the approved shared geometric clear operation.
CelestialRankedPresentation parseSharedPatternCelestialRankedPresentation(
  Object? raw, {
  required CelestialRankedPublicBoard pre,
  required Move move,
  required String expectedAfterHash,
}) => _parseCelestialRankedPresentation(
  raw,
  pre: pre,
  move: move,
  expectedAfterHash: expectedAfterHash,
  sharedPattern: true,
);

CelestialRankedPresentation _parseCelestialRankedPresentation(
  Object? raw, {
  required CelestialRankedPublicBoard pre,
  required Move move,
  required String expectedAfterHash,
  required bool sharedPattern,
  bool finalPattern = false,
}) {
  if (pre._sharedPattern != sharedPattern ||
      pre._finalPattern != finalPattern) {
    _rankedWireFail();
  }
  final clear = finalPattern
      ? clearSharedPatternMatchesV2
      : sharedPattern
      ? clearSharedPatternMatches
      : clearMatches;
  final version = finalPattern
      ? kFinalCelestialRankedPresentation
      : sharedPattern
      ? kSharedPatternCelestialRankedPresentation
      : kCelestialRankedPresentation;
  final map = _rankedWireObject(raw, {
    'version',
    'beforeHash',
    'afterHash',
    'placement',
    'comboCount',
    'scoreDelta',
    'events',
    'snapshot',
  });
  final post = _parseCelestialRankedPublicBoard(
    map['snapshot'],
    sharedPattern: sharedPattern,
    finalPattern: finalPattern,
  );
  final original = pre.board;
  final size = original.boardSize;
  if (map['version'] != version ||
      map['beforeHash'] != pre.stateHash ||
      map['afterHash'] != expectedAfterHash ||
      post.stateHash != expectedAfterHash ||
      post.planDigest != pre.planDigest ||
      post.board.boardSize != size ||
      post.board.turnsUsed != original.turnsUsed + 1)
    _rankedWireFail();
  final placement = _rankedWireObject(map['placement'], {
    'offerIndex',
    'tap',
    'landing',
  });
  final placed = applyPlacement(original, move);
  if (placed is! PlacementApplied ||
      placement['offerIndex'] != move.offerIndex ||
      parseCoordinate(placement['tap']) != move.tap ||
      parseCoordinate(placement['landing']) != placed.landing)
    _rankedWireFail();

  var cells = placed.cells;
  var blocked = original.blocked;
  var queue = pre.preview;
  var cursor = pre.cursor;
  var pending = 0;
  var score = 0;
  var combo = 0;
  final waves = <WaveResult>[];
  final baseWaves = <WaveResult>[];
  final steps = <CelestialFlowStep<CelestialCell>>[];
  final seam = <CelestialSeamWave>[];
  final events = map['events'];
  if (events is! List ||
      events.length > kCelestialMaxRowsPerTurn + kCelestialMaxWavesPerTurn) {
    _rankedWireFail();
  }
  List<CelestialCell> wrapRow(List<Piece?> row) => [
    for (final piece in row) CelestialCell(piece: piece),
  ];
  List<List<CelestialCell>> wrapBoard() => [
    for (var r = 0; r < size; r++)
      [
        for (var c = 0; c < size; c++)
          CelestialCell(
            piece: cells[r][c],
            blocked: blocked.any((b) => b.row == r && b.column == c),
          ),
      ],
  ];
  for (final rawEvent in events) {
    if (rawEvent is! Map) _rankedWireFail();
    if (rawEvent['kind'] == 'wave') {
      final event = _rankedWireObject(rawEvent, {
        'kind',
        'rowNumber',
        'wave',
        'matchGroupCount',
      });
      final wave = _rankedWireObject(event['wave'], {
        'wave',
        'cleared',
        'moved',
        'scoreDelta',
      });
      final match = clear(cells);
      final groups = match.matchGroupCount;
      if (!match.foundMatch ||
          groups < 1 ||
          event['rowNumber'] != steps.length ||
          event['matchGroupCount'] != groups ||
          waves.length >= kCelestialMaxWavesPerTurn ||
          wave['wave'] != waves.length + 1 ||
          !_sameCoordinates(
            _rankedEventCoordinates(wave['cleared'], size),
            match.cleared,
          )) {
        _rankedWireFail();
      }
      final shift = applyShift(match.cells, blocked: blocked);
      final moved = wave['moved'];
      if (moved is! List || moved.length != shift.moved.length)
        _rankedWireFail();
      for (var i = 0; i < shift.moved.length; i++) {
        final actual = _rankedWireObject(moved[i], {
          'sourceIndex',
          'from',
          'to',
          'shape',
          'direction',
        });
        final expected = shift.moved[i];
        if (actual['sourceIndex'] != expected.sourceIndex ||
            _rankedEventCoordinate(actual['from'], size) != expected.from ||
            _rankedEventCoordinate(actual['to'], size) != expected.to ||
            actual['shape'] != expected.shape.wire ||
            actual['direction'] != expected.direction.wire)
          _rankedWireFail();
      }
      final delta = match.uniqueClearedCount * 100 * (waves.length + 1);
      if (wave['scoreDelta'] != delta) _rankedWireFail();
      final reward = WaveResult(
        wave: waves.length + 1,
        cleared: match.cleared,
        moved: shift.moved,
        scoreDelta: delta,
        matchGroupCount: groups,
      );
      waves.add(reward);
      if (steps.isEmpty) {
        baseWaves.add(reward);
      } else {
        seam.add(CelestialSeamWave(match, shift, reward, steps.length));
      }
      pending += groups;
      combo += groups;
      score += delta;
      cells = shift.cells;
    } else if (rawEvent['kind'] == 'row') {
      final event = _rankedWireObject(rawEvent, {
        'kind',
        'rowIndex',
        'entered',
        'exited',
        'blockedAfter',
        'preview',
      });
      final entered = _rankedWireRow(event['entered'], size);
      final exited = _rankedWireRow(event['exited'], size);
      final nextQueue = _rankedWirePreview(event['preview'], size);
      if (pending <= 0 ||
          steps.length >= kCelestialMaxRowsPerTurn ||
          clear(cells).foundMatch ||
          event['rowIndex'] != cursor ||
          !_rankedWireRowEqual(entered, queue.first) ||
          !_rankedWireRowEqual(exited, cells.last) ||
          !_rankedWireRowsEqual(
            nextQueue.take(3).toList(),
            queue.skip(1).toList(),
          )) {
        _rankedWireFail();
      }
      final before = wrapBoard();
      pending--;
      cursor++;
      cells = [entered, ...cells.take(size - 1)];
      final nextBlocked = [
        for (final b in blocked)
          if (b.row + 1 < size) Coordinate(row: b.row + 1, column: b.column),
      ];
      if (!_sameCoordinates(
        _rankedEventCoordinates(event['blockedAfter'], size),
        nextBlocked,
      )) {
        _rankedWireFail();
      }
      blocked = nextBlocked;
      queue = nextQueue;
      steps.add(
        CelestialFlowStep(
          entered: wrapRow(entered),
          exited: before.last,
          after: CelestialFlowState(
            board: wrapBoard(),
            queue: queue.map(wrapRow).toList(),
            nextRowIndex: cursor + kCelestialQueueDepth,
          ),
        ),
      );
    } else {
      _rankedWireFail();
    }
    if (steps.length + pending > kCelestialMaxRowsPerTurn) _rankedWireFail();
  }
  if (pending != 0 ||
      combo != steps.length ||
      combo != map['comboCount'] ||
      score != map['scoreDelta'] ||
      original.score + score != post.board.score ||
      cursor != post.cursor ||
      clear(cells).foundMatch ||
      !_rankedWireRowsEqual(cells, post.board.cells) ||
      !_sameCoordinates(blocked, post.board.blocked) ||
      !_rankedWireRowsEqual(queue, post.preview))
    _rankedWireFail();
  for (var i = 0; i < 3; i++) {
    if (i != move.offerIndex && original.offers[i] != post.board.offers[i]) {
      _rankedWireFail();
    }
  }
  final applied = MoveApplied(
    landing: placed.landing,
    turnsUsed: post.board.turnsUsed,
    scoreDelta: score,
    waves: waves,
    finalState: post.board,
  );
  return CelestialRankedPresentation._(
    applied: applied,
    beforeHash: pre.stateHash,
    placedPiece: placed.placedPiece,
    beforeFlow: MoveApplied(
      landing: placed.landing,
      turnsUsed: post.board.turnsUsed,
      scoreDelta: baseWaves.fold(0, (sum, wave) => sum + wave.scoreDelta),
      waves: baseWaves,
      finalState: post.board,
    ),
    snapshot: post,
    flowSteps: steps,
    seamWaves: seam,
  );
}
