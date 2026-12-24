import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_flow_queue.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  testWidgets('queue is ordered nearest last and fits all board sizes', (
    tester,
  ) async {
    for (final size in [5, 6, 7]) {
      final rows = [
        for (var index = 0; index < 4; index++)
          generateCelestialFlowRow(seed: 11, rowIndex: index, boardSize: size),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox(
              width: 280,
              height: 88,
              child: CelestialFlowQueue(
                rows: rows,
                boardSide: 280,
                turkish: true,
              ),
            ),
          ),
        ),
      );
      final nearest = find.byKey(const ValueKey('celestial-queue-0'));
      final furthest = find.byKey(const ValueKey('celestial-queue-3'));
      expect(nearest, findsOneWidget);
      expect(furthest, findsOneWidget);
      expect(
        tester.getCenter(nearest).dy,
        greaterThan(tester.getCenter(furthest).dy),
      );
      expect(
        tester.getSize(nearest).width,
        greaterThan(tester.getSize(furthest).width),
      );
      for (var row = 0; row < 4; row++) {
        final rowSize = tester.getSize(
          find.byKey(ValueKey('celestial-queue-$row')),
        );
        for (var col = 0; col < size; col++) {
          final cell = tester.getSize(
            find.byKey(ValueKey('celestial-cell-$row-$col')),
          );
          expect(cell.width, closeTo(cell.height, 0.001));
          expect(rowSize.height, closeTo(cell.height * 0.75, 0.001));
        }
      }
      expect(tester.takeException(), isNull);
    }
  });

  test('approved depth curve matches the square-root reference', () {
    expect(CelestialFlowQueue.depthCurve(0), 0);
    expect(CelestialFlowQueue.depthCurve(1), 1);
    expect(CelestialFlowQueue.depthCurve(0.5), closeTo(0.8660254, 0.0001));
    expect(CelestialFlowQueue.curveStrength, 9);
    expect(CelestialFlowQueue.curvedDepth(0.5), greaterThan(0.5));
    expect(
      CelestialFlowQueue.curvedDepth(0.5),
      lessThan(CelestialFlowQueue.depthCurve(0.5)),
    );
  });

  testWidgets('queued rows stay straight, ordered, and overlapping', (
    tester,
  ) async {
    final rows = [
      for (var index = 0; index < 4; index++)
        generateCelestialFlowRow(seed: 11, rowIndex: index, boardSize: 6),
    ];
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 280,
            height: 120,
            child: CelestialFlowQueue(
              rows: rows,
              boardSide: 280,
              turkish: false,
            ),
          ),
        ),
      ),
    );
    for (var row = 0; row < 4; row++) {
      final first = tester.getCenter(
        find.byKey(ValueKey('celestial-cell-$row-0')),
      );
      for (var col = 1; col < 6; col++) {
        final cell = tester.getCenter(
          find.byKey(ValueKey('celestial-cell-$row-$col')),
        );
        expect(cell.dy, closeTo(first.dy, 0.5));
      }
    }
    for (var row = 0; row < 3; row++) {
      final nearer = tester.getRect(
        find.byKey(ValueKey('celestial-queue-$row')),
      );
      final farther = tester.getRect(
        find.byKey(ValueKey('celestial-queue-${row + 1}')),
      );
      expect(nearer.top, greaterThan(farther.top));
      expect(nearer.top, lessThan(farther.bottom - 1));
    }
    expect(find.byKey(const ValueKey('celestial-queue-4')), findsNothing);
  });
}
