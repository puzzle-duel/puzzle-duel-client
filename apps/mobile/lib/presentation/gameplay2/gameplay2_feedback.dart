import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// Gameplay 2.0 SFX / voice event ids (preloaded asset-backed).
enum Gameplay2SfxId {
  place,
  reject,
  clear,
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

/// Asset paths relative to Flutter asset bundle (apps/mobile/assets/).
const gameplay2SfxAssets = <Gameplay2SfxId, String>{
  Gameplay2SfxId.place: 'sfx/place.wav',
  Gameplay2SfxId.reject: 'sfx/reject.wav',
  Gameplay2SfxId.clear: 'sfx/clear.wav',
  Gameplay2SfxId.wild: 'sfx/g2_wild.wav',
  Gameplay2SfxId.bomb: 'sfx/g2_bomb.wav',
  Gameplay2SfxId.lightning: 'sfx/g2_lightning.wav',
  Gameplay2SfxId.multiplier: 'sfx/g2_multiplier.wav',
  Gameplay2SfxId.combo: 'sfx/g2_combo.wav',
  Gameplay2SfxId.bonus: 'sfx/g2_bonus.wav',
  Gameplay2SfxId.voiceBravo: 'sfx/voice_bravo.wav',
  Gameplay2SfxId.voiceHarika: 'sfx/voice_harika.wav',
  Gameplay2SfxId.voiceEfsane: 'sfx/voice_efsane.wav',
  Gameplay2SfxId.voiceInanilmaz: 'sfx/voice_inanilmaz.wav',
};

Gameplay2SfxId? comboVoiceForWave(int wave) => switch (wave) {
  2 => Gameplay2SfxId.voiceBravo,
  3 => Gameplay2SfxId.voiceHarika,
  4 => Gameplay2SfxId.voiceEfsane,
  _ => wave >= 5 ? Gameplay2SfxId.voiceInanilmaz : null,
};

/// Maps timeline events to audible SFX ids (including TR combo voices).
List<Gameplay2SfxId> sfxPlanFor(Gameplay2Timeline timeline) {
  final out = <Gameplay2SfxId>[];
  for (final e in timeline.events) {
    switch (e.kind) {
      case Gameplay2EventKind.placementAccepted:
        out.add(Gameplay2SfxId.place);
      case Gameplay2EventKind.clearImpact:
        out.add(Gameplay2SfxId.clear);
      case Gameplay2EventKind.specialActivation:
        out.add(switch (e.activationKind) {
          V4PieceKind.wild => Gameplay2SfxId.wild,
          V4PieceKind.bomb => Gameplay2SfxId.bomb,
          V4PieceKind.lightning => Gameplay2SfxId.lightning,
          V4PieceKind.multiplier => Gameplay2SfxId.multiplier,
          _ => Gameplay2SfxId.clear,
        });
      case Gameplay2EventKind.comboAnnounce:
        out.add(Gameplay2SfxId.combo);
        final voice = comboVoiceForWave(e.comboTier ?? e.wave ?? 0);
        if (voice != null) out.add(voice);
      case Gameplay2EventKind.bonusGrant:
        out.add(Gameplay2SfxId.bonus);
      default:
        break;
    }
  }
  return out;
}

/// Preloaded Gameplay 2.0 audio layer. Honors shared mute via optional [GameSfx].
abstract class Gameplay2Audio {
  bool get muted;
  set muted(bool value);
  bool get isPrepared;
  Future<void> prepare();
  void play(Gameplay2SfxId id);
  void dispose();
}

/// Records plays for tests without native I/O.
final class RecordingGameplay2Audio implements Gameplay2Audio {
  final List<Gameplay2SfxId> events = [];
  bool _muted = false;
  bool _prepared = true;

  @override
  bool get muted => _muted;

  @override
  set muted(bool value) => _muted = value;

  @override
  bool get isPrepared => _prepared;

  @override
  Future<void> prepare() async {
    _prepared = true;
  }

  @override
  void play(Gameplay2SfxId id) {
    if (_muted) return;
    events.add(id);
  }

  @override
  void dispose() {}
}

/// Asset-backed preloaded player integrated with existing sound settings.
final class AssetGameplay2Audio implements Gameplay2Audio {
  AssetGameplay2Audio({
    GameSfx? hostSfx,
    AudioPlayer Function()? playerFactory,
    this.playOverride,
    this.cacheLoadAll,
    int poolSize = 3,
  }) : _hostSfx = hostSfx,
       _playerFactory = playerFactory ?? AudioPlayer.new,
       _poolSize = poolSize.clamp(2, 4);

  final GameSfx? _hostSfx;
  final AudioPlayer Function() _playerFactory;
  final int _poolSize;

  @visibleForTesting
  final Future<void> Function(String assetPath, double volume)? playOverride;

  @visibleForTesting
  final Future<void> Function(List<String> paths)? cacheLoadAll;

  final List<AudioPlayer> _pool = [];
  final List<Gameplay2SfxId> played = [];
  bool _muted = false;
  bool _disposed = false;
  bool _prepared = false;
  int _epoch = 0;
  Future<void>? _prepareFuture;

