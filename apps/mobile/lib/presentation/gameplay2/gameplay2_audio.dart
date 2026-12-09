import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// Gameplay 2.0 SFX and voice ids.
///
/// [clear] and [combo] remain so tests can prove the legacy clear sting and
/// the per-wave combo sting are not played. Celestial explosions and the
/// single final-tier Dark Titan voice replace them.
enum Gameplay2SfxId {
  place,
  reject,
  clear,
  clearWave1,
  clearWave2,
  clearWave3,
  clearWave4,
  clearWave5,
  wild,
  bomb,
  lightning,
  multiplier,
  combo,
  bonus,
  voiceBravo,
  voiceHarika,
  voiceEfsane,
  voiceInanilmaz,
}

extension Gameplay2SfxIdKind on Gameplay2SfxId {
  bool get isCelestialExplosion => switch (this) {
    Gameplay2SfxId.clearWave1 ||
    Gameplay2SfxId.clearWave2 ||
    Gameplay2SfxId.clearWave3 ||
    Gameplay2SfxId.clearWave4 ||
    Gameplay2SfxId.clearWave5 => true,
    _ => false,
  };

  bool get isDarkTitanVoice => switch (this) {
    Gameplay2SfxId.voiceBravo ||
    Gameplay2SfxId.voiceHarika ||
    Gameplay2SfxId.voiceEfsane ||
    Gameplay2SfxId.voiceInanilmaz => true,
    _ => false,
  };
}

/// Asset paths relative to the Flutter `assets/` directory (audioplayers).
const gameplay2SfxAssets = <Gameplay2SfxId, String>{
  Gameplay2SfxId.place: 'sfx/place.wav',
  Gameplay2SfxId.reject: 'sfx/reject.wav',
  Gameplay2SfxId.clearWave1: 'sfx/celestial_ascension/clear_wave_1.wav',
  Gameplay2SfxId.clearWave2: 'sfx/celestial_ascension/clear_wave_2.wav',
  Gameplay2SfxId.clearWave3: 'sfx/celestial_ascension/clear_wave_3.wav',
  Gameplay2SfxId.clearWave4: 'sfx/celestial_ascension/clear_wave_4.wav',
  Gameplay2SfxId.clearWave5: 'sfx/celestial_ascension/clear_wave_5.wav',
  Gameplay2SfxId.wild: 'sfx/g2_wild.wav',
  Gameplay2SfxId.bomb: 'sfx/g2_bomb.wav',
  Gameplay2SfxId.lightning: 'sfx/g2_lightning.wav',
  Gameplay2SfxId.multiplier: 'sfx/g2_multiplier.wav',
  Gameplay2SfxId.bonus: 'sfx/g2_bonus.wav',
  Gameplay2SfxId.voiceBravo: 'sfx/dark_titan/voice_bravo.wav',
  Gameplay2SfxId.voiceHarika: 'sfx/dark_titan/voice_harika.wav',
  Gameplay2SfxId.voiceEfsane: 'sfx/dark_titan/voice_efsane.wav',
  Gameplay2SfxId.voiceInanilmaz: 'sfx/dark_titan/voice_inanilmaz.wav',
};

/// C / D / Eb / G / upper C. Waves above five reuse wave 5.
Gameplay2SfxId explosionForWave(int wave) => switch (wave) {
  <= 1 => Gameplay2SfxId.clearWave1,
  2 => Gameplay2SfxId.clearWave2,
  3 => Gameplay2SfxId.clearWave3,
  4 => Gameplay2SfxId.clearWave4,
  _ => Gameplay2SfxId.clearWave5,
};

/// One voice for the final cascade length. Wave 1 is silent.
Gameplay2SfxId? finalVoiceForTotalWaves(int totalWaves) => switch (totalWaves) {
  2 => Gameplay2SfxId.voiceBravo,
  3 => Gameplay2SfxId.voiceHarika,
  4 => Gameplay2SfxId.voiceEfsane,
  >= 5 => Gameplay2SfxId.voiceInanilmaz,
  _ => null,
};

