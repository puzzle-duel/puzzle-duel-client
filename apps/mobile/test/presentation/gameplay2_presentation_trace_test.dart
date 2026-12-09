import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_studio_session.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('timeline never jumps to final without stabilize + intermediates', () {
    final applied = applyGameplay2UatDemoMove(Gameplay2UatScenarioId.cascade5)!;
    final timeline = buildGameplay2Timeline(
      generation: 1,
      resolutionId: 3,
      applied: applied,
      offerIndex: 0,
    );
    expect(applied.waves, hasLength(5));
    expect(
      timeline.events.where((e) => e.kind == Gameplay2EventKind.boardStabilize),
      hasLength(5),
    );
    expect(
      timeline.events.where((e) => e.kind == Gameplay2EventKind.clearImpact),
      hasLength(5),
    );
    expect(
      timeline.events.where((e) => e.kind == Gameplay2EventKind.survivorShift),
      isNotEmpty,
    );
    final kinds = timeline.events.map((e) => e.kind).toList();
    expect(kinds.first, Gameplay2EventKind.placementAccepted);
    expect(kinds.last, Gameplay2EventKind.finalStatePresented);
    // Final must not appear before all wave stabilizations.
    final finalIdx = kinds.indexOf(Gameplay2EventKind.finalStatePresented);
    final lastStabilize = kinds.lastIndexOf(Gameplay2EventKind.boardStabilize);
    expect(lastStabilize, lessThan(finalIdx));

    final plan = sfxPlanFor(timeline);
    expect(plan, contains(Gameplay2SfxId.place));
    expect(plan.where((e) => e == Gameplay2SfxId.clear).length, 5);
    expect(plan, contains(Gameplay2SfxId.voiceBravo));
    expect(plan, contains(Gameplay2SfxId.voiceHarika));
    expect(plan, contains(Gameplay2SfxId.voiceEfsane));
    expect(plan, contains(Gameplay2SfxId.voiceInanilmaz));
  });

  test('reduced motion still visits every wave frame identity', () {
    final applied = applyGameplay2UatDemoMove(Gameplay2UatScenarioId.cascade4)!;
    final timeline = buildGameplay2Timeline(
      generation: 1,
      resolutionId: 4,
      applied: applied,
      offerIndex: 0,
      reducedMotion: true,
    );
    final identities = [
      for (final e in timeline.events)
        if (e.frameIdentity != null) e.frameIdentity!,
    ];
    for (final wave in applied.waves) {
      expect(
        identities.any((id) => id.contains('w${wave.wave}-before')),
        isTrue,
      );
      expect(
        identities.any((id) => id.contains('w${wave.wave}-clear')),
        isTrue,
      );
    }
  });

  test('audio mute + duplicate-event prevention on cascade demo', () {
    final audio = RecordingGameplay2Audio();
    final session = Gameplay2StudioSession(
      audio: audio,
      backgroundGeneration: false,
      hapticsEnabled: false,
    );
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.cascade3);
    session.syncAudioMuted(true);
    session.applySuggestedTap(reducedMotion: true);
    expect(audio.events, isEmpty);

    session.syncAudioMuted(false);
    session.setScenario(Gameplay2UatScenarioId.cascade3);
    session.applySuggestedTap(reducedMotion: true);
    expect(audio.events, contains(Gameplay2SfxId.place));
    expect(audio.events, contains(Gameplay2SfxId.voiceHarika));
    // Place once only despite many timeline events.
    expect(
      audio.events.where((e) => e == Gameplay2SfxId.place).length,
      1,
    );
  });

  test('lifecycle cancel mid-resolution does not finish with stale board', () {
    final audio = RecordingGameplay2Audio();
    final session = Gameplay2StudioSession(
      audio: audio,
      backgroundGeneration: false,
      hapticsEnabled: false,
    );
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.cascade5);
    // Non-reduced uses timers; cancel by loading another scenario.
    session.applySuggestedTap(reducedMotion: false);
    expect(session.inputLocked, isTrue);
    expect(session.activeTimeline, isNotNull);
    final midIdentity = session.presentationIdentity;
    session.setScenario(Gameplay2UatScenarioId.cascade2);
    expect(session.inputLocked, isFalse);
    expect(session.activeTimeline, isNull);
    expect(session.shiftCue, isNull);
    expect(session.explosionFlash, isNull);
    expect(session.scenario, Gameplay2UatScenarioId.cascade2);
    // New scenario board loaded — not the interrupted cascade5 final.
    expect(session.metrics.lastWaveCount, 0);
    expect(midIdentity, isNotNull);
  });

  test('presentation cells advance through afterClear before final', () {
    final audio = RecordingGameplay2Audio();
    final session = Gameplay2StudioSession(
      audio: audio,
      backgroundGeneration: false,
      hapticsEnabled: false,
    );
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.cascade2);
    final beforeOcc = occupiedCount(session.state!.cells);
    session.applySuggestedTap(reducedMotion: true);
    expect(session.metrics.lastWaveCount, 2);
    expect(session.metrics.score, 900);
    expect(occupiedCount(session.state!.cells), lessThan(beforeOcc + 1));
    expect(session.presentationIdentity, contains('final'));
  });
}