  @override
  bool get muted => _hostSfx?.muted ?? _muted;

  @override
  set muted(bool value) {
    _muted = value;
    if (_hostSfx != null) _hostSfx.muted = value;
    _epoch++;
  }

  @override
  bool get isPrepared => _prepared;

  @override
  Future<void> prepare() {
    if (_disposed || muted) return Future<void>.value();
    if (_prepared) return Future<void>.value();
    return _prepareFuture ??= _runPrepare();
  }

  Future<void> _runPrepare() async {
    final epoch = _epoch;
    try {
      final paths = gameplay2SfxAssets.values.toList(growable: false);
      final loader = cacheLoadAll;
      if (loader != null) {
        await loader(paths);
      } else if (playOverride == null) {
        await AudioCache.instance.loadAll(paths);
      }
      if (_disposed || epoch != _epoch) return;

      if (playOverride == null) {
        while (_pool.length < _poolSize && !_disposed && epoch == _epoch) {
          final player = _playerFactory();
          if (_disposed) {
            // ignore: discarded_futures
            player.dispose();
            return;
          }
          _pool.add(player);
          try {
            await player.setSource(
              AssetSource(gameplay2SfxAssets[Gameplay2SfxId.place]!),
            );
          } catch (_) {}
        }
      }
      if (_disposed || epoch != _epoch) return;
      _prepared = true;
    } catch (_) {
      _prepareFuture = null;
    }
  }

  @override
  void play(Gameplay2SfxId id) {
    if (_disposed || muted) return;
    played.add(id);
    if (!_prepared) {
      // ignore: discarded_futures
      prepare();
    }

    // Keep place/reject/clear on shared GameSfx so settings + legacy feel align.
    if (_hostSfx != null) {
      switch (id) {
        case Gameplay2SfxId.place:
          _hostSfx.play(GameSfxEvent.place);
          return;
        case Gameplay2SfxId.reject:
          _hostSfx.play(GameSfxEvent.reject);
          return;
        case Gameplay2SfxId.clear:
          _hostSfx.play(GameSfxEvent.clear);
          return;
        default:
          break;
      }
    }

    final path = gameplay2SfxAssets[id];
    if (path == null) return;
    final volume = _volumeFor(id);
    final override = playOverride;
    final epoch = _epoch;
    scheduleMicrotask(() {
      runZonedGuarded(() {
        // ignore: discarded_futures
        _playAsset(path, volume, epoch: epoch);
      }, (_, __) {});
    });
    if (override != null) {
      // override path also scheduled above when playOverride set inside _playAsset
    }
  }

  Future<void> _playAsset(
    String path,
    double volume, {
    required int epoch,
  }) async {
    try {
      if (_disposed || muted || epoch != _epoch) return;
      final override = playOverride;
      if (override != null) {
        await override(path, volume);
        return;
      }
      final player = _acquire();
      if (player == null) return;
      if (_disposed || muted || epoch != _epoch) return;
      await player.stop();
      if (_disposed || muted || epoch != _epoch) return;
      await player.play(AssetSource(path), volume: volume);
    } catch (_) {}
  }

  AudioPlayer? _acquire() {
    if (_disposed || muted) return null;
    try {
      if (_pool.isEmpty) {
        final created = _playerFactory();
        if (_disposed) {
          // ignore: discarded_futures
          created.dispose();
          return null;
        }
        _pool.add(created);
      }
      final next = _pool.removeAt(0);
      _pool.add(next);
      return next;
    } catch (_) {
      return null;
    }
  }

  double _volumeFor(Gameplay2SfxId id) => switch (id) {
    Gameplay2SfxId.voiceBravo ||
    Gameplay2SfxId.voiceHarika ||
    Gameplay2SfxId.voiceEfsane ||
    Gameplay2SfxId.voiceInanilmaz => 0.92,
    Gameplay2SfxId.bomb || Gameplay2SfxId.lightning => 0.82,
    _ => 0.74,
  };

  @override
  void dispose() {
    _disposed = true;
    _epoch++;
    _prepareFuture = null;
    _prepared = false;
    final players = List<AudioPlayer>.from(_pool);
    _pool.clear();
    for (final p in players) {
      // ignore: discarded_futures
      Future<void>(() async {
        try {
          await p.stop();
        } catch (_) {}
        try {
          await p.dispose();
        } catch (_) {}
      });
    }
  }
}

/// Best-effort haptic plan. Failures must never affect move outcomes.
Future<void> playHapticForEvent(
  Gameplay2Event event, {
  required bool enabled,
}) async {
  if (!enabled) return;
  try {
    switch (event.kind) {
      case Gameplay2EventKind.placementAccepted:
        await HapticFeedback.selectionClick();
      case Gameplay2EventKind.clearImpact:
        await HapticFeedback.mediumImpact();
      case Gameplay2EventKind.comboAnnounce:
        await HapticFeedback.heavyImpact();
      case Gameplay2EventKind.specialActivation:
        await HapticFeedback.lightImpact();
      case Gameplay2EventKind.bonusGrant:
        await HapticFeedback.mediumImpact();
      default:
        break;
    }
  } catch (_) {
    // Capability/platform gaps are non-fatal.
  }
}