enum Gameplay2StudioAudioMode { celestialAndDarkTitan, celestialOnly }

/// Staging Studio mix. Runtime gain only — source WAVs stay untouched.
final class Gameplay2AudioMix {
  const Gameplay2AudioMix({
    this.explosionGain = 1,
    this.voiceGain = 1,
    this.sfxGain = 1,
    this.voiceOnset = const Duration(milliseconds: 120),
    this.voiceEnabled = false,
    this.duckingEnabled = false,
    this.duckingDb = -3,
    this.duckAttack = const Duration(milliseconds: 60),
    this.duckRelease = const Duration(milliseconds: 180),
    this.mode = Gameplay2StudioAudioMode.celestialOnly,
  });

  /// Opt-in path that still schedules one final-tier Dark Titan voice.
  /// The current UAT mix does not use it.
  static const voiceArchitecture = Gameplay2AudioMix(
    voiceEnabled: true,
    duckingEnabled: true,
    mode: Gameplay2StudioAudioMode.celestialAndDarkTitan,
  );

  final double explosionGain;
  final double voiceGain;
  final double sfxGain;
  final Duration voiceOnset;
  final bool voiceEnabled;
  final bool duckingEnabled;
  final double duckingDb;
  final Duration duckAttack;
  final Duration duckRelease;
  final Gameplay2StudioAudioMode mode;

  bool get voiceAllowed =>
      voiceEnabled && mode == Gameplay2StudioAudioMode.celestialAndDarkTitan;

  static double dbToLinear(double db) => math.pow(10, db / 20).toDouble();

  Gameplay2AudioMix copyWith({
    double? explosionGain,
    double? voiceGain,
    double? sfxGain,
    Duration? voiceOnset,
    bool? voiceEnabled,
    bool? duckingEnabled,
    double? duckingDb,
    Duration? duckAttack,
    Duration? duckRelease,
    Gameplay2StudioAudioMode? mode,
  }) {
    return Gameplay2AudioMix(
      explosionGain: explosionGain ?? this.explosionGain,
      voiceGain: voiceGain ?? this.voiceGain,
      sfxGain: sfxGain ?? this.sfxGain,
      voiceOnset: voiceOnset ?? this.voiceOnset,
      voiceEnabled: voiceEnabled ?? this.voiceEnabled,
      duckingEnabled: duckingEnabled ?? this.duckingEnabled,
      duckingDb: duckingDb ?? this.duckingDb,
      duckAttack: duckAttack ?? this.duckAttack,
      duckRelease: duckRelease ?? this.duckRelease,
      mode: mode ?? this.mode,
    );
  }
}

enum Gameplay2AudioBus { explosion, voice, sfx }

final class Gameplay2PlayRequest {
  const Gameplay2PlayRequest({
    required this.bus,
    required this.id,
    required this.assetPath,
  });

  final Gameplay2AudioBus bus;
  final Gameplay2SfxId id;
  final String assetPath;
}

/// Decides who may play. Does not touch the plugin or the engine.
final class Gameplay2PlaybackDirector {
  Gameplay2AudioMix mix;
  bool muted = false;
  bool backgrounded = false;
  bool disposed = false;
  int nowMs = 0;
  int epoch = 0;
  int activeExplosions = 0;
  bool voicePlaying = false;
  Gameplay2SfxId? activeVoice;
  Gameplay2SfxId? pendingVoice;
  int? pendingDueMs;
  int pendingEpoch = 0;
  bool voiceStopRequested = false;

  /// Voices scheduled for the open resolution (replacements included).
  final List<Gameplay2SfxId> scheduledVoiceLog = [];

