import 'dart:async';

import 'package:flutter/services.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';

/// Staging comparison. The global haptic preference overrides every style.
enum Gameplay2HapticStyle { legacy, progressive, disabled }

/// One transient pulse. [intensity] and [sharpness] are 0..1.
///
/// Sharpness values are initial Studio tuning, not a frozen owner mix.
final class Gameplay2HapticPulse {
  const Gameplay2HapticPulse(this.onsetMs, this.intensity, this.sharpness);

  final int onsetMs;
  final double intensity;
  final double sharpness;
}

/// A progressive pattern. [id] is `place`, `w1`..`w5`, `special`, or `bonus`.
final class Gameplay2HapticPattern {
  const Gameplay2HapticPattern(this.id, this.pulses);

  final String id;
  final List<Gameplay2HapticPulse> pulses;

  int get wave {
    if (!id.startsWith('w')) return 0;
    return int.tryParse(id.substring(1)) ?? 0;
  }
}

/// Owner-supplied onsets and intensities. Sharpness rises with the wave.
const gameplay2PlacementHaptic = Gameplay2HapticPattern('place', [
  Gameplay2HapticPulse(0, 0.22, 0.28),
]);

const gameplay2WaveHaptics = <Gameplay2HapticPattern>[
  Gameplay2HapticPattern('w1', [Gameplay2HapticPulse(0, 0.48, 0.40)]),
  Gameplay2HapticPattern('w2', [
    Gameplay2HapticPulse(0, 0.38, 0.46),
    Gameplay2HapticPulse(65, 0.62, 0.64),
  ]),
  Gameplay2HapticPattern('w3', [
    Gameplay2HapticPulse(0, 0.38, 0.48),
    Gameplay2HapticPulse(55, 0.55, 0.62),
    Gameplay2HapticPulse(115, 0.76, 0.80),
  ]),
  Gameplay2HapticPattern('w4', [
    Gameplay2HapticPulse(0, 0.42, 0.50),
    Gameplay2HapticPulse(55, 0.57, 0.64),
    Gameplay2HapticPulse(110, 0.73, 0.78),
    Gameplay2HapticPulse(175, 0.90, 0.94),
  ]),
  Gameplay2HapticPattern('w5', [
    Gameplay2HapticPulse(0, 0.45, 0.52),
    Gameplay2HapticPulse(45, 0.60, 0.66),
    Gameplay2HapticPulse(95, 0.78, 0.80),
    Gameplay2HapticPulse(150, 0.94, 0.92),
    Gameplay2HapticPulse(220, 1.00, 1.00),
  ]),
];

const gameplay2SpecialHaptic = Gameplay2HapticPattern('special', [
  Gameplay2HapticPulse(0, 0.30, 0.36),
]);

const gameplay2BonusHaptic = Gameplay2HapticPattern('bonus', [
  Gameplay2HapticPulse(0, 0.36, 0.40),
]);

/// Wave 5+ reuses the five-pulse pattern. Wave numbers below 1 map to wave 1.
Gameplay2HapticPattern gameplay2WavePattern(int wave) {
  if (wave <= 1) return gameplay2WaveHaptics[0];
  if (wave >= 5) return gameplay2WaveHaptics[4];
  return gameplay2WaveHaptics[wave - 1];
}

Gameplay2HapticPattern scaleGameplay2Haptic(
  Gameplay2HapticPattern pattern,
  double intensity,
) {
  final scale = intensity.clamp(0.0, 1.0);
  return Gameplay2HapticPattern(pattern.id, [
    for (final pulse in pattern.pulses)
      Gameplay2HapticPulse(
        pulse.onsetMs,
        (pulse.intensity * scale).clamp(0.0, 1.0),
        pulse.sharpness.clamp(0.0, 1.0),
      ),
  ]);
}

/// Platform bridge. A new [play] cancels any pattern still running.
abstract class Gameplay2HapticTransport {
  bool get supported;

  Future<void> prepare();

  void play(
    Gameplay2HapticPattern pattern, {
    required void Function() onUnsupported,
  });

  void cancel();

  void dispose();
}

/// Records decisions. Tests never touch Core Haptics or the vibrator.
final class RecordingHapticTransport implements Gameplay2HapticTransport {
  RecordingHapticTransport({this.supported = true});

  @override
  bool supported;

  final List<Gameplay2HapticPattern> plays = [];
  int cancels = 0;
  var disposed = false;

  @override
  Future<void> prepare() async {}

  @override
  void play(
    Gameplay2HapticPattern pattern, {
    required void Function() onUnsupported,
  }) {
    if (!supported) {
      onUnsupported();
      return;
    }
    plays.add(pattern);
  }

  @override
  void cancel() {
    cancels += 1;
  }

  @override
  void dispose() {
    disposed = true;
    cancel();
  }
}

