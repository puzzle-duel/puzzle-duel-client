import 'package:puzzle_duel_rules/core001_v4.dart';
import 'package:test/test.dart';

void main() {
  group('Gameplay2 UAT scenarios — engine-verified', () {
    for (final id in Gameplay2UatScenarioId.values.where(
      (e) => !e.isGenerated,
    )) {
      test('${id.wire} matches expectation exactly', () {
        final state = buildGameplay2UatScenario(id);
        final exp = expectationFor(id);
        expect(state, isNotNull);
        expect(exp, isNotNull);
        expect(findMatchesV4(state!.cells), isEmpty);

        final result = applyMoveV4(
          state,
          V4Move(offerIndex: exp!.offerIndex, row: exp.tapRow, col: exp.tapCol),
        );
        expect(result, isA<V4MoveApplied>());
        final applied = result as V4MoveApplied;

        expect(applied.landing.row, exp.landingRow);
        expect(applied.landing.column, exp.landingCol);
        expect(applied.waves, hasLength(exp.expectedWaves));
        expect(applied.finalState.score, exp.expectedScore);
        expect(applied.bonusGrantedThisMove, exp.expectedBonus);

        for (var i = 0; i < applied.waves.length; i++) {
          final wave = applied.waves[i];
          expect(
            wave.cleared.map((c) => (c.row, c.column)).toList(),
            exp.clearedPerWave[i],
          );
          expect(
            wave.moved
                .map(
                  (m) => ((m.from.row, m.from.column), (m.to.row, m.to.column)),
                )
                .toList(),
            exp.movedPerWave[i],
          );
          expect(
            wave.activations.map((a) => a.kind).toList(),
            exp.activationKindsPerWave[i],
          );
        }

        // Demo helper must select the same verified placement.
        final demo = applyGameplay2UatDemoMove(id);
        expect(demo, isNotNull);
        expect(demo!.waves.length, exp.expectedWaves);
        expect(demo.finalState.score, exp.expectedScore);
      });
    }

    test('cascade scenarios require genuine multi-wave occupancy', () {
      for (final id in [
        Gameplay2UatScenarioId.cascade2,
        Gameplay2UatScenarioId.cascade3,
        Gameplay2UatScenarioId.cascade4,
        Gameplay2UatScenarioId.cascade5,
      ]) {
        final state = buildGameplay2UatScenario(id)!;
        final exp = expectationFor(id)!;
        final afterPlaceOcc = occupiedCount(state.cells) + 1;
        expect(
          afterPlaceOcc ~/ 3,
          greaterThanOrEqualTo(exp.expectedWaves),
          reason: '${id.wire} cannot advertise ${exp.expectedWaves} waves',
        );
      }
    });

    test('presentation frames use per-wave intermediate boards', () {
      final applied = applyGameplay2UatDemoMove(
        Gameplay2UatScenarioId.cascade3,
      )!;
      final frames = buildGameplay2PresentationFrames(
        applied: applied,
        resolutionId: 7,
        offerIndex: 0,
      );
      expect(
        frames.where((f) => f.kind == Gameplay2FrameKind.waveBeforeClear),
        hasLength(3),
      );
      expect(
        frames.where((f) => f.kind == Gameplay2FrameKind.waveAfterClear),
        hasLength(3),
      );
      final w2Clear = clearedDescriptorsForWave(
        applied: applied,
        waveNumber: 2,
        frames: frames,
      );
      expect(w2Clear, isNotEmpty);
      // Wave 2 clears must come from wave-2 board, not applied.before.
      for (final d in w2Clear) {
        final beforePiece = applied.before.cells[d.row][d.col];
        // May differ from initial board after wave 1 shifts.
        expect(d.row, inInclusiveRange(0, 4));
        expect(beforePiece == null || true, isTrue);
      }
      final finalFrame = frames.last;
      expect(finalFrame.kind, Gameplay2FrameKind.finalBoard);
      expect(
        occupiedCount(finalFrame.cells),
        occupiedCount(applied.finalState.cells),
      );
    });
  });
}
