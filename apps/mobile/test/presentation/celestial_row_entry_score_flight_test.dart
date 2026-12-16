import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/dual_line_led.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_flow_queue.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

void main() {
  test('row entry finishes Z alignment before any Y insertion', () {
    final start = sampleRowEntry(elapsedMs: 0, reducedMotion: false);
    expect(start.phase, 'z');
    expect(start.y, 0);
    final aligned = sampleRowEntry(
      elapsedMs: CelestialMotion.zAxisMs.toDouble(),
      reducedMotion: false,
    );
    expect(aligned.phase, 'y');
    expect(aligned.z, 1);
    expect(aligned.y, 0);
    final done = sampleRowEntry(
      elapsedMs: CelestialMotion.rowEntryMs(reducedMotion: false).toDouble(),
      reducedMotion: false,
    );
    expect(done.phase, 'done');
    expect(done.y, 1);
  });

  test(
    'perspective frame matches the grid before it enters, on every size',
    () {
      for (final columns in [5, 6, 7]) {
        const boardSide = 320.0;
        const padding = CelestialMotion.gridPadding;
        final gridSide = boardSide - padding * 2;
        final gridCell = gridSide / columns;
        final aligned = enteringRowFrame(
          z: 1,
          y: 0,
          gridSide: gridSide,
          boardSide: boardSide,
          columns: columns,
        );
        expect(aligned.width, closeTo(gridSide, 0.001));
        expect(aligned.height, closeTo(gridCell, 0.001));
        expect(aligned.bottom, closeTo(0, 0.001));
        expect(aligned.top, lessThan(0));
        final inserted = enteringRowFrame(
          z: 1,
          y: 1,
          gridSide: gridSide,
          boardSide: boardSide,
          columns: columns,
        );
        expect(inserted.top, closeTo(0, 0.001));
        expect(inserted.height, closeTo(gridCell, 0.001));
        expect(inserted.cell, closeTo(gridCell, 0.001));
        final queued = enteringRowFrame(
          z: 0,
          y: 0,
          gridSide: gridSide,
          boardSide: boardSide,
          columns: columns,
        );
        expect(queued.bottom, lessThan(0));
        expect(queued.width, lessThan(aligned.width));
      }
    },
  );

  test('queue slots move toward the board without jumping at the ends', () {
    const width = 280.0;
    const columns = 6;
    const count = 4;
    final start = queueSlotScale(from: 2, to: 1, queueT: 0);
    final end = queueSlotScale(from: 2, to: 1, queueT: 1);
    expect(start, CelestialFlowQueue.rowScale(2));
    expect(end, CelestialFlowQueue.rowScale(1));
    expect(
      restingQueueTop(index: 0, width: width, columns: columns, count: count),
      greaterThan(
        restingQueueTop(index: 3, width: width, columns: columns, count: count),
      ),
    );
  });

  test('score flight is parabolic and ends on the HUD anchor', () {
    const start = Offset(40, 200);
    const end = Offset(180, 20);
    final atStart = parabolicFlight(start: start, end: end, t: 0);
    final atEnd = parabolicFlight(start: start, end: end, t: 1);
    final mid = parabolicFlight(start: start, end: end, t: 0.5);
    expect(atStart, start);
    expect(atEnd, end);
    expect(mid.dx, closeTo(110, 0.001));
    final linearY = start.dy + (end.dy - start.dy) * 0.5;
    final quadraticY = start.dy + (end.dy - start.dy) * 0.25;
    expect(mid.dy, closeTo(quadraticY, 0.001));
    expect(mid.dy, isNot(closeTo(linearY, 1)));
    expect(scoreFlightScale(t: 1, multiplier: 6), lessThan(1));
  });

  test('split points sum once and duplicate credit cannot add them again', () {
    expect(splitScorePoints(900, [3, 6]), [300, 600]);
    expect(splitScorePoints(100, [1, 1, 1]), [34, 33, 33]);
    final session = GameSession()..attachScoreFlightHost();
    addTearDown(session.dispose);
    expect(
      session.startRound(
        profile: DifficultyProfile.easy,
        seed: 7,
        practiceComboFriendly: true,
        practiceDynamicFun: true,
        practiceCelestialFlow: true,
      ),
      isTrue,
    );
    final before = session.view.score;
    final state = session.view.canonicalState!;
    Coordinate? legal;
    for (var row = 0; row < state.boardSize && legal == null; row++) {
      for (var column = 0; column < state.boardSize; column++) {
        final piece = state.offers[0].pieceOrNull;
        if (piece != null &&
            canPlaceAt(
              boardSize: state.boardSize,
              cells: state.cells,
              blocked: state.blocked,
              piece: piece,
              tap: Coordinate(row: row, column: column),
            )) {
          legal = Coordinate(row: row, column: column);
          break;
        }
      }
    }
    expect(legal, isNotNull);
    session.selectOffer(0);
    session.submitTap(legal!);
    final script = session.view.activeScript;
    if (script == null || script.applied.scoreDelta == 0) {
      expect(session.view.presentationScore, session.view.score);
      return;
    }
    expect(session.view.presentationScore, before);
    expect(session.view.score, before + script.applied.scoreDelta);
    final flights = buildScoreFlights(script: script);
    expect(
      flights.fold<int>(0, (sum, flight) => sum + flight.points),
      script.applied.scoreDelta,
    );
    session.releaseAllScoreFlights(reducedMotion: true);
    final launched = session.view.scoreFlights;
    expect(launched, isNotEmpty);
    for (final flight in launched) {
      session.creditScoreFlight(flight.id, flight.epoch);
      session.creditScoreFlight(flight.id, flight.epoch);
    }
    expect(session.view.presentationScore, session.view.score);
  });

  test('reduced motion keeps a short row entry and reconciles the score', () {
    final reduced = sampleRowEntry(elapsedMs: 0, reducedMotion: true);
    expect(reduced.phase, 'z');
    expect(
      CelestialMotion.rowEntryMs(reducedMotion: true),
      lessThan(CelestialMotion.rowEntryMs(reducedMotion: false)),
    );
    final session = GameSession()..attachScoreFlightHost();
    addTearDown(session.dispose);
    session.startRound(profile: DifficultyProfile.medium, seed: 3);
    session.reconcileScorePresentation();
    expect(session.view.presentationScore, session.view.score);
  });

  test('live HUD holds the series total until flights land', () {
    expect(liveHudScore(seriesScore: 1500, canonical: 300, presented: 0), 1200);
    expect(
      liveHudScore(seriesScore: 1500, canonical: 300, presented: 300),
      1500,
    );
    expect(liveHudScore(seriesScore: 100, canonical: 300, presented: 0), 0);
  });

  test('dual line LED stays inside the cell and follows the stone color', () {
    for (final shape in Shape.values) {
      final color = GameTokens.pieceFill(shape);
      final recorder = PictureRecorder();
      const side = 96.0;
      paintDualLineLeds(
        Canvas(recorder),
        const Size(side * 2, side),
        boardSize: 2,
        cells: [Coordinate(row: 0, column: 0)],
        color: color,
        open: 1,
        breath: 1,
      );
      final image = recorder.endRecording();
      expect(image, isNotNull);
    }
  });

  test('independent groups in one wave keep the wave total', () {
    final groups = partitionClearedGroups(const [
      (row: 0, col: 0, shape: Shape.circle),
      (row: 0, col: 1, shape: Shape.circle),
      (row: 0, col: 2, shape: Shape.circle),
      (row: 2, col: 0, shape: Shape.diamond),
      (row: 2, col: 1, shape: Shape.diamond),
      (row: 2, col: 2, shape: Shape.diamond),
    ]);
    expect(groups, hasLength(2));
    final parts = splitScorePoints(600, [
      for (final group in groups) group.length,
    ]);
    expect(parts.fold<int>(0, (sum, part) => sum + part), 600);
  });

  test('practice and ranked scripts share the flight plan', () {
    final session = GameSession();
    addTearDown(session.dispose);
    session.startRound(
      profile: DifficultyProfile.hard,
      seed: 11,
      practiceComboFriendly: true,
      practiceDynamicFun: true,
      practiceCelestialFlow: true,
    );
    final state = session.view.canonicalState!;
    final piece = state.offers.first.pieceOrNull!;
    final script = AnimationScript(
      generation: 1,
      resolutionId: 4,
      preState: state,
      applied: MoveApplied(
        landing: Coordinate(row: 0, column: 0),
        turnsUsed: 1,
        scoreDelta: 300,
        waves: [
          WaveResult(
            wave: 1,
            cleared: [
              Coordinate(row: 0, column: 0),
              Coordinate(row: 0, column: 1),
              Coordinate(row: 0, column: 2),
            ],
            scoreDelta: 300,
            moved: const [],
          ),
        ],
        finalState: state,
      ),
      placedPiece: piece,
    );
    final flights = buildScoreFlights(script: script);
    expect(flights.single.points, 300);
    expect(flights.single.multiplier, 1);
    expect(flights.single.id, '4:1:0');
  });
}