  double duck = 1;
  bool _voiceSlotOpen = false;
  final List<Gameplay2PlayRequest> _plays = [];
  double _rampFrom = 1;
  double _rampTo = 1;
  int _rampDurMs = 0;
  int _rampElapsedMs = 0;

  Gameplay2PlaybackDirector({this.mix = const Gameplay2AudioMix()});

  bool get rampActive => _rampDurMs > 0 && _rampElapsedMs < _rampDurMs;

  bool get _canEmit => !muted && !backgrounded && !disposed;

  int? get millisecondsUntilPending {
    if (!_canEmit || pendingVoice == null || voicePlaying) return null;
    final wait = (pendingDueMs ?? nowMs) - nowMs;
    return wait < 0 ? 0 : wait;
  }

  double get _duckTarget => mix.voiceAllowed && mix.duckingEnabled
      ? Gameplay2AudioMix.dbToLinear(mix.duckingDb)
      : 1;

  double get explosionLinear {
    final n = activeExplosions < 1 ? 1 : activeExplosions;
    final headroom = n <= 1 ? 1.0 : 1 / math.sqrt(n);
    final trimmed = headroom < 0.45 ? 0.45 : headroom;
    return _unit(mix.explosionGain) * duck * trimmed;
  }

  double get sfxLinear => _unit(mix.sfxGain) * duck;

  double get voiceLinear => _unit(mix.voiceGain);

  static double _unit(double value) {
    if (value.isNaN) return 0;
    if (value < 0) return 0;
    if (value > 1) return 1;
    return value;
  }

  void beginResolution() {
    scheduledVoiceLog.clear();
    _voiceSlotOpen = _canEmit;
  }

  void playSfx(Gameplay2SfxId id) {
    if (!_canEmit) return;
    if (id.isCelestialExplosion || id.isDarkTitanVoice) return;
    final path = gameplay2SfxAssets[id];
    if (path == null) return;
    _plays.add(
      Gameplay2PlayRequest(bus: Gameplay2AudioBus.sfx, id: id, assetPath: path),
    );
  }

  void noteClearImpact({
    required int wave,
    required int totalWaves,
    required bool isFinal,
  }) {
    if (!_canEmit) return;
    final id = explosionForWave(wave);
    final path = gameplay2SfxAssets[id];
    if (path != null) {
      _plays.add(
        Gameplay2PlayRequest(
          bus: Gameplay2AudioBus.explosion,
          id: id,
          assetPath: path,
        ),
      );
    }
    if (!isFinal || !_voiceSlotOpen) return;
    _voiceSlotOpen = false;
    if (!mix.voiceAllowed) return;
    final voice = finalVoiceForTotalWaves(totalWaves);
    if (voice == null) return;
    _setPending(voice);
  }

  void _setPending(Gameplay2SfxId id) {
    pendingVoice = id;
    pendingDueMs = nowMs + mix.voiceOnset.inMilliseconds;
    pendingEpoch = epoch;
    scheduledVoiceLog.add(id);
  }

  void noteExplosionStarted() {
    activeExplosions += 1;
  }

  void noteExplosionEnded() {
    if (activeExplosions > 0) activeExplosions -= 1;
  }

  void noteVoiceDropped() {
    voicePlaying = false;
    activeVoice = null;
    _beginRamp(1, mix.duckRelease.inMilliseconds);
  }

  void tick(int elapsedMs) {
    if (disposed || elapsedMs <= 0) {
      _maybeFireVoice();
      return;
    }
    nowMs += elapsedMs;
    if (_rampDurMs > 0) {
      _rampElapsedMs += elapsedMs;
      final dur = _rampDurMs <= 0 ? 1 : _rampDurMs;
      final t = (_rampElapsedMs / dur).clamp(0.0, 1.0);
      duck = _rampFrom + (_rampTo - _rampFrom) * t;
      if (t >= 1) {
        _rampDurMs = 0;
        duck = _rampTo;
      }
    }
    _maybeFireVoice();
  }

