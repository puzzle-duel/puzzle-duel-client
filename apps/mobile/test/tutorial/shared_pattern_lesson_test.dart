import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/tutorial/shared_pattern_lesson.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  test('every illustrated example agrees with the shared resolver', () {
    for (final example in sharedPatternExamples) {
      for (final shape in Shape.values) {
        var board = example.board(shapeOverride: shape);
        for (var rotation = 0; rotation < 4; rotation++) {
          for (final variant in [
            board,
            [for (final row in board) row.reversed.toList()],
          ]) {
            final count = variant.expand((row) => row).whereType<Piece>().length;
            expect(
              scanSharedPatternGroupsV2(variant).cleared.length,
              example.clears ? count : 0,
              reason: '${example.id}, $shape, rotation $rotation',
            );
          }
          board = [
            for (var y = 0; y < 5; y++)
              [for (var x = 0; x < 5; x++) board[4 - x][y]],
          ];
        }
      }
    }
  });

  test('first three examples use the requested stone types', () {
    expect(sharedPatternExamples[0].shape, Shape.triangle);
    expect(sharedPatternExamples[1].shape, Shape.circle);
    expect(sharedPatternExamples[2].shape, Shape.diamond);
    for (final example in sharedPatternExamples) {
      expect(
        example.board().expand((row) => row).whereType<Piece>().map(
          (piece) => piece.shape,
        ),
        everyElement(example.shape),
      );
    }
  });

  testWidgets('standalone catalog opens and links to tutorial', (tester) async {
    var tutorialOpened = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showSharedPatternCatalog(
                context,
                turkish: true,
                onTutorial: () => tutorialOpened = true,
              ),
              child: const Text('Help'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Help'));
    await tester.pumpAndSettle();
    expect(find.text('Patlama şekilleri'), findsOneWidget);
    await tester.tap(find.byKey(const Key('pattern-catalog-tutorial')));
    await tester.pumpAndSettle();
    expect(tutorialOpened, isTrue);
  });

  testWidgets('lesson scrolls through all families on a compact viewport', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(24),
            child: SharedPatternLesson(turkish: true),
          ),
        ),
      ),
    );
    expect(find.text('Patlama şekilleri'), findsOneWidget);
    final scrollable = find.descendant(
      of: find.byKey(const Key('shared-pattern-scroll')),
      matching: find.byType(Scrollable),
    );
    for (final example in sharedPatternExamples) {
      final tile = find.byKey(Key('shared-pattern-${example.id}'));
      await tester.scrollUntilVisible(tile, 50, scrollable: scrollable);
      expect(tile, findsOneWidget);
      final glyphs = tester.widgetList<PieceGlyph>(
        find.descendant(of: tile, matching: find.byType(PieceGlyph)),
      );
      expect(
        glyphs,
        hasLength(example.board().expand((row) => row).whereType<Piece>().length),
      );
      expect(
        glyphs.map((glyph) => glyph.piece.shape),
        everyElement(example.shape),
      );
      expect(tester.takeException(), isNull);
    }
  });
}
