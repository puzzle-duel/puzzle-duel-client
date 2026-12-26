import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:test/test.dart';

const piece = Piece(shape: Shape.circle, direction: Direction.up);

List<List<Piece?>> emptyBoard() => [
  for (var row = 0; row < 8; row++) List<Piece?>.filled(8, null),
];

void main() {
  final config = WomboPlayableCandidate.hybridRulesetFor(
    WomboPlayableCandidate.uatProfile,
  );

  test(
    'v2 adds straight triples but never enables L triples or diagonal runs',
    () {
      final cells = emptyBoard();
      cells[0][0] = piece;
      cells[0][1] = piece;
      cells[0][2] = piece;
      expect(scanWomboGroups(cells).foundGroup, isFalse);
      final scan = scanWomboGroups(cells, config: config);
      expect(scan.groups.single.groupSize, 3);
      expect(womboGroupScore(groupSize: 3, waveIndex: 1, config: config), 300);

      cells[0][2] = null;
      cells[1][1] = piece;
      expect(scanWomboGroups(cells, config: config).foundGroup, isFalse);
      cells[1][0] = piece;
      expect(scanWomboGroups(cells, config: config).groups.single.groupSize, 4);

      final diagonal = emptyBoard();
      for (var i = 0; i < 4; i++) {
        diagonal[i][i] = piece;
      }
      expect(scanWomboGroups(diagonal, config: config).foundGroup, isFalse);
    },
  );

  test('overlapping line and connected group score once, same shape only', () {
    final cells = emptyBoard();
    for (var i = 0; i < 3; i++) {
      cells[0][i] = piece;
    }
    cells[1][1] = piece;
    cells[2][1] = piece;
    final scan = scanWomboGroups(cells, config: config);
    expect(scan.groups, hasLength(1));
    expect(scan.clearedCells, hasLength(5));
    expect(
      womboWaveScore(groups: scan.groups, waveIndex: 1, config: config),
      550,
    );
  });

  test('hybrid generator preserves density and yields four 8-wide rows', () {
    for (var seed = 0; seed < 10; seed++) {
      final state = startWomboCelestialPlay(
        seed,
        profile: WomboPlayableCandidate.uatProfile,
      );
      final board = state.play.board;
      expect(board.config.rulesetId, kWomboHybridRulesetId);
      expect(
        board.cells.expand((row) => row).whereType<Piece>(),
        hasLength(42),
      );
      expect(board.blocked, hasLength(4));
      expect(scanWomboGroups(board.cells, config: config).foundGroup, isFalse);
      expect(state.queue, hasLength(kCelestialQueueDepth));
      expect(state.queue.every((row) => row.length == 8), isTrue);
      expect(
        state.queue,
        startWomboCelestialPlay(
          seed,
          profile: WomboPlayableCandidate.uatProfile,
        ).queue,
      );
    }
  });

  test('one player move can enter rows; exact score and terminal settle', () {
    WomboCelestialMove? result;
    WomboCelestialState? before;
    outer:
    for (var seed = 0; seed < 10; seed++) {
      final state = startWomboCelestialPlay(
        seed,
        profile: WomboPlayableCandidate.uatProfile,
      );
      for (var slot = 0; slot < 3; slot++) {
        for (var row = 0; row < 8; row++) {
          for (var column = 0; column < 8; column++) {
            final candidate = applyWomboCelestialMove(
              state,
              Move(
                offerIndex: slot,
                tap: Coordinate(row: row, column: column),
              ),
            );
            if (candidate.result is WomboPlayMoveApplied &&
                candidate.flowSteps.isNotEmpty) {
              before = state;
              result = candidate;
              break outer;
            }
          }
        }
      }
    }
    expect(result, isNotNull);
    final flow = result!;
    final original = before!;
    final applied = flow.result as WomboPlayMoveApplied;
    expect(flow.state.play.board.turnsUsed, original.play.board.turnsUsed + 1);
    expect(
      flow.state.nextRowIndex,
      original.nextRowIndex + flow.flowSteps.length,
    );
    expect(flow.state.queue, hasLength(kCelestialQueueDepth));
    expect(
      applied.core.waves.fold<int>(0, (sum, wave) => sum + wave.scoreDelta),
      applied.core.scoreDelta,
    );
    expect(
      applied.play.board.score,
      original.play.board.score + applied.core.scoreDelta,
    );
    expect(
      scanWomboGroups(applied.play.board.cells, config: config).foundGroup,
      isFalse,
    );
    expect(
      flow.flowSteps.first.entered.map((cell) => cell.piece).toList(),
      original.queue.first,
    );
    expect(original.nextRowIndex, kCelestialQueueDepth);
  });
}
