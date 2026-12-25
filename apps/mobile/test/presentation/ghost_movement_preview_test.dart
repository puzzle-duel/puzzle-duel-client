import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/ghost_movement_preview.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  test(
    'mode matrix enables practice everywhere and disables tournament hard',
    () {
      for (final size in [5, 6, 7, 8]) {
        expect(
          ghostMovementPreviewEnabled(ranked: false, boardSize: size),
          isTrue,
        );
      }
      expect(ghostMovementPreviewEnabled(ranked: true, boardSize: 7), isTrue);
      expect(ghostMovementPreviewEnabled(ranked: true, boardSize: 6), isTrue);
      expect(ghostMovementPreviewEnabled(ranked: true, boardSize: 5), isFalse);
    },
  );

  test('ghost moves are exactly the authoritative applyShift result', () {
    for (final name in [
      '07-contested-shift.json',
      '08-preoccupied-shift.json',
      '09-blocked-shift.json',
    ]) {
      final document = _fixture(name);
      for (final raw in document['scenarios'] as List) {
        final scenario = raw as Map;
        final board = parseBoard(
          (scenario['given'] as Map).cast<String, Object?>(),
        );
        final before = [
          for (final row in board.cells) [...row],
        ];
        final expected = applyShift(board.cells, blocked: board.blocked);
        final preview = ghostPreviewMoves(
          cells: board.cells,
          blocked: board.blocked,
        );
        expect(preview, expected.moved);
        expect(board.cells, before);
      }
    }
  });

  test('contested destinations produce no ghost', () {
    final board = _phaseBoard('07-contested-shift.json');
    expect(
      ghostPreviewMoves(cells: board.cells, blocked: board.blocked),
      isEmpty,
    );
  });

  test(
    'occupied and out-of-bounds destinations produce no ghost for those stones',
    () {
      final occupied = _phaseBoard('08-preoccupied-shift.json');
      final occupiedMoves = ghostPreviewMoves(
        cells: occupied.cells,
        blocked: occupied.blocked,
      );
      expect(
        occupiedMoves.any((move) => move.from == Coordinate(row: 2, column: 1)),
        isFalse,
      );

      final document = _fixture('09-blocked-shift.json');
      for (final raw in document['scenarios'] as List) {
        final scenario = raw as Map;
        final board = parseBoard(
          (scenario['given'] as Map).cast<String, Object?>(),
        );
        final moves = ghostPreviewMoves(
          cells: board.cells,
          blocked: board.blocked,
        );
        for (final move in moves) {
          expect(move.to.row, inInclusiveRange(0, board.cells.length - 1));
          expect(move.to.column, inInclusiveRange(0, board.cells.length - 1));
          expect(
            occupied.blocked.contains(move.to) ||
                board.blocked.contains(move.to),
            isFalse,
          );
        }
      }
    },
  );

  test(
    'preview cycle holds at the destination and never exceeds 30% opacity',
    () {
      final start = ghostPreviewSample(0);
      expect(start.travel, 0);
      expect(start.opacity, 0);
      final travel = ghostPreviewSample(0.3);
      expect(travel.travel, greaterThan(0));
      expect(travel.travel, lessThan(1));
      expect(travel.opacity, kGhostPreviewMaxOpacity);
      final hold = ghostPreviewSample(0.6);
      expect(hold.travel, 1);
      expect(hold.opacity, kGhostPreviewMaxOpacity);
      final faded = ghostPreviewSample(0.95);
      expect(faded.opacity, 0);
      for (var i = 0; i <= 20; i++) {
        expect(
          ghostPreviewSample(i / 20).opacity,
          lessThanOrEqualTo(kGhostPreviewMaxOpacity),
        );
      }
    },
  );

  testWidgets('ghost is the source stone and ignores pointers', (tester) async {
    final board = _phaseBoard('08-preoccupied-shift.json');
    final moves = ghostPreviewMoves(cells: board.cells, blocked: board.blocked);
    expect(moves, isNotEmpty);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 250,
            height: 250,
            child: GhostMovementPreviewLayer(
              moves: moves,
              boardSize: board.cells.length,
              reducedMotion: true,
              revision: 1,
            ),
          ),
        ),
      ),
    );
    final glyph = tester.widget<PieceGlyph>(find.byType(PieceGlyph).first);
    expect(glyph.piece.shape, moves.first.shape);
    expect(glyph.piece.direction, moves.first.direction);
    final ghost = find.byKey(ValueKey('ghost-move-${moves.first.sourceIndex}'));
    final opacities = tester.widgetList<Opacity>(
      find.descendant(of: ghost, matching: find.byType(Opacity)),
    );
    expect(
      opacities.any((opacity) => opacity.opacity == kGhostPreviewMaxOpacity),
      isTrue,
    );
    final blockers = tester.widgetList<IgnorePointer>(
      find.ancestor(of: ghost, matching: find.byType(IgnorePointer)),
    );
    expect(blockers.any((blocker) => blocker.ignoring), isTrue);
  });

  testWidgets('reduced motion keeps a static destination preview', (
    tester,
  ) async {
    final board = _phaseBoard('08-preoccupied-shift.json');
    final moves = ghostPreviewMoves(cells: board.cells, blocked: board.blocked);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 250,
            height: 250,
            child: GhostMovementPreviewLayer(
              moves: moves,
              boardSize: board.cells.length,
              reducedMotion: true,
              revision: 1,
            ),
          ),
        ),
      ),
    );
    final layer = tester.getTopLeft(find.byType(GhostMovementPreviewLayer));
    final ghost = find.byKey(ValueKey('ghost-move-${moves.first.sourceIndex}'));
    final first = tester.getTopLeft(ghost) - layer;
    await tester.pump(const Duration(milliseconds: 800));
    final later = tester.getTopLeft(ghost) - layer;
    expect(later, first);
    final cell = 250 / board.cells.length;
    expect(first.dx, closeTo(moves.first.to.column * cell, 0.5));
    expect(first.dy, closeTo(moves.first.to.row * cell, 0.5));
  });

  testWidgets('a board revision replaces obsolete ghosts', (tester) async {
    final board = _phaseBoard('08-preoccupied-shift.json');
    final moves = ghostPreviewMoves(cells: board.cells, blocked: board.blocked);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 250,
            height: 250,
            child: GhostMovementPreviewLayer(
              moves: moves,
              boardSize: board.cells.length,
              reducedMotion: false,
              revision: 1,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byType(PieceGlyph), findsWidgets);
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(
            width: 250,
            height: 250,
            child: GhostMovementPreviewLayer(
              moves: [],
              boardSize: 5,
              reducedMotion: false,
              revision: 2,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(PieceGlyph), findsNothing);
  });
}

Map<String, Object?> _fixture(String name) {
  final path =
      '${Directory.current.path}/../../docs/contracts/gameplay/v1/fixtures/$name';
  return (jsonDecode(File(path).readAsStringSync()) as Map)
      .cast<String, Object?>();
}

BoardGeometry _phaseBoard(String name) {
  final document = _fixture(name);
  final scenario = (document['scenarios'] as List).first as Map;
  return parseBoard((scenario['given'] as Map).cast<String, Object?>());
}
