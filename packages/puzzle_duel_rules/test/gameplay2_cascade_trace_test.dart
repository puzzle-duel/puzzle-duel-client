import 'dart:convert';
import 'dart:io';

import 'package:puzzle_duel_rules/core001_v4.dart';
import 'package:test/test.dart';

void main() {
  group('Persisted cascade traces W2–W5', () {
    final fixturesDir = Directory(
      '${Directory.current.path}/../../docs/contracts/gameplay/v4/fixtures',
    );

    for (final waves in [2, 3, 4, 5]) {
      test('cascade_$waves fixture has intermediates + hashes', () {
        final id = switch (waves) {
          2 => Gameplay2UatScenarioId.cascade2,
          3 => Gameplay2UatScenarioId.cascade3,
          4 => Gameplay2UatScenarioId.cascade4,
          _ => Gameplay2UatScenarioId.cascade5,
        };
        final applied = applyGameplay2UatDemoMove(id)!;
        expect(applied.waves, hasLength(waves));

        final file = File('${fixturesDir.path}/PZD64-UAT-cascade_$waves.json');
        expect(file.existsSync(), isTrue, reason: file.path);
        final json =
            jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
        final exp = json['expectations'] as Map<String, dynamic>;
        expect(exp['waveCount'], waves);
        expect(exp['finalBoardHash'], isA<String>());
        expect((exp['finalBoardHash'] as String).length, 64);
        expect(exp['finalStateHashV4'], stateHashV4(applied.finalState));

        final traces = exp['waves'] as List<dynamic>;
        expect(traces, hasLength(waves));
        for (var i = 0; i < waves; i++) {
          final t = traces[i] as Map<String, dynamic>;
          expect(t['wave'], i + 1);
          expect(t['scoreDelta'], applied.waves[i].scoreDelta);
          expect(t['boardBeforeClearHash'], isA<String>());
          expect(t['boardAfterClearHash'], isA<String>());
          expect(
            (t['cleared'] as List).length,
            applied.waves[i].cleared.length,
          );
          expect((t['moved'] as List).length, applied.waves[i].moved.length);
          if (applied.waves[i].moved.isNotEmpty) {
            expect(t['boardAfterShiftHash'], isA<String>());
          }
        }

        // Presentation frames must include every intermediate, never only final.
        final frames = buildGameplay2PresentationFrames(
          applied: applied,
          resolutionId: 42,
          offerIndex: 0,
        );
        expect(
          frames.where((f) => f.kind == Gameplay2FrameKind.waveBeforeClear),
          hasLength(waves),
        );
        expect(
          frames.where((f) => f.kind == Gameplay2FrameKind.waveAfterClear),
          hasLength(waves),
        );
        expect(frames.last.kind, Gameplay2FrameKind.finalBoard);
      });
    }
  });
}
