import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';

final class _FakePcm implements Gameplay2PcmPlayer {
  final List<String> plays = [];
  final List<double> volumes = [];
  int stops = 0;
  Completer<void>? stopGate;
  Completer<void>? playGate;
  int disposals = 0;
  void Function()? _onComplete;

  @override
  set onComplete(void Function()? callback) => _onComplete = callback;

  @override
  Future<void> play(String assetPath, {required double volume}) async {
    plays.add(assetPath);
    volumes.add(volume);
    await playGate?.future;
  }

  @override
  Future<void> setVolume(double volume) async {
    volumes.add(volume);
  }

  @override
  Future<void> stop() async {
    stops += 1;
    await stopGate?.future;
  }

  @override
  Future<void> dispose() async {
    disposals++;
  }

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

  test('Unstoppable uses a distinct bundled semitone PCM and correct duration', () {
    final w5 = gameplay2SfxAssets[Gameplay2SfxId.clearWave5]!;
    final w6 = gameplay2SfxAssets[Gameplay2SfxId.clearWave6]!;
    expect(explosionForWave(5), Gameplay2SfxId.clearWave5);
    expect(explosionForWave(6), Gameplay2SfxId.clearWave6);
    expect(explosionForWave(99), Gameplay2SfxId.clearWave6);
    expect(w6, isNot(w5));
    final original = ByteData.sublistView(File('assets/$w5').readAsBytesSync());
    final sharp = ByteData.sublistView(File('assets/$w6').readAsBytesSync());
    for (final wav in [original, sharp]) {
      expect(wav.getUint16(20, Endian.little), 1);
      expect(wav.getUint16(22, Endian.little), 2);
      expect(wav.getUint32(24, Endian.little), 48000);
      expect(wav.getUint16(34, Endian.little), 16);
    }
    final frames5 = original.getUint32(40, Endian.little) ~/ 4;
    final frames6 = sharp.getUint32(40, Endian.little) ~/ 4;
    expect(frames6, (frames5 / math.pow(2, 1 / 12)).floor());
    expect(gameplay2ClipDurationMs(Gameplay2SfxId.clearWave6),
      (frames6 * 1000 / 48000).ceil());
    expect(gameplay2ClipDurationMs(Gameplay2SfxId.clearWave5), 1430);
  });

  test('W5 and W6 play independent assets on the explosion bus', () async {
    final created = <_FakePcm>[];
    final audio = build(created, mix: const Gameplay2AudioMix());
    addTearDown(audio.dispose);
    await audio.prepare();
    audio.beginResolution();
    audio.playClearWave(wave: 5, totalWaves: 6, isFinal: false);
    audio.playClearWave(wave: 6, totalWaves: 6, isFinal: true);
    await pumpEventQueue();
    final w5 = created.singleWhere((p) =>
        p.plays.contains(gameplay2SfxAssets[Gameplay2SfxId.clearWave5]));
    final w6 = created.singleWhere((p) =>
        p.plays.contains(gameplay2SfxAssets[Gameplay2SfxId.clearWave6]));
    expect(w5, isNot(same(w6)));
    expect(w5.stops, 0);
    expect(w6.stops, 0);
  });

  test('selection uses 0.65 gain and its own player', () async {
    final created = <_FakePcm>[];
    final audio = build(created, mix: const Gameplay2AudioMix());
    addTearDown(audio.dispose);
    await audio.prepare();
    audio.play(Gameplay2SfxId.place);
    audio.playClearWave(wave: 1, totalWaves: 1, isFinal: true);
    audio.play(Gameplay2SfxId.selection);
    await pumpEventQueue();
    final selection = created.singleWhere(
      (p) => p.plays.contains(gameplay2SfxAssets[Gameplay2SfxId.selection]),
    );
    expect(selection.volumes.last, closeTo(0.65, 0.0001));
    final otherPlaying = created.where(
      (p) => p != selection && p.plays.isNotEmpty,
    );
    expect(otherPlaying, hasLength(2));
    audio.play(Gameplay2SfxId.selection);
    await pumpEventQueue();
    expect(selection.plays, hasLength(2));
    expect(otherPlaying.every((p) => p.stops == 0), isTrue);
  });

  test('rapid selection serializes stop and keeps only latest', () async {
    final created = <_FakePcm>[];
    final audio = build(created);
    addTearDown(audio.dispose);
    await audio.prepare();
    audio.play(Gameplay2SfxId.selection);
    await pumpEventQueue();
    final slot = created.singleWhere((p) => p.plays.isNotEmpty);
    final gate = Completer<void>();
    slot.stopGate = gate;
    audio.play(Gameplay2SfxId.selection);
    audio.play(Gameplay2SfxId.selection);
    audio.play(Gameplay2SfxId.selection);
    expect(slot.stops, 1);
    expect(slot.plays, hasLength(1));
    gate.complete();
    await pumpEventQueue();
    expect(slot.plays, hasLength(2));
    expect(created.where((p) => p.plays.isNotEmpty), hasLength(1));
  });

  test(
    'mute during native play drops pending selection before resume',
    () async {
      final created = <_FakePcm>[];
      final audio = build(created);
      addTearDown(audio.dispose);
      await audio.prepare();
      audio.play(Gameplay2SfxId.selection);
      await pumpEventQueue();
      final slot = created.singleWhere((p) => p.plays.isNotEmpty);
      final gate = Completer<void>();
      slot.playGate = gate;
      audio.play(Gameplay2SfxId.selection);
      await pumpEventQueue();
      expect(slot.plays, hasLength(2));
      audio.play(Gameplay2SfxId.selection);
      audio.muted = true;
      audio.play(Gameplay2SfxId.selection);
      audio.muted = false;
      gate.complete();
      await pumpEventQueue();
      expect(slot.plays, hasLength(2));
      audio.play(Gameplay2SfxId.selection);
      await pumpEventQueue();
      expect(slot.plays, hasLength(3));
    },
  );

  test('background and dispose fence pending selection', () async {
    final created = <_FakePcm>[];
    final audio = build(created);
    await audio.prepare();
    audio.play(Gameplay2SfxId.selection);
    await pumpEventQueue();
    final slot = created.singleWhere((p) => p.plays.isNotEmpty);
    final gate = Completer<void>();
    slot.stopGate = gate;
    audio.play(Gameplay2SfxId.selection);
    audio.background();
    audio.play(Gameplay2SfxId.selection);
    audio.resume();
    audio.dispose();
    gate.complete();
    await pumpEventQueue();
    expect(slot.plays, hasLength(1));
    expect(slot.disposals, 1);
  });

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