  void _maybeFireVoice() {
    if (!_canEmit) {
      pendingVoice = null;
      return;
    }
    if (pendingVoice == null || voicePlaying) return;
    if (pendingEpoch != epoch) {
      pendingVoice = null;
      return;
    }
    if (nowMs < (pendingDueMs ?? 0)) return;
    final id = pendingVoice!;
    final path = gameplay2SfxAssets[id];
    pendingVoice = null;
    if (path == null) return;
    voicePlaying = true;
    activeVoice = id;
    _plays.add(
      Gameplay2PlayRequest(
        bus: Gameplay2AudioBus.voice,
        id: id,
        assetPath: path,
      ),
    );
    _beginRamp(_duckTarget, mix.duckAttack.inMilliseconds);
  }

  void onVoiceCompleted() {
    if (!voicePlaying) return;
    voicePlaying = false;
    activeVoice = null;
    if (pendingVoice != null &&
        _canEmit &&
        pendingEpoch == epoch &&
        nowMs >= (pendingDueMs ?? 0)) {
      final id = pendingVoice!;
      final path = gameplay2SfxAssets[id];
      pendingVoice = null;
      if (path != null) {
        voicePlaying = true;
        activeVoice = id;
        _plays.add(
          Gameplay2PlayRequest(
            bus: Gameplay2AudioBus.voice,
            id: id,
            assetPath: path,
          ),
        );
        _beginRamp(_duckTarget, mix.duckAttack.inMilliseconds);
        return;
      }
    }
    if (pendingVoice == null || !_canEmit) {
      _beginRamp(1, mix.duckRelease.inMilliseconds);
    }
  }

  void applyMix(Gameplay2AudioMix value) {
    var next = value;
    if (!next.voiceAllowed && next.duckingEnabled) {
      next = next.copyWith(duckingEnabled: false);
    }
    mix = next;
    if (!mix.voiceAllowed) {
      pendingVoice = null;
      _rampDurMs = 0;
      duck = 1;
      if (voicePlaying) {
        voicePlaying = false;
        activeVoice = null;
        voiceStopRequested = true;
      }
    } else if (voicePlaying) {
      _beginRamp(_duckTarget, mix.duckAttack.inMilliseconds);
    } else if (!mix.duckingEnabled) {
      _beginRamp(1, mix.duckRelease.inMilliseconds);
    }
  }

  bool consumeVoiceStop() {
    final stop = voiceStopRequested;
    voiceStopRequested = false;
    return stop;
  }

  void invalidate() {
    epoch++;
    _voiceSlotOpen = false;
    _clearTransport();
  }

  void background() {
    backgrounded = true;
    invalidate();
  }

  void resume() {
    backgrounded = false;
  }

  void dispose() {
    disposed = true;
    invalidate();
  }

  void _clearTransport() {
    pendingVoice = null;
    pendingDueMs = null;
    scheduledVoiceLog.clear();
    if (voicePlaying) {
      voicePlaying = false;
      activeVoice = null;
      voiceStopRequested = true;
    }
    activeExplosions = 0;
    _rampDurMs = 0;
    duck = 1;
    _plays.clear();
  }

  void _beginRamp(double to, int ms) {
    if (ms <= 0 || (duck - to).abs() < 0.0001) {
      duck = to;
      _rampDurMs = 0;
      _rampElapsedMs = 0;
      return;
    }
    _rampFrom = duck;
    _rampTo = to;
    _rampDurMs = ms;
    _rampElapsedMs = 0;
  }

  List<Gameplay2PlayRequest> takePlays() {
    final out = List<Gameplay2PlayRequest>.from(_plays);
    _plays.clear();
    return out;
  }
}

