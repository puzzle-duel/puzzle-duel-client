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
    expect(plan.where((e) => e == Gameplay2SfxId.clearWave1), hasLength(1));
    expect(plan.where((e) => e == Gameplay2SfxId.clearWave2), hasLength(1));
    expect(plan.where((e) => e == Gameplay2SfxId.clearWave3), hasLength(1));
    expect(plan.where((e) => e == Gameplay2SfxId.clearWave4), hasLength(1));
    expect(plan.where((e) => e == Gameplay2SfxId.clearWave5), hasLength(1));
    expect(plan, isNot(contains(Gameplay2SfxId.clear)));
    expect(plan, isNot(contains(Gameplay2SfxId.combo)));
    expect(plan.where((e) => e.isDarkTitanVoice), isEmpty);
    expect(
      sfxPlanFor(
        timeline,
        mix: Gameplay2AudioMix.voiceArchitecture,
      ).where((e) => e.isDarkTitanVoice),
      [Gameplay2SfxId.voiceInanilmaz],
    );
    expect(
      [
        for (final event in timeline.events)
          if (event.kind == Gameplay2EventKind.comboAnnounce) event.comboTier,
      ],
      [2, 3, 4, 5],
    );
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
    expect(audio.director.scheduledVoiceLog, isEmpty);
    expect(audio.director.pendingVoice, isNull);
    expect(audio.events.where((e) => e.isDarkTitanVoice), isEmpty);
    expect(audio.events.where((e) => e.isCelestialExplosion), hasLength(3));
    expect(audio.events, isNot(contains(Gameplay2SfxId.clear)));
    expect(audio.events, isNot(contains(Gameplay2SfxId.combo)));
    // Place once only despite many timeline events.
    expect(audio.events.where((e) => e == Gameplay2SfxId.place).length, 1);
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

  test('cascade 5 restart + demo stays on the verified fixture', () {
    final audio = RecordingGameplay2Audio();
    final transport = RecordingHapticTransport();
    final session = Gameplay2StudioSession(
      audio: audio,
      haptics: Gameplay2HapticDirector(transport: transport),
      backgroundGeneration: false,
      hapticsEnabled: true,
    );
    addTearDown(session.dispose);
    final oracle = applyGameplay2UatDemoMove(Gameplay2UatScenarioId.cascade5)!;
    session.setScenario(Gameplay2UatScenarioId.cascade5);
    expect(session.restartAndPlayDemo(reducedMotion: true), isTrue);
    expect(session.metrics.turnsUsed, 1);
    expect(session.metrics.lastWaveCount, 5);
    expect(session.metrics.score, 5100);
    expect(session.metrics.lastBonusThisMove, 3);
    expect(session.metrics.bonusGranted, 3);
    expect(stateHashV4(session.state!), stateHashV4(oracle.finalState));
    expect(
      audio.events.where((id) => id == Gameplay2SfxId.clearWave1),
      hasLength(1),
    );
    expect(
      audio.events.where((id) => id == Gameplay2SfxId.clearWave5),
      hasLength(1),
    );
    expect(audio.events.where((id) => id.isCelestialExplosion), hasLength(5));
    expect(
      audio.events.where((id) => id == Gameplay2SfxId.place),
      hasLength(1),
    );
    expect(audio.director.scheduledVoiceLog, isEmpty);
    expect(audio.director.pendingVoice, isNull);
    expect(audio.events.where((id) => id.isDarkTitanVoice), isEmpty);
    expect(
      session.haptics.patterns
          .where((pattern) => pattern.id.startsWith('w'))
          .map((pattern) => pattern.id),
      ['w1', 'w2', 'w3', 'w4', 'w5'],
    );
    expect(
      session.haptics.patterns.where((pattern) => pattern.id == 'place'),
      hasLength(1),
    );
    expect(session.haptics.legacyCues, isEmpty);
    expect(transport.cancels, greaterThanOrEqualTo(transport.plays.length));

    final played = session.haptics.patterns.length;
    final dirtyHash = stateHashV4(session.state!);
    expect(session.applySuggestedTap(reducedMotion: true), isFalse);
    expect(stateHashV4(session.state!), dirtyHash);
    expect(session.metrics.turnsUsed, 1);
    expect(session.haptics.patterns, hasLength(played));

    expect(session.restartAndPlayDemo(reducedMotion: true), isTrue);
    expect(session.metrics.score, 5100);
    expect(session.metrics.turnsUsed, 1);
    expect(session.metrics.lastWaveCount, 5);
    expect(stateHashV4(session.state!), stateHashV4(oracle.finalState));
    expect(
      session.haptics.patterns
          .where((pattern) => pattern.id.startsWith('w'))
          .map((pattern) => pattern.id),
      ['w1', 'w2', 'w3', 'w4', 'w5', 'w1', 'w2', 'w3', 'w4', 'w5'],
    );
  });

  test('haptics stay off when the preference is disabled', () {
    final session = Gameplay2StudioSession(
      audio: RecordingGameplay2Audio(),
      backgroundGeneration: false,
      hapticsEnabled: false,
    );
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.cascade2);
    session.previewHaptic(5);
    session.applySuggestedTap(reducedMotion: true);
    expect(session.haptics.patterns, isEmpty);
    expect(session.haptics.legacyCues, isEmpty);
    expect(session.haptics.fallbacks, isEmpty);
  });

  test('audio mute does not suppress progressive haptics', () {
    final audio = RecordingGameplay2Audio();
    final session = Gameplay2StudioSession(
      audio: audio,
      backgroundGeneration: false,
    );
    addTearDown(session.dispose);
    session.syncAudioMuted(true);
    session.setScenario(Gameplay2UatScenarioId.cascade2);
    session.applySuggestedTap(reducedMotion: true);
    expect(audio.events, isEmpty);
    expect(
      session.haptics.patterns
          .where((pattern) => pattern.id.startsWith('w'))
          .map((pattern) => pattern.id),
      ['w1', 'w2'],
    );
  });

  test('scenario reset and background drop a pending voice', () {
    final audio = RecordingGameplay2Audio();
    final session = Gameplay2StudioSession(
      audio: audio,
      backgroundGeneration: false,
      hapticsEnabled: false,
    );
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.cascade3);
    session.applySuggestedTap(reducedMotion: true);
    expect(audio.director.pendingVoice, isNull);
    expect(audio.director.scheduledVoiceLog, isEmpty);
    final transport = session.haptics.transport as RecordingHapticTransport;
    final cancels = transport.cancels;
    session.onAppBackground();
    expect(transport.cancels, greaterThan(cancels));
    expect(audio.director.pendingVoice, isNull);
    session.onAppResume();
    audio.elapse(500);
    expect(audio.events.where((id) => id.isDarkTitanVoice), isEmpty);

    session.setAudioMix(Gameplay2AudioMix.voiceArchitecture);
    session.setScenario(Gameplay2UatScenarioId.cascade2);
    session.applySuggestedTap(reducedMotion: true);
    expect(audio.director.pendingVoice, Gameplay2SfxId.voiceBravo);
    session.setScenario(Gameplay2UatScenarioId.cascade4);
    expect(audio.director.pendingVoice, isNull);
    expect(audio.director.scheduledVoiceLog, isEmpty);
    expect(session.inputLocked, isFalse);
  });

  test('celestial-only mode keeps explosions and suppresses voice', () {
    final audio = RecordingGameplay2Audio();
    final session = Gameplay2StudioSession(
      audio: audio,
      backgroundGeneration: false,
      hapticsEnabled: false,
    );
    addTearDown(session.dispose);
    session.setAudioMix(
      const Gameplay2AudioMix(mode: Gameplay2StudioAudioMode.celestialOnly),
    );
    session.setScenario(Gameplay2UatScenarioId.cascade4);
    session.applySuggestedTap(reducedMotion: true);
    expect(audio.events.where((id) => id.isCelestialExplosion), hasLength(4));
    expect(audio.director.pendingVoice, isNull);
    expect(audio.director.scheduledVoiceLog, isEmpty);
  });
}
