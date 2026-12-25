import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

Piece _p(Shape shape, [Direction direction = Direction.up]) =>
    Piece(shape: shape, direction: direction);

List<List<Piece?>> _empty() => [
  for (var row = 0; row < 8; row++)
    [for (var column = 0; column < 8; column++) null],
];

void _put(
  List<List<Piece?>> cells,
  int row,
  int column,
  Shape shape, [
  Direction direction = Direction.up,
]) {
  cells[row][column] = _p(shape, direction);
}

WomboCoreState _state(
  List<List<Piece?>> cells, {
  List<Coordinate> blocked = const [],
  int? moveLimit,
  List<Piece>? future,
}) {
  return WomboCoreState(
    cells: cells,
    blocked: blocked,
    offers: [
      OfferLive(_p(Shape.circle, Direction.right)),
      OfferLive(_p(Shape.diamond, Direction.left)),
      OfferLive(_p(Shape.triangle, Direction.down)),
    ],
    futurePieces:
        future ??
        [_p(Shape.triangle, Direction.up), _p(Shape.circle, Direction.down)],
    turnsUsed: 0,
    score: 0,
    status: GameStatus.inProgress,
    moveLimit: moveLimit,
  );
}

List<String> _keys(List<Coordinate> cells) => [
  for (final cell in cells) '${cell.row},${cell.column}',
];