/// Audible plan. Intermediate combo rows stay visual-only.
List<Gameplay2SfxId> sfxPlanFor(
  Gameplay2Timeline timeline, {
  Gameplay2AudioMix mix = const Gameplay2AudioMix(),
}) {
  final out = <Gameplay2SfxId>[];
  final waves = timeline.applied.waves;
  final lastWave = waves.isEmpty ? null : waves.last.wave;
  for (final event in timeline.events) {
    switch (event.kind) {
      case Gameplay2EventKind.placementAccepted:
        out.add(Gameplay2SfxId.place);
      case Gameplay2EventKind.clearImpact:
        out.add(explosionForWave(event.wave ?? 1));
      case Gameplay2EventKind.specialActivation:
        final special = switch (event.activationKind) {
          V4PieceKind.wild => Gameplay2SfxId.wild,
          V4PieceKind.bomb => Gameplay2SfxId.bomb,
          V4PieceKind.lightning => Gameplay2SfxId.lightning,
          V4PieceKind.multiplier => Gameplay2SfxId.multiplier,
          _ => null,
        };
        if (special != null) out.add(special);
      case Gameplay2EventKind.bonusGrant:
        out.add(Gameplay2SfxId.bonus);
      case Gameplay2EventKind.comboAnnounce:
        break;
      default:
        break;
    }
  }
  if (mix.voiceAllowed && lastWave != null) {
    final voice = finalVoiceForTotalWaves(waves.length);
    if (voice != null) out.add(voice);
  }
  return out;
}

/// Presentation playback. Never advances engine state.
abstract class Gameplay2Audio {
  bool get muted;
  set muted(bool value);
  bool get isPrepared;
  Gameplay2AudioMix get mix;
  Future<void> prepare();
  void beginResolution();
  void play(Gameplay2SfxId id);
  void playClearWave({
    required int wave,
    required int totalWaves,
    required bool isFinal,
  });
  void applyMix(Gameplay2AudioMix mix);
  void invalidate();
  void background();
  void resume();
  void dispose();
}

/// Records logical plays. Voice onset stays on the director clock.
final class RecordingGameplay2Audio implements Gameplay2Audio {
  RecordingGameplay2Audio({Gameplay2AudioMix? mix})
    : director = Gameplay2PlaybackDirector(
        mix: mix ?? const Gameplay2AudioMix(),
      );

  final Gameplay2PlaybackDirector director;
  final List<Gameplay2SfxId> events = [];
  bool _prepared = true;

  @override
  bool get muted => director.muted;

  @override
  set muted(bool value) {
    director.muted = value;
    if (value) director.invalidate();
  }

  @override
  bool get isPrepared => _prepared;

  @override
  Gameplay2AudioMix get mix => director.mix;

  @override
  Future<void> prepare() async {
    _prepared = true;
  }

  @override
  void beginResolution() {
    director.beginResolution();
  }

  @override
  void play(Gameplay2SfxId id) {
    director.playSfx(id);
    _drain();
  }

  @override
  void playClearWave({
    required int wave,
    required int totalWaves,
    required bool isFinal,
  }) {
    director.noteClearImpact(
      wave: wave,
      totalWaves: totalWaves,
      isFinal: isFinal,
    );
    _drain();
  }

  @override
  void applyMix(Gameplay2AudioMix mix) {
    director.applyMix(mix);
  }

  @override
  void invalidate() {
    director.invalidate();
  }

  @override
  void background() {
    director.background();
  }

  @override
  void resume() {
    director.resume();
  }

  @override
  void dispose() {
    director.dispose();
  }

  void elapse(int ms) {
    director.tick(ms);
    _drain();
  }

  void _drain() {
    for (final request in director.takePlays()) {
      events.add(request.id);
    }
  }
}

/// Plugin port. Tests supply a fake; production wraps audioplayers.
abstract class Gameplay2PcmPlayer {
  Future<void> play(String assetPath, {required double volume});
  Future<void> setVolume(double volume);
  Future<void> stop();
  Future<void> dispose();
  set onComplete(void Function()? callback);
}

