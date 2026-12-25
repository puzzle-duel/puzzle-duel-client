import 'package:puzzle_duel_rules/celestial_flow.dart';
import 'package:test/test.dart';

List<int> row(int size, int id) => List<int>.filled(size, id);

CelestialFlowState<int> initial(int size) => CelestialFlowState(
  board: List.generate(size, (i) => row(size, i)),
  queue: List.generate(4, (i) => row(size, 100 + i)),
  nextRowIndex: 4,
);

void main() {
  for (final size in [5, 6, 7, 8]) {
    for (final count in [0, 1, 3, 5, 8]) {
      test('$size x $size: $count combos transport exactly $count rows', () {
        final before = initial(size);
        final calls = <int>[];
        final result = advanceCelestialFlow(
          state: before,
          comboCount: count,
          rowSource: (index) {
            calls.add(index);
            return row(size, 100 + index);
          },
        );
        expect(result.steps, hasLength(count));
        expect(calls, List.generate(count, (i) => 4 + i));
        expect(result.state.nextRowIndex, 4 + count);
        expect(result.state.queue, [
          for (var i = count; i < count + 4; i++) row(size, 100 + i),
        ]);
        final expected = [
          for (var i = count - 1; i >= 0; i--) row(size, 100 + i),
          ...before.board,
        ].take(size).toList();
        expect(result.state.board, expected);
        for (var i = 0; i < count; i++) {
          final previous = i == 0 ? before : result.steps[i - 1].after;
          final step = result.steps[i];
          expect(step.entered, previous.queue.first);
          expect(step.exited, previous.board.last);
          expect(step.after.board.first, step.entered);
        }
        expect(before.board, initial(size).board);
        expect(before.queue, initial(size).queue);
        if (count == 0) expect(identical(result.state, before), isTrue);
      });
    }
  }

  test('invalid inputs fail without modifying the original', () {
    final state = initial(5);
    expect(
      () => advanceCelestialFlow(
        state: state,
        comboCount: -1,
        rowSource: (_) => throw StateError('must not run'),
      ),
      throwsArgumentError,
    );
    expect(
      () => advanceCelestialFlow(
        state: state,
        comboCount: 2,
        rowSource: (i) => i == 4 ? row(5, i) : [1],
      ),
      throwsArgumentError,
    );
    expect(state.board, initial(5).board);
    expect(state.queue, initial(5).queue);
    expect(() => state.board.first[0] = 99, throwsUnsupportedError);
    expect(() => state.queue.clear(), throwsUnsupportedError);
  });

  test('opaque obstacle marker travels with its row', () {
    final board = initial(5).board.map((r) => r.toList()).toList();
    board[1][2] = -1;
    final state = CelestialFlowState(
      board: board,
      queue: initial(5).queue,
      nextRowIndex: 4,
    );
    final result = advanceCelestialFlow(
      state: state,
      comboCount: 1,
      rowSource: (index) => row(5, index),
    );
    expect(result.state.board[2][2], -1);
    expect(state.board[1][2], -1);
  });

  test('generator deterministic, bounded density, no horizontal triples', () {
    for (final size in [5, 6, 7, 8]) {
      for (var seed = 0; seed < 20; seed++) {
        for (var index = 0; index < 20; index++) {
          final a = generateCelestialFlowRow(
            seed: seed,
            rowIndex: index,
            boardSize: size,
          );
          final b = generateCelestialFlowRow(
            seed: seed,
            rowIndex: index,
            boardSize: size,
          );
          expect(a, b);
          expect(a, hasLength(size));
          expect(
            a.whereType<Object>().length,
            inInclusiveRange(size - 2, size - 1),
          );
          for (var c = 2; c < size; c++) {
            final shape = a[c]?.shape;
            expect(
              shape != null &&
                  a[c - 1]?.shape == shape &&
                  a[c - 2]?.shape == shape,
              isFalse,
            );
          }
        }
      }
    }
  });
}
