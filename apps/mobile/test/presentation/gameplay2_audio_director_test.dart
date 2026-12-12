import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';

void main() {
  test('explosion and final-voice mapping follow the approved contract', () {
    expect(explosionForWave(1), Gameplay2SfxId.clearWave1);
    expect(explosionForWave(2), Gameplay2SfxId.clearWave2);
    expect(explosionForWave(3), Gameplay2SfxId.clearWave3);
    expect(explosionForWave(4), Gameplay2SfxId.clearWave4);
    expect(explosionForWave(5), Gameplay2SfxId.clearWave5);
    expect(explosionForWave(6), Gameplay2SfxId.clearWave6);
    expect(explosionForWave(8), Gameplay2SfxId.clearWave6);
    expect(finalVoiceForTotalWaves(1), isNull);
    expect(finalVoiceForTotalWaves(2), Gameplay2SfxId.voiceBravo);
    expect(finalVoiceForTotalWaves(3), Gameplay2SfxId.voiceHarika);
    expect(finalVoiceForTotalWaves(4), Gameplay2SfxId.voiceEfsane);
    expect(finalVoiceForTotalWaves(5), Gameplay2SfxId.voiceInanilmaz);
    expect(finalVoiceForTotalWaves(9), Gameplay2SfxId.voiceInanilmaz);
    expect(gameplay2SfxAssets.containsKey(Gameplay2SfxId.clear), isFalse);
    expect(gameplay2SfxAssets.containsKey(Gameplay2SfxId.combo), isFalse);
    expect(
      gameplay2SfxAssets[Gameplay2SfxId.clearWave3],
      'sfx/celestial_ascension/clear_wave_3.wav',
    );
    expect(
      gameplay2SfxAssets[Gameplay2SfxId.voiceEfsane],
      'sfx/dark_titan/voice_efsane.wav',
    );
  });

  test('default mix emits no voice and does not duck', () {
    final audio = RecordingGameplay2Audio();
    expect(audio.mix.mode, Gameplay2StudioAudioMode.celestialOnly);
    expect(audio.mix.voiceAllowed, isFalse);
    expect(audio.mix.duckingEnabled, isFalse);
    audio.beginResolution();
    audio.playClearWave(wave: 5, totalWaves: 5, isFinal: true);
    audio.elapse(800);
    expect(audio.director.pendingVoice, isNull);
    expect(audio.director.scheduledVoiceLog, isEmpty);
    expect(audio.events.where((id) => id.isDarkTitanVoice), isEmpty);
    expect(audio.events.where((id) => id.isCelestialExplosion), hasLength(1));
    expect(audio.director.duck, 1);
    audio.applyMix(
      const Gameplay2AudioMix(
        mode: Gameplay2StudioAudioMode.celestialOnly,
        voiceEnabled: true,
        duckingEnabled: true,
      ),
    );
    expect(audio.mix.duckingEnabled, isFalse);
    expect(audio.director.duck, 1);
    audio.elapse(800);
    expect(audio.events.where((id) => id.isDarkTitanVoice), isEmpty);
  });

  test('one voice per resolution and latest pending wins', () {
    final audio = RecordingGameplay2Audio(
      mix: Gameplay2AudioMix.voiceArchitecture,
    );
    audio.beginResolution();
    audio.playClearWave(wave: 2, totalWaves: 2, isFinal: true);
    audio.playClearWave(wave: 2, totalWaves: 2, isFinal: true);
    expect(audio.director.scheduledVoiceLog, [Gameplay2SfxId.voiceBravo]);
    audio.elapse(120);
    expect(audio.events.where((id) => id.isDarkTitanVoice), [
      Gameplay2SfxId.voiceBravo,
    ]);

    audio.beginResolution();
    audio.playClearWave(wave: 4, totalWaves: 4, isFinal: true);
    audio.elapse(120);
    expect(audio.director.pendingVoice, Gameplay2SfxId.voiceEfsane);
    expect(audio.events.where((id) => id.isDarkTitanVoice), [
      Gameplay2SfxId.voiceBravo,
    ]);
    audio.director.onVoiceCompleted();
    audio.elapse(0);
    expect(audio.events.where((id) => id.isDarkTitanVoice), [
      Gameplay2SfxId.voiceBravo,
      Gameplay2SfxId.voiceEfsane,
    ]);
  });

  test('mute, disposal and ducking do not replay a stale voice', () {
    final audio = RecordingGameplay2Audio(
      mix: Gameplay2AudioMix.voiceArchitecture,
    );
    audio.beginResolution();
    audio.playClearWave(wave: 3, totalWaves: 3, isFinal: true);
    audio.muted = true;
    audio.elapse(400);
    expect(audio.events.where((id) => id.isDarkTitanVoice), isEmpty);
    audio.muted = false;
    audio.elapse(400);
    expect(audio.director.pendingVoice, isNull);

    audio.beginResolution();
    audio.playClearWave(wave: 2, totalWaves: 2, isFinal: true);
    audio.elapse(120);
    audio.elapse(60);
    expect(
      audio.director.duck,
      closeTo(Gameplay2AudioMix.dbToLinear(-3), 0.02),
    );
    audio.dispose();
    final before = audio.events.length;
    audio.playClearWave(wave: 5, totalWaves: 5, isFinal: true);
    audio.elapse(500);
    expect(audio.events, hasLength(before));
  });
}