final class AvGameplay2PcmPlayer implements Gameplay2PcmPlayer {
  AvGameplay2PcmPlayer() : _player = AudioPlayer() {
    unawaited(_player.setReleaseMode(ReleaseMode.stop));
    unawaited(_player.setPlayerMode(PlayerMode.mediaPlayer));
    _sub = _player.onPlayerComplete.listen((_) {
      _playing = false;
      _onComplete?.call();
    });
  }

  final AudioPlayer _player;
  late final StreamSubscription<void> _sub;
  void Function()? _onComplete;
  bool _playing = false;

  @override
  set onComplete(void Function()? callback) => _onComplete = callback;

  @override
  Future<void> play(String assetPath, {required double volume}) async {
    if (_playing) return;
    _playing = true;
    try {
      await _player.play(AssetSource(assetPath), volume: volume);
    } catch (_) {
      _playing = false;
      rethrow;
    }
  }

  @override
  Future<void> setVolume(double volume) => _player.setVolume(volume);

  @override
  Future<void> stop() async {
    _playing = false;
    await _player.stop();
  }

  @override
  Future<void> dispose() async {
    _playing = false;
    await _sub.cancel();
    await _player.dispose();
  }
}

final class _PcmSlot {
  _PcmSlot(this.player);
  final Gameplay2PcmPlayer player;
  bool busy = false;
  int token = 0;
}

/// Three buses: explosion tails, one voice, and short SFX.
/// A busy explosion player is never stopped to free a slot.
final class AssetGameplay2Audio implements Gameplay2Audio {
  AssetGameplay2Audio({
    Gameplay2PcmPlayer Function()? playerFactory,
    this.cacheLoadAll,
    Gameplay2AudioMix? mix,
    this.manualClock = false,
  }) : _playerFactory = playerFactory ?? AvGameplay2PcmPlayer.new,
       director = Gameplay2PlaybackDirector(
         mix: mix ?? const Gameplay2AudioMix(),
       ) {
    if (!manualClock) _clock.start();
  }

  final Gameplay2PlaybackDirector director;
  final Gameplay2PcmPlayer Function() _playerFactory;

  @visibleForTesting
  final Future<void> Function(List<String> paths)? cacheLoadAll;

  @visibleForTesting
  final bool manualClock;

  final List<_PcmSlot> _explosions = [];
  final List<_PcmSlot> _sfx = [];
  _PcmSlot? _voice;
  bool _muted = false;
  bool _disposed = false;
  bool _prepared = false;
  int _playbackEpoch = 0;
  int _tokens = 0;
  Future<void>? _prepareFuture;
  Timer? _timer;
  final Stopwatch _clock = Stopwatch();
  int _clockMarkMs = 0;

  static const _maxExplosions = 10;
  static const _maxSfx = 4;

  @override
  bool get muted => _muted;

  @override
  set muted(bool value) {
    if (_muted == value) return;
    _muted = value;
    director.muted = value;
    if (value) {
      _playbackEpoch++;
      _timer?.cancel();
      director.invalidate();
      unawaited(_stopAll());
    }
  }

  @override
  bool get isPrepared => _prepared;

  @override
  Gameplay2AudioMix get mix => director.mix;

  @override
  Future<void> prepare() {
    if (_disposed) return Future<void>.value();
    if (_prepared) return Future<void>.value();
    return _prepareFuture ??= _runPrepare();
  }

  Future<void> _runPrepare() async {
    try {
      final paths = gameplay2SfxAssets.values.toList(growable: false);
      final loader = cacheLoadAll;
      if (loader != null) {
        await loader(paths);
      } else {
        await AudioCache.instance.loadAll(paths);
      }
      if (_disposed) return;
      _fill(_explosions, 5, _maxExplosions);
      _fill(_sfx, 2, _maxSfx);
      _voice ??= _tryCreate();
      _prepared = true;
    } catch (_) {
      _prepareFuture = null;
    }
  }