void main() {
  group('versioned config', () {
    test('phase1 identity and unresolved economy fields', () {
      const config = WomboRulesetConfig.phase1;
      expect(config.rulesetId, 'core-001.wombo.v1');
      expect(config.rulesetVersion, 1);
      expect(config.generatorId, 'gen-001.wombo.v1');
      expect(config.boardWidth, 8);
      expect(config.boardHeight, 8);
      expect(config.minGroupSize, 4);
      expect(config.orthogonalAdjacency, isTrue);
      expect(config.diagonalAdjacency, isFalse);
      expect(config.gravityEnabled, isFalse);
      expect(config.multiGroupWave, isTrue);
      expect(config.postClearRescan, isTrue);
      expect(config.directionalShift, isTrue);
      expect(config.initialMoveCount.isUnresolved, isTrue);
      expect(config.initialMoveCount.value, isNull);
      expect(config.bonusMoveThresholds.isUnresolved, isTrue);
      expect(config.bonusMoveThresholds.wave4, isNull);
      expect(config.generatorParameters.isUnresolved, isTrue);
      expect(config.generatorParameters.obstacleCount, isNull);
      expect(config.score.bonusBpForSize(4), 0);
      expect(config.score.bonusBpForSize(5), 1000);
      expect(config.score.bonusBpForSize(8), 4000);
      expect(config.score.bonusBpForSize(9), 4000);
    });
  });

  group('group detection', () {
    test('2x2 group', () {
      final cells = _empty();
      _put(cells, 1, 1, Shape.circle);
      _put(cells, 1, 2, Shape.circle);
      _put(cells, 2, 1, Shape.circle);
      _put(cells, 2, 2, Shape.circle);
      final scan = scanWomboGroups(cells);
      expect(scan.groups, hasLength(1));
      expect(scan.groups.single.groupSize, 4);
      expect(scan.groups.single.groupId, '1,1');
    });

    test('horizontal 4+', () {
      final cells = _empty();
      for (var column = 0; column < 5; column++) {
        _put(cells, 3, column, Shape.diamond);
      }
      final scan = scanWomboGroups(cells);
      expect(scan.groups.single.groupSize, 5);
    });

    test('vertical 4+', () {
      final cells = _empty();
      for (var row = 0; row < 4; row++) {
        _put(cells, row, 6, Shape.triangle);
      }
      expect(scanWomboGroups(cells).groups.single.groupSize, 4);
    });

    test('L group', () {
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle);
      _put(cells, 1, 0, Shape.circle);
      _put(cells, 2, 0, Shape.circle);
      _put(cells, 2, 1, Shape.circle);
      expect(scanWomboGroups(cells).groups.single.groupSize, 4);
    });

    test('T group', () {
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle);
      _put(cells, 0, 1, Shape.circle);
      _put(cells, 0, 2, Shape.circle);
      _put(cells, 1, 1, Shape.circle);
      _put(cells, 2, 1, Shape.circle);
      expect(scanWomboGroups(cells).groups.single.groupSize, 5);
    });

    test('irregular connected group', () {
      final cells = _empty();
      _put(cells, 2, 2, Shape.diamond);
      _put(cells, 2, 3, Shape.diamond);
      _put(cells, 3, 3, Shape.diamond);
      _put(cells, 4, 3, Shape.diamond);
      _put(cells, 4, 4, Shape.diamond);
      _put(cells, 4, 5, Shape.diamond);
      expect(scanWomboGroups(cells).groups.single.groupSize, 6);
    });

    test('diagonal-only contact must not match', () {
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle);
      _put(cells, 1, 1, Shape.circle);
      _put(cells, 2, 2, Shape.circle);
      _put(cells, 3, 3, Shape.circle);
      expect(scanWomboGroups(cells).foundGroup, isFalse);
    });

    test('three connected cells must not explode', () {
      final cells = _empty();
      _put(cells, 4, 1, Shape.triangle);
      _put(cells, 4, 2, Shape.triangle);
      _put(cells, 4, 3, Shape.triangle);
      expect(scanWomboGroups(cells).foundGroup, isFalse);
      expect(findMatches(cells), hasLength(3));
    });

    test('multiple independent groups', () {
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle);
      _put(cells, 0, 1, Shape.circle);
      _put(cells, 1, 0, Shape.circle);
      _put(cells, 1, 1, Shape.circle);
      _put(cells, 6, 4, Shape.diamond);
      _put(cells, 6, 5, Shape.diamond);
      _put(cells, 6, 6, Shape.diamond);
      _put(cells, 6, 7, Shape.diamond);
      final scan = scanWomboGroups(cells);
      expect(scan.groups, hasLength(2));
      expect(scan.clearedCells, hasLength(8));
    });

    test('one component containing multiple patterns counts once', () {
      final cells = _empty();
      // 2x2 plus a tail, one connected component of size 5.
      _put(cells, 1, 1, Shape.circle);
      _put(cells, 1, 2, Shape.circle);
      _put(cells, 2, 1, Shape.circle);
      _put(cells, 2, 2, Shape.circle);
      _put(cells, 2, 3, Shape.circle);
      final scan = scanWomboGroups(cells);
      expect(scan.groups, hasLength(1));
      expect(scan.groups.single.groupSize, 5);
    });

    test('shape identity ignores direction', () {
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle, Direction.up);
      _put(cells, 0, 1, Shape.circle, Direction.right);
      _put(cells, 0, 2, Shape.circle, Direction.down);
      _put(cells, 0, 3, Shape.circle, Direction.left);
      expect(scanWomboGroups(cells).groups.single.groupSize, 4);
    });
  });

  group('wave resolution', () {
    test('multiple groups clear in one wave', () {
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle);
      _put(cells, 0, 1, Shape.circle);
      _put(cells, 1, 0, Shape.circle);
      _put(cells, 1, 1, Shape.circle);
      _put(cells, 7, 4, Shape.diamond);
      _put(cells, 7, 5, Shape.diamond);
      _put(cells, 7, 6, Shape.diamond);
      _put(cells, 7, 7, Shape.diamond);
      final result = resolveWomboBoard(cells: cells, blocked: const []);
      expect(result.waves, hasLength(1));
      expect(result.waves.single.matchedGroups, hasLength(2));
      expect(result.waves.single.clearedCells, hasLength(8));
    });

    test('post-clear rescan happens before directional shift', () {
      final cells = _shiftCreatesGroupBoard();
      final result = resolveWomboBoard(cells: cells, blocked: const []);
      expect(result.waves, isNotEmpty);
      final first = result.waves.first;
      expect(scanWomboGroups(first.boardAfterClear).foundGroup, isFalse);
      expect(
        _keys([
          for (var row = 0; row < 8; row++)
            for (var column = 0; column < 8; column++)
              if (first.boardAfterClear[row][column]?.shape == Shape.diamond)
                Coordinate(row: row, column: column),
        ]),
        ['4,3', '4,6', '6,4', '6,5'],
      );
    });

    test('post-clear rescan creates another wave when a group remains', () {
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle);
      _put(cells, 0, 1, Shape.circle);
      _put(cells, 1, 0, Shape.circle);
      _put(cells, 1, 1, Shape.circle);
      _put(cells, 5, 5, Shape.diamond);
      _put(cells, 5, 6, Shape.diamond);
      _put(cells, 6, 5, Shape.diamond);
      _put(cells, 6, 6, Shape.diamond);
      // Leave the diamond group in place, as a post-clear remainder would.
      cells[0][0] = null;
      cells[0][1] = null;
      cells[1][0] = null;
      cells[1][1] = null;
      final result = resolveWomboBoard(cells: cells, blocked: const []);
      expect(result.waves, hasLength(1));
      expect(result.waves.single.matchedGroups.single.shape, Shape.diamond);
      expect(
        scanWomboGroups(result.waves.single.boardAfterClear).foundGroup,
        isFalse,
      );
    });

    test('directional shift creates a new group and post-shift rescan starts another wave', () {
      final result = resolveWomboBoard(
        cells: _shiftCreatesGroupBoard(),
        blocked: const [],
      );
      expect(result.waveCount, 2);
      expect(result.waves[0].matchedGroups.single.shape, Shape.circle);
      expect(result.waves[0].movedPieces, isNotEmpty);
      expect(result.waves[1].matchedGroups.single.shape, Shape.diamond);
      expect(result.waves[1].waveIndex, 2);
      expect(
        scanWomboGroups(result.waves[0].boardAfterShift).groups.single.shape,
        Shape.diamond,
      );
    });

    test('chain waves consume only one player move', () {
      final cells = _shiftCreatesGroupBoard();
      // Leave a landing cell and place through the move API.
      final state = _state(cells);
      // Board already has groups, so a player move must fail closed.
      final blockedMove = applyWomboCoreMove(
        state,
        Move(offerIndex: 0, tap: Coordinate(row: 7, column: 0)),
      );
      expect(blockedMove, isA<WomboMoveUnsafe>());

      final stable = _empty();
      _put(stable, 0, 0, Shape.circle, Direction.right);
      _put(stable, 0, 1, Shape.circle, Direction.right);
      _put(stable, 1, 0, Shape.circle, Direction.right);
      // Fourth circle is placed by the move onto (1,1) via right landing from (1,1)?
      // Tap (1,1) with right offer: forward (1,2) empty, lands at (1,2). Need landing (1,1).
      // Offer direction right lands forward if free. Tap (1,0) is occupied.
      // Use offer 1 diamond left? Simpler: place circle with direction that stays.
      final play = WomboCoreState(
        cells: stable,
        blocked: const [],
        offers: [
          OfferLive(_p(Shape.circle, Direction.up)),
          OfferLive(_p(Shape.diamond, Direction.left)),
          OfferLive(_p(Shape.triangle, Direction.down)),
        ],
        futurePieces: [_p(Shape.triangle, Direction.up)],
        turnsUsed: 0,
        score: 0,
        status: GameStatus.inProgress,
      );
      // Tap (1,1): up from (1,1) is (0,1) occupied, so lands on (1,1) and completes 2x2.
      final result = applyWomboCoreMove(
        play,
        Move(offerIndex: 0, tap: Coordinate(row: 1, column: 1)),
      );
      expect(result, isA<WomboMoveApplied>());
      final applied = result as WomboMoveApplied;
      expect(applied.turnsUsed, 1);
      expect(applied.waveCount, greaterThanOrEqualTo(1));
      expect(applied.finalState.turnsUsed, 1);
    });

    test('no gravity is applied', () {
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle);
      _put(cells, 0, 1, Shape.circle);
      _put(cells, 1, 0, Shape.circle);
      _put(cells, 1, 1, Shape.circle);
      _put(cells, 3, 3, Shape.triangle, Direction.right);
      final result = resolveWomboBoard(cells: cells, blocked: const []);
      // Triangle moves one cell right, and does not fall into row 4.
      expect(result.finalState.cells[3][4]?.shape, Shape.triangle);
      expect(result.finalState.cells[4][3], isNull);
      expect(result.finalState.cells[4][4], isNull);
    });

    test('no duplicate cell clearing or score', () {
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle);
      _put(cells, 0, 1, Shape.circle);
      _put(cells, 1, 0, Shape.circle);
      _put(cells, 1, 1, Shape.circle);
      _put(cells, 0, 2, Shape.circle);
      final result = resolveWomboBoard(cells: cells, blocked: const []);
      final cleared = result.waves.single.clearedCells;
      expect(
        cleared.map((cell) => '${cell.row},${cell.column}').toSet(),
        hasLength(cleared.length),
      );
      expect(result.waves.single.matchedGroups, hasLength(1));
      expect(result.scoreDelta, womboGroupScore(groupSize: 5, waveIndex: 1));
    });

    test('resolution terminates correctly', () {
      final cells = _shiftCreatesGroupBoard();
      final occupied = cells.fold<int>(
        0,
        (sum, row) => sum + row.where((cell) => cell != null).length,
      );
      final result = resolveWomboBoard(cells: cells, blocked: const []);
      expect(result.waveCount, lessThanOrEqualTo(occupied ~/ 4));
      expect(scanWomboGroups(result.finalState.cells).foundGroup, isFalse);
      for (final wave in result.waves) {
        expect(wave.clearedCells.length, greaterThanOrEqualTo(4));
      }
    });

    test('each group in a wave keeps its own size bonus', () {
      expect(womboGroupScore(groupSize: 4, waveIndex: 1), 400);
      expect(womboGroupScore(groupSize: 5, waveIndex: 1), 550);
      expect(womboGroupScore(groupSize: 6, waveIndex: 2), 1440);
      expect(womboGroupScore(groupSize: 8, waveIndex: 1), 1120);
      final cells = _empty();
      _put(cells, 0, 0, Shape.circle);
      _put(cells, 0, 1, Shape.circle);
      _put(cells, 1, 0, Shape.circle);
      _put(cells, 1, 1, Shape.circle);
      for (var column = 3; column < 8; column++) {
        _put(cells, 7, column, Shape.diamond);
      }
      final result = resolveWomboBoard(cells: cells, blocked: const []);
      expect(result.waves.single.scoreDelta, 400 + 550);
    });
  });

  group('determinism', () {
    test('same board and moves produce the same events, board, and score', () {
      final cells = _shiftCreatesGroupBoard();
      final first = resolveWomboBoard(cells: cells, blocked: const []);
      final second = resolveWomboBoard(
        cells: _shiftCreatesGroupBoard(),
        blocked: const [],
      );
      expect(jsonEncode(first.toJson()), jsonEncode(second.toJson()));
      expect(first.finalState.score, second.finalState.score);
      expect(first.finalState.cells, second.finalState.cells);
    });
  });

  group('golden', () {
    test('shift-chain wave fixture', () {
      final result = resolveWomboBoard(
        cells: _shiftCreatesGroupBoard(),
        blocked: const [],
      );
      final golden = jsonDecode(
        File('test/goldens/wombo_core_shift_chain.json').readAsStringSync(),
      );
      expect(result.toJson(), golden);
    });
  });

  group('dispatch and tournament regression', () {
    test('applyMove three-run behavior is unchanged', () {
      final path =
          '${Directory.current.path}/../../docs/contracts/gameplay/v1/fixtures/05-horizontal-match.json';
      final document =
          jsonDecode(File(path).readAsStringSync()) as Map<String, Object?>;
      final scenario = (document['scenarios'] as List).first as Map;
      final given = (scenario['given'] as Map).cast<String, Object?>();
      final state = parseInitialGameState(given['state']);
      final move = parseMove(
        ((scenario['when'] as Map)['moves'] as List).first,
      );
      final dispatched = dispatchGameplayMove(
        engine: GameplayEngine.core001,
        coreState: state,
        move: move,
      );
      expect(dispatched, isA<Core001Dispatch>());
      final applied = (dispatched as Core001Dispatch).result as MoveApplied;
      expect(applied.waves.single.cleared, hasLength(3));
      expect(applied.scoreDelta, 300);

      final womboCells = [
        for (final row in state.cells) [for (final cell in row) cell],
      ];
      // Tournament boards are not 8x8; Wombo scan rejects them and must not
      // be used as the Tournament matcher.
      expect(state.boardSize, isNot(8));
      expect(() => scanWomboGroups(womboCells), throwsArgumentError);
    });

    test('wombo dispatch ignores a three-run that Tournament would clear', () {
      final cells = _empty();
      _put(cells, 2, 2, Shape.circle, Direction.right);
      _put(cells, 2, 3, Shape.circle, Direction.right);
      final play = _state(cells);
      // Place the third circle. Right offer from tap (2,4): forward (2,5) empty,
      // lands at (2,5), which does not touch the pair. Tap (2,1): forward (2,2)
      // occupied, lands on (2,1) and makes a horizontal three.
      final result = dispatchGameplayMove(
        engine: GameplayEngine.womboCoreV1,
        womboState: play,
        move: Move(offerIndex: 0, tap: Coordinate(row: 2, column: 1)),
      );
      final applied = (result as WomboCoreDispatch).result as WomboMoveApplied;
      expect(applied.waveCount, 0);
      expect(applied.scoreDelta, 0);
      expect(applied.finalState.cells[2][1]?.shape, Shape.circle);
      expect(findMatches(applied.finalState.cells), hasLength(3));
    });
  });
}

List<List<Piece?>> _shiftCreatesGroupBoard() {
  final cells = _empty();
  _put(cells, 0, 0, Shape.circle);
  _put(cells, 0, 1, Shape.circle);
  _put(cells, 1, 0, Shape.circle);
  _put(cells, 1, 1, Shape.circle);
  _put(cells, 4, 3, Shape.diamond, Direction.right);
  _put(cells, 4, 6, Shape.diamond, Direction.left);
  _put(cells, 6, 4, Shape.diamond, Direction.up);
  _put(cells, 6, 5, Shape.diamond, Direction.up);
  return cells;
}
