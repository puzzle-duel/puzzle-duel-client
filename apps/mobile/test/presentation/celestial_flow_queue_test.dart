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
      expect(tester.getCenter(nearest).dy, greaterThan(tester.getCenter(furthest).dy));
      expect(tester.getSize(nearest).width, greaterThan(tester.getSize(furthest).width));
      expect(tester.takeException(), isNull);
    }
  });
}