  void _fill(List<_PcmSlot> slots, int count, int max) {
    while (slots.length < count && slots.length < max) {
      final created = _tryCreate();
      if (created == null) return;
      slots.add(created);
    }
  }

  _PcmSlot? _tryCreate() {
    try {
      return _PcmSlot(_playerFactory());
    } catch (_) {
      return null;
    }
  }

  @override
  void beginResolution() {
    director.beginResolution();
  }

  @override
  void play(Gameplay2SfxId id) {
    if (_disposed) return;
    if (!_prepared) unawaited(prepare());
    _catchUp();
    director.playSfx(id);
    _pump();
  }

  @override
  void playClearWave({
    required int wave,
    required int totalWaves,
    required bool isFinal,
  }) {
    if (_disposed) return;
    if (!_prepared) unawaited(prepare());
    _catchUp();
    director.noteClearImpact(
      wave: wave,
      totalWaves: totalWaves,
      isFinal: isFinal,
    );
    _pump();
  }

  @override
  void applyMix(Gameplay2AudioMix mix) {
    director.applyMix(mix);
    _consumeVoiceStop();
    _applyGains();
    _armTimer();
  }

  @override
  void invalidate() {
    _playbackEpoch++;
    _timer?.cancel();
    director.invalidate();
    unawaited(_stopAll());
  }

  @override
  void background() {
    _playbackEpoch++;
    _timer?.cancel();
    director.background();
    unawaited(_stopAll());
  }

  @override
  void resume() {
    director.resume();
  }

  @override
  void dispose() {
    _disposed = true;
    _playbackEpoch++;
    _timer?.cancel();
    director.dispose();
    unawaited(_disposeAll());
  }

  @visibleForTesting
  void debugTick(int elapsedMs) {
    director.tick(elapsedMs);
    _pump();
  }

  void _pump() {
    _catchUp();
    _consumeVoiceStop();
    _drain();
    _applyGains();
    _armTimer();
  }

  void _catchUp() {
    if (manualClock || !_clock.isRunning) return;
    final now = _clock.elapsedMilliseconds;
    final elapsed = now - _clockMarkMs;
    _clockMarkMs = now;
    if (elapsed > 0) director.tick(elapsed);
  }

  void _consumeVoiceStop() {
    if (!director.consumeVoiceStop()) return;
    final voice = _voice;
    if (voice == null) return;
    voice.token = -1;
    voice.busy = false;
    unawaited(_quiet(voice.player));
  }

  void _drain() {
    final batch = director.takePlays();
    var explosions = 0;
    for (final request in batch) {
      if (request.bus == Gameplay2AudioBus.explosion) explosions++;
    }
    for (var i = 0; i < explosions; i++) {
      director.noteExplosionStarted();
    }
    for (final request in batch) {
      unawaited(
        _start(
          request,
          alreadyCounted: request.bus == Gameplay2AudioBus.explosion,
        ),
      );
    }
  }

  Future<void> _start(
    Gameplay2PlayRequest request, {
    required bool alreadyCounted,
  }) async {
    final epoch = _playbackEpoch;
    if (!_alive(epoch)) {
      _releaseCounted(request, alreadyCounted);
      return;
    }
    final slot = _acquire(request.bus);
    if (slot == null || !_alive(epoch)) {
      _releaseCounted(request, alreadyCounted);
      if (request.bus == Gameplay2AudioBus.voice) {
        director.noteVoiceDropped();
      }
      return;
    }
    final token = ++_tokens;
    slot
      ..busy = true
      ..token = token;
    slot.player.onComplete = () {
      if (slot.token != token) return;
      slot.busy = false;
      if (request.bus == Gameplay2AudioBus.explosion) {
        director.noteExplosionEnded();
      } else if (request.bus == Gameplay2AudioBus.voice) {
        director.onVoiceCompleted();
      }
      if (_alive(epoch)) _pump();
    };
    try {
      _applyGains();
      await slot.player.play(
        request.assetPath,
        volume: _volumeFor(request.bus),
      );
      if (!_alive(epoch)) {
        slot.token = -1;
        slot.busy = false;
        _releaseCounted(request, alreadyCounted);
        await _quiet(slot.player);
        return;
      }
      _applyGains();
    } catch (_) {
      if (slot.token == token) {
        slot.busy = false;
        _releaseCounted(request, alreadyCounted);
        if (request.bus == Gameplay2AudioBus.voice) {
          director.noteVoiceDropped();
        }
      }
    }
  }

