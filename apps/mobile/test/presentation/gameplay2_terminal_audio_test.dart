import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_haptics.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_studio_session.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('placement, reject and finale bytes match the owner files', () {
    final place = File('assets/sfx/celestial_ascension/place.wav');
    final reject = File('assets/sfx/celestial_ascension/reject.wav');
    final finale = File('assets/sfx/celestial_ascension/game_end.wav');
    final legacy = File('assets/sfx/place.wav');
    expect(place.lengthSync(), 61484);
    expect(
      sha256.convert(place.readAsBytesSync()).toString(),
      '44e8129c3e59929e32a41a2e2b4648bf21b08ee0b1708a5e87e91896f1fee7c7',
    );
    expect(
      sha256.convert(reject.readAsBytesSync()).toString(),
      '8ac548e782b6e8b8fb3400bb02c1b8c3b57a97d69723a100043201e004681d24',
    );
    expect(
      sha256.convert(finale.readAsBytesSync()).toString(),
      '630b210e6f70bf785458d14595725346d22edcf19c7b52c20b79a9801ba21eb9',
    );
    expect(legacy.existsSync(), isTrue);
    expect(
      gameplay2SfxAssets[Gameplay2SfxId.place],
      'sfx/celestial_ascension/place.wav',
    );
    expect(
      gameplay2ClipDurationMs(Gameplay2SfxId.place),
      gameplay2CelestialPlaceDurationMs,
    );
    expect(
      gameplay2SfxAssets[Gameplay2SfxId.reject],
      'sfx/celestial_ascension/reject.wav',
    );
    expect(
      gameplay2SfxAssets[Gameplay2SfxId.gameEnd],
      'sfx/celestial_ascension/game_end.wav',
    );
    expect(gameplay2SfxAssets.containsKey(Gameplay2SfxId.clear), isFalse);
    expect(gameplay2SfxAssets.containsKey(Gameplay2SfxId.combo), isFalse);
    for (final wave in [1, 2, 3, 4, 5]) {
      expect(
        gameplay2SfxAssets[explosionForWave(wave)],
        'sfx/celestial_ascension/clear_wave_$wave.wav',
      );
    }
  });

  test('reject plays once and drops repeats until the clip is free', () {
    final audio = RecordingGameplay2Audio();
    audio.play(Gameplay2SfxId.reject);
    audio.play(Gameplay2SfxId.reject);
    audio.elapse(200);
    audio.play(Gameplay2SfxId.reject);
    expect(audio.events, [Gameplay2SfxId.reject]);
    audio.elapse(360);
    audio.play(Gameplay2SfxId.reject);
    expect(audio.events, [Gameplay2SfxId.reject, Gameplay2SfxId.reject]);
  });

  test('explosions overlap and a later finale does not stop them', () async {
    final created = <_FakePcm>[];
    final audio = AssetGameplay2Audio(
      manualClock: true,
      cacheLoadAll: (_) async {},
      playerFactory: () {
        final player = _FakePcm();
        created.add(player);
        return player;
      },
    );
    await audio.prepare();
    final explosionStops = created.where((player) => player.stops == 0).length;
    audio.play(Gameplay2SfxId.place);
    for (var wave = 1; wave <= 5; wave++) {
      audio.playClearWave(wave: wave, totalWaves: 5, isFinal: wave == 5);
    }
    audio.noteTerminalPresentation(
      terminal: true,
      waveCount: 5,
      identity: 'overlap',
    );
    audio.debugTick(gameplay2ExplosionDurationMs + 100);
    final explosions = created
        .where(
          (player) => player.plays.any((path) => path.contains('clear_wave_')),
        )
        .toList();
    expect(explosions, hasLength(5));
    expect(explosions.every((player) => player.stops == 0), isTrue);
    final placement = created.where(
      (player) => player.plays.any((path) => path.endsWith('place.wav')),
    );
    expect(placement, hasLength(1));
    expect(placement.single.stops, 0);
    expect(explosionStops, greaterThanOrEqualTo(5));
    expect(
      created.where(
        (player) => player.plays.any((p) => p.contains('game_end')),
      ),
      hasLength(1),
    );
    expect(audio.director.finaleCount, 1);
    audio.debugTick(5000);
    expect(audio.director.finaleCount, 1);
  });

  test('known duration releases finale when the callback never arrives', () {
    final open = RecordingGameplay2Audio();
    open.play(Gameplay2SfxId.place);
    open.noteTerminalPresentation(
      terminal: false,
      waveCount: 0,
      identity: 'open',
    );
    open.elapse(5000);
    expect(open.events, isNot(contains(Gameplay2SfxId.gameEnd)));

    final audio = RecordingGameplay2Audio();
    audio.play(Gameplay2SfxId.place);
    audio.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: 'quiet',
    );
    expect(audio.events, isNot(contains(Gameplay2SfxId.gameEnd)));
    audio.elapse(gameplay2CelestialPlaceDurationMs + 79);
    expect(audio.events, isNot(contains(Gameplay2SfxId.gameEnd)));
    audio.elapse(1);
    audio.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: 'quiet',
    );
    audio.elapse(5000);
    expect(
      audio.events.where((id) => id == Gameplay2SfxId.gameEnd),
      hasLength(1),
    );
  });

  test(
    'an early completion callback shortens the wait and does not replay',
    () {
      final audio = RecordingGameplay2Audio();
      audio.play(Gameplay2SfxId.place);
      audio.director.noteClipEnded(Gameplay2AudioBus.place);
      audio.noteTerminalPresentation(
        terminal: true,
        waveCount: 0,
        identity: 'early',
      );
      audio.elapse(80);
      expect(
        audio.events.where((id) => id == Gameplay2SfxId.gameEnd),
        hasLength(1),
      );
      audio.director.noteClipEnded(Gameplay2AudioBus.finale);
      audio.elapse(5000);
      expect(
        audio.events.where((id) => id == Gameplay2SfxId.gameEnd),
        hasLength(1),
      );
    },
  );

  test(
    'a duration past the cap suppresses finale and does not stop audio',
    () async {
      final created = <_FakePcm>[];
      final audio = AssetGameplay2Audio(
        manualClock: true,
        cacheLoadAll: (_) async {},
        playerFactory: () {
          final player = _FakePcm();
          created.add(player);
          return player;
        },
      );
      audio.director.debugDuration = (id) =>
          id == Gameplay2SfxId.place ? 5000 : gameplay2ClipDurationMs(id);
      await audio.prepare();
      audio.play(Gameplay2SfxId.place);
      audio.playClearWave(wave: 1, totalWaves: 1, isFinal: true);
      audio.noteTerminalPresentation(
        terminal: true,
        waveCount: 1,
        identity: 'late',
      );
      audio.debugTick(gameplay2FinaleWaitCapMs);
      expect(audio.director.finaleSuppressed, isTrue);
      expect(audio.director.finaleCount, 0);
      expect(
        created.where(
          (player) => player.plays.any((p) => p.contains('clear_wave')),
        ),
        isNotEmpty,
      );
      expect(
        created
            .where(
              (player) => player.plays.any((p) => p.contains('clear_wave')),
            )
            .every((player) => player.stops == 0),
        isTrue,
      );
      audio.debugTick(10000);
      expect(audio.director.finaleCount, 0);
    },
  );

  test('preview does not consume the terminal finale', () {
    final audio = RecordingGameplay2Audio();
    audio.preview(Gameplay2SfxId.gameEnd);
    audio.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: 'after-preview',
    );
    audio.elapse(80);
    expect(
      audio.events.where((id) => id == Gameplay2SfxId.gameEnd),
      hasLength(2),
    );
    final armed = RecordingGameplay2Audio();
    armed.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: 'armed',
    );
    armed.preview(Gameplay2SfxId.gameEnd);
    armed.elapse(80);
    expect(
      armed.events.where((id) => id == Gameplay2SfxId.gameEnd),
      hasLength(1),
    );
  });

  test('mute, background, and dispose drop a pending finale', () {
    final muted = RecordingGameplay2Audio();
    muted.play(Gameplay2SfxId.place);
    muted.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: 'mute',
    );
    muted.muted = true;
    muted.elapse(5000);
    expect(muted.events, isNot(contains(Gameplay2SfxId.gameEnd)));

    final background = RecordingGameplay2Audio();
    background.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: 'bg',
    );
    background.background();
    background.elapse(100);
    background.resume();
    background.elapse(5000);
    expect(background.events, isEmpty);

    final disposed = RecordingGameplay2Audio();
    disposed.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: 'gone',
    );
    disposed.dispose();
    disposed.elapse(5000);
    expect(disposed.events, isEmpty);
  });

  test('cascade 5 is not terminal and keeps the verified result', () {
    final audio = RecordingGameplay2Audio();
    final transport = RecordingHapticTransport();
    final session = _session(audio, transport);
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
    expect(session.state!.status, V4GameStatus.inProgress);
    audio.elapse(10000);
    expect(audio.events, isNot(contains(Gameplay2SfxId.gameEnd)));
    expect(audio.events.where((id) => id.isDarkTitanVoice), isEmpty);
    expect(audio.events, isNot(contains(Gameplay2SfxId.clear)));
    expect(audio.events, isNot(contains(Gameplay2SfxId.combo)));
    expect(
      transport.plays.map((pattern) => pattern.id),
      containsAll(['w1', 'w5']),
    );
    expect(
      transport.plays.map((pattern) => pattern.id),
      isNot(contains('combo')),
    );
  });

  test('quiet terminal waits out placement, then plays one finale', () {
    final audio = RecordingGameplay2Audio();
    final transport = RecordingHapticTransport();
    final session = _session(audio, transport);
    addTearDown(session.dispose);
    expect(session.applyQuietTerminal(reducedMotion: true), isTrue);
    expect(session.state!.status, V4GameStatus.ended);
    expect(session.state!.terminalReason, V4TerminalReason.moveLimitReached);
    expect(session.metrics.lastWaveCount, 0);
    expect(session.inputLocked, isFalse);
    expect(audio.events, [Gameplay2SfxId.place]);
    expect(transport.plays, isNotEmpty);
    audio.elapse(gameplay2LegacyPlaceDurationMs + 80);
    expect(audio.events, [Gameplay2SfxId.place]);
    audio.elapse(
      gameplay2CelestialPlaceDurationMs - gameplay2LegacyPlaceDurationMs,
    );
    expect(audio.events, [Gameplay2SfxId.place, Gameplay2SfxId.gameEnd]);
    audio.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: session.presentationIdentity!,
    );
    audio.elapse(5000);
    expect(
      audio.events.where((id) => id == Gameplay2SfxId.gameEnd),
      hasLength(1),
    );
  });

  test('engine no-legal-moves ending uses the same finale wait', () {
    final state = V4GameState(
      boardSize: 5,
      baseMoveLimit: 5,
      bonusCap: 3,
      bonusGranted: 0,
      blocked: const [],
      cells: List.generate(5, (_) => List<V4Piece?>.filled(5, null)),
      offers: [
        V4OfferLive(
          V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.down),
        ),
        const V4OfferSpent(),
        const V4OfferSpent(),
      ],
      futurePieces: const [],
      turnsUsed: 0,
      score: 0,
      status: V4GameStatus.inProgress,
    );
    final result = applyMoveV4(state, V4Move(offerIndex: 0, row: 0, col: 0));
    expect(result, isA<V4MoveApplied>());
    final applied = result as V4MoveApplied;
    expect(applied.waves, isEmpty);
    expect(applied.finalState.terminalReason, V4TerminalReason.noLegalMoves);

    final audio = RecordingGameplay2Audio();
    final session = _session(audio, RecordingHapticTransport());
    addTearDown(session.dispose);
    session.presentSettledTerminal(applied.finalState);
    expect(audio.events, isEmpty);
    audio.elapse(79);
    expect(audio.events, isEmpty);
    audio.elapse(1);
    expect(audio.events, [Gameplay2SfxId.gameEnd]);
  });

  test('terminal W2 and W5 wait for the explosion tail', () {
    final w2 = _session(RecordingGameplay2Audio(), RecordingHapticTransport());
    addTearDown(w2.dispose);
    w2.setScenario(Gameplay2UatScenarioId.cascade2);
    final w2Audio = w2.audio as RecordingGameplay2Audio;
    expect(w2.applyCascadeTerminal(reducedMotion: true), isTrue);
    expect(w2.metrics.lastWaveCount, 2);
    expect(w2.metrics.score, 900);
    expect(w2.state!.status, V4GameStatus.ended);
    expect(w2.state!.terminalReason, V4TerminalReason.moveLimitReached);
    w2Audio.elapse(gameplay2ExplosionDurationMs + 99);
    expect(w2Audio.events, isNot(contains(Gameplay2SfxId.gameEnd)));
    w2Audio.elapse(1);
    expect(
      w2Audio.events.where((id) => id == Gameplay2SfxId.gameEnd),
      hasLength(1),
    );

    final transport = RecordingHapticTransport();
    final w5 = _session(RecordingGameplay2Audio(), transport);
    addTearDown(w5.dispose);
    w5.setScenario(Gameplay2UatScenarioId.cascade5);
    final w5Audio = w5.audio as RecordingGameplay2Audio;
    expect(w5.applyCascadeTerminal(reducedMotion: true), isTrue);
    expect(w5.metrics.lastWaveCount, 5);
    expect(w5.metrics.score, 5100);
    expect(w5.state!.terminalReason, V4TerminalReason.moveLimitReached);
    expect(transport.plays.map((pattern) => pattern.id), [
      'place',
      'w1',
      'w2',
      'w3',
      'w4',
      'w5',
    ]);
    w5Audio.elapse(gameplay2ExplosionDurationMs + 100);
    expect(
      w5Audio.events.where((id) => id == Gameplay2SfxId.gameEnd),
      hasLength(1),
    );
    expect(w5Audio.events.where((id) => id.isDarkTitanVoice), isEmpty);
  });

  test('restart, mute, and a new session cannot leak finale', () {
    final audio = RecordingGameplay2Audio();
    final transport = RecordingHapticTransport();
    final session = _session(audio, transport);
    addTearDown(session.dispose);
    session.setScenario(Gameplay2UatScenarioId.cascade5);
    expect(session.applyQuietTerminal(reducedMotion: true), isTrue);
    audio.elapse(10);
    session.restartSameSeed();
    audio.elapse(10000);
    expect(audio.events, isNot(contains(Gameplay2SfxId.gameEnd)));

    expect(session.applyQuietTerminal(reducedMotion: true), isTrue);
    audio.muted = true;
    audio.elapse(5000);
    expect(audio.events, isNot(contains(Gameplay2SfxId.gameEnd)));
    expect(transport.plays.map((pattern) => pattern.id), contains('place'));

    audio.muted = false;
    expect(session.applyQuietTerminal(reducedMotion: true), isTrue);
    audio.elapse(gameplay2CelestialPlaceDurationMs + 80);
    expect(
      audio.events.where((id) => id == Gameplay2SfxId.gameEnd),
      hasLength(1),
    );
    expect(session.applyQuietTerminal(reducedMotion: true), isTrue);
    audio.elapse(gameplay2CelestialPlaceDurationMs + 80);
    expect(
      audio.events.where((id) => id == Gameplay2SfxId.gameEnd),
      hasLength(2),
    );
  });

  test(
    'audio mute does not block haptics, and locked input does not reject',
    () {
      final audio = RecordingGameplay2Audio();
      final transport = RecordingHapticTransport();
      final session = _session(audio, transport);
      addTearDown(session.dispose);
      session.setScenario(Gameplay2UatScenarioId.cascade5);
      audio.muted = true;
      expect(session.applyCascadeTerminal(reducedMotion: true), isTrue);
      expect(audio.events, isEmpty);
      expect(transport.plays.map((pattern) => pattern.id), contains('w5'));

      final fresh = RecordingGameplay2Audio();
      final locked = _session(fresh, RecordingHapticTransport());
      addTearDown(locked.dispose);
      locked.setScenario(Gameplay2UatScenarioId.cascade5);
      locked.selectOffer(0);
      locked.inputLocked = true;
      locked.tapCell(0, 0);
      expect(fresh.events, isEmpty);
      expect(locked.metrics.turnsUsed, 0);

      locked.inputLocked = false;
      locked.probeRapidReject();
      expect(fresh.events, [Gameplay2SfxId.reject]);
      expect(locked.metrics.turnsUsed, 0);
      expect(locked.metrics.score, 0);
    },
  );

  test('gap tuning changes the quiet wait without a bare delay', () {
    final audio = RecordingGameplay2Audio();
    audio.applyMix(const Gameplay2AudioMix(finaleGapQuietMs: 200));
    audio.play(Gameplay2SfxId.place);
    audio.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: 'gap',
    );
    audio.elapse(gameplay2CelestialPlaceDurationMs + 199);
    expect(audio.events, isNot(contains(Gameplay2SfxId.gameEnd)));
    audio.elapse(1);
    expect(audio.events, contains(Gameplay2SfxId.gameEnd));
  });
}

Gameplay2StudioSession _session(
  RecordingGameplay2Audio audio,
  RecordingHapticTransport transport,
) {
  return Gameplay2StudioSession(
    audio: audio,
    haptics: Gameplay2HapticDirector(transport: transport),
    backgroundGeneration: false,
    hapticsEnabled: true,
  );
}

final class _FakePcm implements Gameplay2PcmPlayer {
  final List<String> plays = [];
  int stops = 0;

  @override
  set onComplete(void Function()? callback) {}

  @override
  Future<void> play(String assetPath, {required double volume}) async {
    plays.add(assetPath);
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> stop() async {
    stops += 1;
  }

  @override
  Future<void> dispose() async {}
}
