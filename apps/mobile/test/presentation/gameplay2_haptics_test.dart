import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_haptics.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('W1 through W6+ use bounded progressive tables', () {
    expect(gameplay2PlacementHaptic.pulses.single.onsetMs, 0);
    expect(gameplay2PlacementHaptic.pulses.single.intensity, 0.22);
    expect(
      gameplay2WavePattern(1).pulses.map((p) => (p.onsetMs, p.intensity)),
      [(0, 0.48)],
    );
    expect(gameplay2WavePattern(2).pulses, gameplay2FormerInanilmazPulses);
    expect(
      gameplay2WavePattern(2).events
          .where((event) => event.kind == Gameplay2HapticEventKind.continuous),
      isEmpty,
    );
    expect(gameplay2WavePattern(3).durationMs, inInclusiveRange(320, 380));
    expect(gameplay2WavePattern(4).durationMs, inInclusiveRange(450, 500));
    expect(gameplay2WavePattern(5).durationMs, inInclusiveRange(650, 750));
    expect(
      gameplay2WavePattern(5).pulses,
      isNot(gameplay2FormerInanilmazPulses),
    );
    expect(gameplay2WavePattern(9).id, 'w6');
    expect(gameplay2WavePattern(6).durationMs, 750);
    expect(gameplay2WavePattern(5).durationMs, 680);
    final scaled = scaleGameplay2Haptic(gameplay2WavePattern(1), 0.5);
    expect(scaled.pulses.single.intensity, closeTo(0.24, 0.0001));
    expect(scaled.pulses.single.sharpness, 0.40);
    for (final pattern in [gameplay2PlacementHaptic, ...gameplay2WaveHaptics]) {
      var previous = -1;
      for (final pulse in pattern.pulses) {
        expect(pulse.onsetMs, greaterThan(previous));
        expect(pulse.intensity, inInclusiveRange(0, 1));
        expect(pulse.sharpness, inInclusiveRange(0, 1));
        previous = pulse.onsetMs;
      }
    }
    expect(
      gameplay2WaveHaptics.last.pulses.last.sharpness,
      greaterThan(gameplay2WaveHaptics.first.pulses.first.sharpness),
    );
  });

  test('combo announce adds no haptic and a new pattern cancels the last', () {
    final transport = RecordingHapticTransport();
    final director = Gameplay2HapticDirector(transport: transport);
    director.handle(
      const Gameplay2Event(kind: Gameplay2EventKind.placementAccepted, atMs: 0),
    );
    director.handle(
      const Gameplay2Event(
        kind: Gameplay2EventKind.clearImpact,
        atMs: 40,
        wave: 4,
      ),
    );
    director.handle(
      const Gameplay2Event(
        kind: Gameplay2EventKind.comboAnnounce,
        atMs: 60,
        wave: 4,
        comboTier: 4,
      ),
    );
    director.handle(
      const Gameplay2Event(
        kind: Gameplay2EventKind.clearImpact,
        atMs: 160,
        wave: 5,
      ),
    );
    expect(director.patterns.map((p) => p.id), ['place', 'w4', 'w5']);
    expect(director.legacyCues, isEmpty);
    // Placement's table duration is 0, so it has already expired and the
    // following wave does not send another cancel. W5 still replaces W4.
    expect(transport.cancels, 1);
    expect(director.patterns.last.id, 'w5');
    final before = transport.cancels;
    director.handle(
      const Gameplay2Event(
        kind: Gameplay2EventKind.bonusGrant,
        atMs: 200,
        bonusGranted: 3,
      ),
    );
    expect(transport.cancels, before);
    expect(director.patterns, hasLength(3));
  });

  test(
    'global off, studio off, dispose and unsupported hardware stay quiet',
    () {
      final transport = RecordingHapticTransport();
      final director = Gameplay2HapticDirector(transport: transport);
      director.globalEnabled = false;
      director.previewWave(5);
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.clearImpact,
          atMs: 0,
          wave: 2,
        ),
      );
      expect(director.patterns, isEmpty);

      director.globalEnabled = true;
      director.style = Gameplay2HapticStyle.disabled;
      director.previewWave(3);
      expect(director.patterns, isEmpty);

      director.style = Gameplay2HapticStyle.legacy;
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.clearImpact,
          atMs: 0,
          wave: 5,
        ),
      );
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.comboAnnounce,
          atMs: 20,
          wave: 5,
          comboTier: 5,
        ),
      );
      expect(director.patterns, isEmpty);
      expect(director.legacyCues, ['w5']);

      final unsupported = RecordingHapticTransport(supported: false);
      final fallback = Gameplay2HapticDirector(transport: unsupported);
      fallback.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.clearImpact,
          atMs: 0,
          wave: 3,
        ),
      );
      expect(fallback.patterns, isEmpty);
      expect(fallback.fallbacks, ['w3']);
      expect(unsupported.cancels, 0);

      director.dispose();
      final before = director.legacyCues.length;
      director.handle(
        const Gameplay2Event(
          kind: Gameplay2EventKind.placementAccepted,
          atMs: 0,
        ),
      );
      expect(director.legacyCues, hasLength(before));
      expect(transport.disposed, isTrue);
    },
  );

  test(
    'reduced motion keeps the same haptic identity as the full timeline',
    () {
      final applied = applyGameplay2UatDemoMove(
        Gameplay2UatScenarioId.cascade5,
      )!;
      List<String> ids(bool reducedMotion) {
        final timeline = buildGameplay2Timeline(
          generation: 1,
          resolutionId: 1,
          applied: applied,
          offerIndex: 0,
          reducedMotion: reducedMotion,
        );
        final director = Gameplay2HapticDirector();
        for (final event in timeline.events) {
          director.handle(event);
        }
        return director.patterns.map((pattern) => pattern.id).toList();
      }

      final reduced = ids(true);
      expect(ids(false), reduced);
      expect(reduced.where((id) => id.startsWith('w')), [
        'w1',
        'w2',
        'w3',
        'w4',
        'w5',
      ]);
      expect(reduced.where((id) => id == 'place'), ['place']);
      expect(stateHashV4(applied.finalState), stateHashV4(applied.finalState));
      expect(applied.before.turnsUsed + 1, applied.finalState.turnsUsed);
    },
  );
}
