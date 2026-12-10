import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';

final class _FakePcm implements Gameplay2PcmPlayer {
  final List<String> plays = [];
  final List<double> volumes = [];
  int stops = 0;
  void Function()? _onComplete;

  @override
  set onComplete(void Function()? callback) => _onComplete = callback;

  @override
  Future<void> play(String assetPath, {required double volume}) async {
    plays.add(assetPath);
    volumes.add(volume);
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
  }

  @override
  Future<void> stop() async {
    stops += 1;
  }

  @override
  Future<void> dispose() async {}

  void complete() {
    _onComplete?.call();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  AssetGameplay2Audio build(List<_FakePcm> created, {Gameplay2AudioMix? mix}) {
    return AssetGameplay2Audio(
      manualClock: true,
      mix: mix ?? Gameplay2AudioMix.voiceArchitecture,
      cacheLoadAll: (_) async {},
      playerFactory: () {
        final player = _FakePcm();
        created.add(player);
        return player;
      },
    );
  }

  test('default mix plays the explosion and never the voice', () async {
    final created = <_FakePcm>[];
    final audio = build(created, mix: const Gameplay2AudioMix());
    addTearDown(audio.dispose);
    await audio.prepare();
    audio.beginResolution();
    audio.playClearWave(wave: 3, totalWaves: 3, isFinal: true);
    audio.debugTick(800);
    expect(
      created.where(
        (player) => player.plays.any((path) => path.contains('clear_wave_3')),
      ),
      hasLength(1),
    );
    expect(
      created.where(
        (player) => player.plays.any((path) => path.contains('dark_titan')),
      ),
      isEmpty,
    );
    expect(audio.director.pendingVoice, isNull);
    expect(audio.director.duck, 1);
  });

  test('explosion tails overlap without stealing a busy player', () async {
    final created = <_FakePcm>[];
    final audio = build(created);
    addTearDown(audio.dispose);
    await audio.prepare();
    audio.beginResolution();
    for (var wave = 1; wave <= 5; wave++) {
      audio.playClearWave(wave: wave, totalWaves: 5, isFinal: wave == 5);
    }
    final explosions = created
        .where(
          (player) => player.plays.any((path) => path.contains('clear_wave')),
        )
        .toList();
    expect(explosions, hasLength(5));
    expect(explosions.every((player) => player.stops == 0), isTrue);
    expect(created, hasLength(8));
    final headroom = 1 / math.sqrt(5);
    final expected = headroom < 0.45 ? 0.45 : headroom;
    for (final player in explosions) {
      expect(player.volumes.last, closeTo(expected, 0.001));
    }
    expect(
      created.where(
        (player) => player.plays.any((path) => path.contains('dark_titan')),
      ),
      isEmpty,
    );

    audio.debugTick(120);
    final voice = created.singleWhere(
      (player) => player.plays.any((path) => path.contains('voice_inanilmaz')),
    );
    expect(voice.plays, ['sfx/dark_titan/voice_inanilmaz.wav']);
    expect(explosions.every((player) => player.stops == 0), isTrue);
    expect(voice.stops, 0);
  });

  test('voice bus keeps only the latest pending announcement', () async {
    final created = <_FakePcm>[];
    final audio = build(created);
    addTearDown(audio.dispose);
    await audio.prepare();
    audio.beginResolution();
    audio.playClearWave(wave: 2, totalWaves: 2, isFinal: true);
    audio.debugTick(120);
    final voice = created.singleWhere(
      (player) => player.plays.any((path) => path.contains('voice_bravo')),
    );
    audio.beginResolution();
    audio.playClearWave(wave: 3, totalWaves: 3, isFinal: true);
    audio.debugTick(120);
    expect(voice.plays, ['sfx/dark_titan/voice_bravo.wav']);
    expect(audio.director.pendingVoice, Gameplay2SfxId.voiceHarika);
    expect(voice.stops, 0);
    voice.complete();
    expect(voice.plays, [
      'sfx/dark_titan/voice_bravo.wav',
      'sfx/dark_titan/voice_harika.wav',
    ]);
    expect(
      created.where(
        (player) => player.plays.any((path) => path.contains('dark_titan')),
      ),
      hasLength(1),
    );
  });

  test('invalidate, background and mute leave no stale voice', () async {
    final created = <_FakePcm>[];
    final audio = build(created);
    addTearDown(audio.dispose);
    await audio.prepare();
    audio.beginResolution();
    audio.playClearWave(wave: 4, totalWaves: 4, isFinal: true);
    audio.background();
    audio.resume();
    audio.debugTick(500);
    expect(
      created.where(
        (player) => player.plays.any((path) => path.contains('voice_')),
      ),
      isEmpty,
    );

    audio.beginResolution();
    audio.playClearWave(wave: 2, totalWaves: 2, isFinal: true);
    audio.debugTick(120);
    final voice = created.singleWhere(
      (player) => player.plays.any((path) => path.contains('voice_bravo')),
    );
    audio.muted = true;
    await pumpEventQueue();
    expect(voice.stops, greaterThan(0));
    final plays = voice.plays.length;
    audio.debugTick(400);
    expect(voice.plays, hasLength(plays));

    audio.muted = false;
    audio.invalidate();
    audio.beginResolution();
    audio.playClearWave(wave: 5, totalWaves: 5, isFinal: true);
    audio.dispose();
    audio.debugTick(400);
    expect(
      created.where(
        (player) =>
            player.plays.any((path) => path.contains('voice_inanilmaz')),
      ),
      isEmpty,
    );
  });
}