  void _releaseCounted(Gameplay2PlayRequest request, bool alreadyCounted) {
    if (alreadyCounted && request.bus == Gameplay2AudioBus.explosion) {
      director.noteExplosionEnded();
    }
  }

  bool _alive(int epoch) =>
      !_disposed &&
      !_muted &&
      !director.backgrounded &&
      epoch == _playbackEpoch;

  _PcmSlot? _acquire(Gameplay2AudioBus bus) {
    if (bus == Gameplay2AudioBus.voice) {
      _voice ??= _tryCreate();
      final voice = _voice;
      if (voice == null || voice.busy) return null;
      return voice;
    }
    final slots = bus == Gameplay2AudioBus.explosion ? _explosions : _sfx;
    final max = bus == Gameplay2AudioBus.explosion ? _maxExplosions : _maxSfx;
    for (final slot in slots) {
      if (!slot.busy) return slot;
    }
    if (slots.length >= max) return null;
    final created = _tryCreate();
    if (created == null) return null;
    slots.add(created);
    return created;
  }

  double _volumeFor(Gameplay2AudioBus bus) => switch (bus) {
    Gameplay2AudioBus.explosion => director.explosionLinear,
    Gameplay2AudioBus.voice => director.voiceLinear,
    Gameplay2AudioBus.sfx => director.sfxLinear,
  };

  void _applyGains() {
    for (final slot in _explosions) {
      if (!slot.busy) continue;
      unawaited(_gain(slot.player, director.explosionLinear));
    }
    for (final slot in _sfx) {
      if (!slot.busy) continue;
      unawaited(_gain(slot.player, director.sfxLinear));
    }
    final voice = _voice;
    if (voice != null && voice.busy) {
      unawaited(_gain(voice.player, director.voiceLinear));
    }
  }

  Future<void> _gain(Gameplay2PcmPlayer player, double volume) async {
    try {
      await player.setVolume(volume);
    } catch (_) {}
  }

  Future<void> _quiet(Gameplay2PcmPlayer player) async {
    try {
      await player.stop();
    } catch (_) {}
  }

  void _armTimer() {
    _timer?.cancel();
    _timer = null;
    if (manualClock || _disposed || _muted || director.backgrounded) return;
    if (director.rampActive) {
      _timer = Timer(const Duration(milliseconds: 16), _onTimer);
      return;
    }
    final wait = director.millisecondsUntilPending;
    if (wait == null) return;
    _timer = Timer(Duration(milliseconds: wait == 0 ? 1 : wait), _onTimer);
  }

  void _onTimer() {
    _pump();
  }

  Future<void> _stopAll() async {
    final slots = <_PcmSlot>[..._explosions, ..._sfx, ?_voice];
    for (final slot in slots) {
      slot.token = -1;
      slot.busy = false;
      await _quiet(slot.player);
    }
  }

  Future<void> _disposeAll() async {
    final slots = <_PcmSlot>[..._explosions, ..._sfx, ?_voice];
    _explosions.clear();
    _sfx.clear();
    _voice = null;
    for (final slot in slots) {
      slot.token = -1;
      slot.busy = false;
      await _quiet(slot.player);
      try {
        await slot.player.dispose();
      } catch (_) {}
    }
  }
}