/// Core Haptics on iOS and waveform vibration on Android.
///
/// Channel: `pzd/gameplay2_haptics`. No third-party plugin.
final class NativeGameplay2HapticTransport implements Gameplay2HapticTransport {
  NativeGameplay2HapticTransport({MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('pzd/gameplay2_haptics');

  static const channelName = 'pzd/gameplay2_haptics';

  final MethodChannel _channel;

  @override
  bool supported = true;

  var _prepared = false;

  @override
  Future<void> prepare() async {
    if (_prepared) return;
    _prepared = true;
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('prepare');
      supported = raw?['supported'] != false;
    } catch (_) {
      supported = false;
    }
  }

  @override
  void play(
    Gameplay2HapticPattern pattern, {
    required void Function() onUnsupported,
  }) {
    if (!supported) {
      onUnsupported();
      return;
    }
    unawaited(_play(pattern, onUnsupported));
  }

  Future<void> _play(
    Gameplay2HapticPattern pattern,
    void Function() onUnsupported,
  ) async {
    try {
      final raw = await _channel.invokeMapMethod<String, Object?>('play', {
        'pulses': [
          for (final pulse in pattern.pulses)
            {
              'onsetMs': pulse.onsetMs,
              'intensity': pulse.intensity,
              'sharpness': pulse.sharpness,
            },
        ],
      });
      if (raw?['supported'] == false) {
        supported = false;
        onUnsupported();
        return;
      }
      if (raw?['played'] != true) onUnsupported();
    } catch (_) {
      onUnsupported();
    }
  }

  @override
  void cancel() {
    unawaited(_invoke('cancel'));
  }

  @override
  void dispose() {
    cancel();
    unawaited(_invoke('dispose'));
  }

  Future<void> _invoke(String method) async {
    try {
      await _channel.invokeMethod<void>(method);
    } catch (_) {}
  }
}

/// One progressive or legacy cue per authoritative timeline event.
///
/// A new pattern cancels pulses that have not fired yet. Nothing here waits
/// on the engine, the board, or the audio clock.
final class Gameplay2HapticDirector {
  Gameplay2HapticDirector({
    Gameplay2HapticTransport? transport,
    this.globalEnabled = true,
    this.style = Gameplay2HapticStyle.progressive,
    this.intensity = 1,
    void Function(Gameplay2HapticPattern pattern)? unsupportedFallback,
  }) : transport = transport ?? RecordingHapticTransport(),
       _unsupportedFallback = unsupportedFallback ?? _deviceFallback;

  final Gameplay2HapticTransport transport;
  final void Function(Gameplay2HapticPattern pattern) _unsupportedFallback;

  bool globalEnabled;
  Gameplay2HapticStyle style;

  /// 0.50–1.00. Scales intensity only. Peaks in the table are already 1.0.
  double intensity;

  final List<Gameplay2HapticPattern> patterns = [];
  final List<String> legacyCues = [];
  final List<String> fallbacks = [];

  var _disposed = false;

  bool get _allowed =>
      globalEnabled && style != Gameplay2HapticStyle.disabled && !_disposed;

  void prepare() {
    unawaited(transport.prepare());
  }

  void handle(Gameplay2Event event) {
    final pattern = switch (event.kind) {
      Gameplay2EventKind.placementAccepted => gameplay2PlacementHaptic,
      Gameplay2EventKind.clearImpact => gameplay2WavePattern(event.wave ?? 1),
      Gameplay2EventKind.specialActivation => gameplay2SpecialHaptic,
      Gameplay2EventKind.bonusGrant => gameplay2BonusHaptic,
      _ => null,
    };
    if (pattern == null) return;
    emit(pattern);
  }

  /// Studio preview. Uses the progressive table unless playback is suppressed.
  void previewWave(int wave) {
    if (!globalEnabled || style == Gameplay2HapticStyle.disabled || _disposed) {
      return;
    }
    _dispatch(scaleGameplay2Haptic(gameplay2WavePattern(wave), intensity));
  }

  void emit(Gameplay2HapticPattern pattern) {
    if (!_allowed) return;
    if (style == Gameplay2HapticStyle.legacy) {
      transport.cancel();
      legacyCues.add(pattern.id);
      _legacyImpact(pattern.id);
      return;
    }
    _dispatch(scaleGameplay2Haptic(pattern, intensity));
  }

  void cancel() {
    transport.cancel();
  }

  void dispose() {
    _disposed = true;
    transport.dispose();
  }

  void _dispatch(Gameplay2HapticPattern pattern) {
    transport.cancel();
    if (!transport.supported) {
      fallbacks.add(pattern.id);
      _unsupportedFallback(pattern);
      return;
    }
    patterns.add(pattern);
    transport.play(
      pattern,
      onUnsupported: () {
        if (patterns.isNotEmpty && identical(patterns.last, pattern)) {
          patterns.removeLast();
        }
        fallbacks.add(pattern.id);
        _unsupportedFallback(pattern);
      },
    );
  }

  void _legacyImpact(String id) {
    try {
      switch (id) {
        case 'place':
          HapticFeedback.selectionClick();
        case 'special':
          HapticFeedback.lightImpact();
        case 'w4' || 'w5' || 'bonus':
          HapticFeedback.mediumImpact();
        default:
          HapticFeedback.mediumImpact();
      }
    } catch (_) {}
  }

  static void _deviceFallback(Gameplay2HapticPattern pattern) {
    final peak = pattern.pulses.fold<double>(
      0,
      (max, pulse) => pulse.intensity > max ? pulse.intensity : max,
    );
    try {
      if (peak < 0.35) {
        HapticFeedback.selectionClick();
      } else if (peak < 0.6) {
        HapticFeedback.lightImpact();
      } else if (peak < 0.85) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.heavyImpact();
      }
    } catch (_) {}
  }
}
