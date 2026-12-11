import 'dart:async';

import 'package:flutter/services.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';

/// Staging comparison. The global haptic preference overrides every style.
enum Gameplay2HapticStyle { legacy, progressive, disabled }

/// One transient pulse. [intensity] and [sharpness] are 0..1.
final class Gameplay2HapticPulse {
  const Gameplay2HapticPulse(this.onsetMs, this.intensity, this.sharpness);

  final int onsetMs;
  final double intensity;
  final double sharpness;
}

enum Gameplay2HapticEventKind { transient, continuous }

/// One point on a continuous intensity and sharpness curve.
final class Gameplay2HapticEnvelopePoint {
  const Gameplay2HapticEnvelopePoint(
    this.timeMs,
    this.intensity,
    this.sharpness,
  );

  final int timeMs;
  final double intensity;
  final double sharpness;
}

/// A transient impact or a continuous resonance segment.
final class Gameplay2HapticEvent {
  const Gameplay2HapticEvent.transient(
    this.onsetMs,
    this.intensity,
    this.sharpness,
  ) : kind = Gameplay2HapticEventKind.transient,
      durationMs = 0,
      envelope = const [];

  const Gameplay2HapticEvent.continuous(
    this.onsetMs,
    this.durationMs,
    this.envelope, {
    this.intensity = 0,
    this.sharpness = 0,
  }) : kind = Gameplay2HapticEventKind.continuous;

  final Gameplay2HapticEventKind kind;
  final int onsetMs;
  final int durationMs;
  final double intensity;
  final double sharpness;
  final List<Gameplay2HapticEnvelopePoint> envelope;

  Map<String, Object?> toChannelMap() => {
    'kind': kind.name,
    'onsetMs': onsetMs,
    'durationMs': durationMs,
    'intensity': intensity,
    'sharpness': sharpness,
    'envelope': [
      for (final point in envelope)
        {
          'timeMs': point.timeMs,
          'intensity': point.intensity,
          'sharpness': point.sharpness,
        },
    ],
  };
}

/// A progressive pattern. [id] is `place`, `w1`..`w6`, `special`, or `bonus`.
///
/// [pulses] remains the transient impacts. [events] is the full native score
/// when the tier uses continuous resonance. An empty [events] list means the
/// platform should play [pulses] as transients.
final class Gameplay2HapticPattern {
  const Gameplay2HapticPattern(this.id, this.pulses, {this.events = const []});

  final String id;
  final List<Gameplay2HapticPulse> pulses;
  final List<Gameplay2HapticEvent> events;

  int get wave {
    if (!id.startsWith('w')) return 0;
    return int.tryParse(id.substring(1)) ?? 0;
  }

  /// W6, W5, W4, W3, W2, W1, then bonus/special, then placement.
  int get priority => switch (id) {
    'w6' => 60,
    'w5' => 50,
    'w4' => 40,
    'w3' => 30,
    'w2' => 20,
    'w1' => 10,
    'bonus' || 'special' => 6,
    _ => 1,
  };

  int get durationMs {
    var end = 0;
    for (final pulse in pulses) {
      if (pulse.onsetMs > end) end = pulse.onsetMs;
    }
    for (final event in events) {
      final at = event.onsetMs + event.durationMs;
      if (at > end) end = at;
    }
    return end;
  }

  double get peakIntensity {
    var peak = 0.0;
    for (final pulse in pulses) {
      if (pulse.intensity > peak) peak = pulse.intensity;
    }
    for (final event in events) {
      if (event.intensity > peak) peak = event.intensity;
      for (final point in event.envelope) {
        if (point.intensity > peak) peak = point.intensity;
      }
    }
    return peak;
  }
}

/// The previous İNANILMAZ table. It is now the W2 / BRAVO pattern, unchanged.
const gameplay2FormerInanilmazPulses = <Gameplay2HapticPulse>[
  Gameplay2HapticPulse(0, 0.45, 0.52),
  Gameplay2HapticPulse(45, 0.60, 0.66),
  Gameplay2HapticPulse(95, 0.78, 0.80),
  Gameplay2HapticPulse(150, 0.94, 0.92),
  Gameplay2HapticPulse(220, 1.00, 1.00),
];

const gameplay2PlacementHaptic = Gameplay2HapticPattern('place', [
  Gameplay2HapticPulse(0, 0.22, 0.28),
]);

const gameplay2WaveHaptics = <Gameplay2HapticPattern>[
  Gameplay2HapticPattern('w1', [Gameplay2HapticPulse(0, 0.48, 0.40)]),
  Gameplay2HapticPattern('w2', gameplay2FormerInanilmazPulses),
  Gameplay2HapticPattern(
    'w3',
    [
      Gameplay2HapticPulse(0, 0.92, 0.70),
      Gameplay2HapticPulse(250, 1.00, 0.88),
    ],
    events: [
      Gameplay2HapticEvent.transient(0, 0.92, 0.70),
      Gameplay2HapticEvent.continuous(
        0,
        210,
        [
          Gameplay2HapticEnvelopePoint(0, 0.40, 0.30),
          Gameplay2HapticEnvelopePoint(105, 0.74, 0.50),
          Gameplay2HapticEnvelopePoint(210, 0.56, 0.36),
        ],
        intensity: 0.40,
        sharpness: 0.30,
      ),
      Gameplay2HapticEvent.transient(250, 1.00, 0.88),
      Gameplay2HapticEvent.continuous(
        268,
        102,
        [
          Gameplay2HapticEnvelopePoint(0, 0.50, 0.28),
          Gameplay2HapticEnvelopePoint(102, 0.10, 0.16),
        ],
        intensity: 0.50,
        sharpness: 0.28,
      ),
    ],
  ),
  Gameplay2HapticPattern(
    'w4',
    [
      Gameplay2HapticPulse(0, 1.00, 0.42),
      Gameplay2HapticPulse(210, 1.00, 0.90),
    ],
    events: [
      Gameplay2HapticEvent.transient(0, 1.00, 0.42),
      Gameplay2HapticEvent.continuous(
        0,
        300,
        [
          Gameplay2HapticEnvelopePoint(0, 0.50, 0.22),
          Gameplay2HapticEnvelopePoint(140, 0.84, 0.36),
          Gameplay2HapticEnvelopePoint(300, 0.68, 0.28),
        ],
        intensity: 0.50,
        sharpness: 0.22,
      ),
      Gameplay2HapticEvent.transient(210, 1.00, 0.90),
      Gameplay2HapticEvent.continuous(
        320,
        170,
        [
          Gameplay2HapticEnvelopePoint(0, 0.48, 0.20),
          Gameplay2HapticEnvelopePoint(170, 0.06, 0.10),
        ],
        intensity: 0.48,
        sharpness: 0.20,
      ),
    ],
  ),
  Gameplay2HapticPattern(
    'w5',
    [
      Gameplay2HapticPulse(0, 1.00, 1.00),
      Gameplay2HapticPulse(150, 1.00, 0.94),
      Gameplay2HapticPulse(280, 0.96, 0.90),
    ],
    events: [
      Gameplay2HapticEvent.transient(0, 1.00, 1.00),
      Gameplay2HapticEvent.continuous(
        0,
        150,
        [
          Gameplay2HapticEnvelopePoint(0, 0.80, 0.42),
          Gameplay2HapticEnvelopePoint(75, 1.00, 0.60),
          Gameplay2HapticEnvelopePoint(150, 0.88, 0.48),
        ],
        intensity: 0.80,
        sharpness: 0.42,
      ),
      Gameplay2HapticEvent.transient(150, 1.00, 0.94),
      Gameplay2HapticEvent.continuous(
        150,
        130,
        [
          Gameplay2HapticEnvelopePoint(0, 0.72, 0.38),
          Gameplay2HapticEnvelopePoint(65, 0.90, 0.70),
          Gameplay2HapticEnvelopePoint(130, 0.68, 0.46),
        ],
        intensity: 0.72,
        sharpness: 0.38,
      ),
      Gameplay2HapticEvent.transient(280, 0.96, 0.90),
      Gameplay2HapticEvent.continuous(
        280,
        170,
        [
          Gameplay2HapticEnvelopePoint(0, 0.60, 0.32),
          Gameplay2HapticEnvelopePoint(85, 0.36, 0.22),
          Gameplay2HapticEnvelopePoint(170, 0.16, 0.14),
        ],
        intensity: 0.60,
        sharpness: 0.32,
      ),
      Gameplay2HapticEvent.continuous(
        450,
        230,
        [
          Gameplay2HapticEnvelopePoint(0, 0.18, 0.12),
          Gameplay2HapticEnvelopePoint(230, 0.0, 0.06),
        ],
        intensity: 0.18,
        sharpness: 0.12,
      ),
    ],
  ),
  Gameplay2HapticPattern(
    'w6',
    [
      Gameplay2HapticPulse(0, 1.00, 1.00),
      Gameplay2HapticPulse(120, 1.00, 1.00),
      Gameplay2HapticPulse(260, 1.00, 0.98),
      Gameplay2HapticPulse(430, 1.00, 0.90),
    ],
    events: [
      Gameplay2HapticEvent.transient(0, 1.00, 1.00),
      Gameplay2HapticEvent.continuous(
        0,
        430,
        [
          Gameplay2HapticEnvelopePoint(0, 0.92, 0.60),
          Gameplay2HapticEnvelopePoint(80, 1.00, 0.76),
          Gameplay2HapticEnvelopePoint(200, 1.00, 0.80),
          Gameplay2HapticEnvelopePoint(330, 1.00, 0.72),
          Gameplay2HapticEnvelopePoint(430, 0.92, 0.62),
        ],
        intensity: 1.00,
        sharpness: 0.60,
      ),
      Gameplay2HapticEvent.transient(120, 1.00, 1.00),
      Gameplay2HapticEvent.transient(260, 1.00, 0.98),
      Gameplay2HapticEvent.transient(430, 1.00, 0.90),
      Gameplay2HapticEvent.continuous(
        430,
        320,
        [
          Gameplay2HapticEnvelopePoint(0, 0.92, 0.62),
          Gameplay2HapticEnvelopePoint(120, 0.75, 0.48),
          Gameplay2HapticEnvelopePoint(240, 0.34, 0.24),
          Gameplay2HapticEnvelopePoint(320, 0.0, 0.06),
        ],
        intensity: 1.00,
        sharpness: 0.62,
      ),
    ],
  ),
];

const gameplay2SpecialHaptic = Gameplay2HapticPattern('special', [
  Gameplay2HapticPulse(0, 0.30, 0.36),
]);

const gameplay2BonusHaptic = Gameplay2HapticPattern('bonus', [
  Gameplay2HapticPulse(0, 0.36, 0.40),
]);

/// Wave 6+ reuses the Unstoppable pattern. Wave numbers below 1 map to wave 1.
Gameplay2HapticPattern gameplay2WavePattern(int wave) {
  if (wave <= 1) return gameplay2WaveHaptics[0];
  if (wave >= 6) return gameplay2WaveHaptics[5];
  return gameplay2WaveHaptics[wave - 1];
}

bool _unit(double value) => value.isFinite && value >= 0 && value <= 1;

/// Finite values, 0..1 intensity and sharpness, bounded duration, ordered curves.
bool gameplay2HapticPatternValid(Gameplay2HapticPattern pattern) {
  if (pattern.durationMs > 750) return false;
  var previousPulse = -1;
  for (final pulse in pattern.pulses) {
    if (pulse.onsetMs < 0 || pulse.onsetMs <= previousPulse) return false;
    if (!_unit(pulse.intensity) || !_unit(pulse.sharpness)) return false;
    previousPulse = pulse.onsetMs;
  }
  for (final event in pattern.events) {
    if (event.onsetMs < 0 || event.durationMs < 0) return false;
    if (event.onsetMs + event.durationMs > 750) return false;
    if (!_unit(event.intensity) || !_unit(event.sharpness)) return false;
    if (event.kind == Gameplay2HapticEventKind.transient) {
      if (event.durationMs != 0 || event.envelope.isNotEmpty) return false;
      continue;
    }
    if (event.durationMs <= 0 || event.envelope.length < 2) return false;
    var previous = -1;
    for (final point in event.envelope) {
      if (point.timeMs < 0 || point.timeMs <= previous) return false;
      if (point.timeMs > event.durationMs) return false;
      if (!_unit(point.intensity) || !_unit(point.sharpness)) return false;
      previous = point.timeMs;
    }
  }
  return true;
}

Gameplay2HapticEvent _scaleEvent(Gameplay2HapticEvent event, double scale) {
  if (event.kind == Gameplay2HapticEventKind.transient) {
    return Gameplay2HapticEvent.transient(
      event.onsetMs,
      (event.intensity * scale).clamp(0.0, 1.0),
      event.sharpness.clamp(0.0, 1.0),
    );
  }
  return Gameplay2HapticEvent.continuous(
    event.onsetMs,
    event.durationMs,
    [
      for (final point in event.envelope)
        Gameplay2HapticEnvelopePoint(
          point.timeMs,
          (point.intensity * scale).clamp(0.0, 1.0),
          point.sharpness.clamp(0.0, 1.0),
        ),
    ],
    intensity: (event.intensity * scale).clamp(0.0, 1.0),
    sharpness: event.sharpness.clamp(0.0, 1.0),
  );
}

Gameplay2HapticPattern scaleGameplay2Haptic(
  Gameplay2HapticPattern pattern,
  double intensity,
) {
  final scale = intensity.clamp(0.0, 1.0);
  return Gameplay2HapticPattern(
    pattern.id,
    [
      for (final pulse in pattern.pulses)
        Gameplay2HapticPulse(
          pulse.onsetMs,
          (pulse.intensity * scale).clamp(0.0, 1.0),
          pulse.sharpness.clamp(0.0, 1.0),
        ),
    ],
    events: [for (final event in pattern.events) _scaleEvent(event, scale)],
  );
}

/// Native `play` argument. Events win when present; pulses stay for W1/W2.
Map<String, Object?> gameplay2HapticChannelPayload(
  Gameplay2HapticPattern pattern,
) {
  final events = pattern.events.isNotEmpty
      ? pattern.events
      : [
          for (final pulse in pattern.pulses)
            Gameplay2HapticEvent.transient(
              pulse.onsetMs,
              pulse.intensity,
              pulse.sharpness,
            ),
        ];
  return {
    'pulses': [
      for (final pulse in pattern.pulses)
        {
          'onsetMs': pulse.onsetMs,
          'intensity': pulse.intensity,
          'sharpness': pulse.sharpness,
        },
    ],
    'events': [for (final event in events) event.toChannelMap()],
  };
}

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

  /// Holds the unsupported callback until the test releases it.
  var deferUnsupported = false;

  final List<Gameplay2HapticPattern> plays = [];
  int cancels = 0;
  var disposed = false;
  void Function()? deferredUnsupported;

  @override
  Future<void> prepare() async {}

  @override
  void play(
    Gameplay2HapticPattern pattern, {
    required void Function() onUnsupported,
  }) {
    if (!supported) {
      if (deferUnsupported) {
        deferredUnsupported = onUnsupported;
        return;
      }
      onUnsupported();
      return;
    }
    plays.add(pattern);
    if (deferUnsupported) deferredUnsupported = onUnsupported;
  }

  void releaseDeferred() {
    final callback = deferredUnsupported;
    deferredUnsupported = null;
    callback?.call();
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
      final raw = await _channel.invokeMapMethod<String, Object?>(
        'play',
        gameplay2HapticChannelPayload(pattern),
      );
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

/// One cue per authoritative timeline event that is allowed to play.
///
/// A higher cascade may replace a lower one. Bonus, special and placement
/// cues do not truncate an active combo reward. Nothing here waits on the
/// engine, the board, or the audio clock.
final class Gameplay2HapticDirector {
  Gameplay2HapticDirector({
    Gameplay2HapticTransport? transport,
    this.globalEnabled = true,
    this.style = Gameplay2HapticStyle.progressive,
    this.intensity = 1,
    DateTime Function()? now,
    void Function(Gameplay2HapticPattern pattern)? unsupportedFallback,
  }) : transport = transport ?? RecordingHapticTransport(),
       now = now ?? DateTime.now,
       _unsupportedFallback = unsupportedFallback ?? _deviceFallback;

  final Gameplay2HapticTransport transport;
  final void Function(Gameplay2HapticPattern pattern) _unsupportedFallback;

  bool globalEnabled;
  Gameplay2HapticStyle style;

  /// 0.50–1.00. Scales intensity only. Peaks in the table are already 1.0.
  double intensity;

  /// Test clock. Production uses [DateTime.now].
  DateTime Function() now;

  final List<Gameplay2HapticPattern> patterns = [];
  final List<String> legacyCues = [];
  final List<String> fallbacks = [];

  var _disposed = false;
  var _epoch = 0;
  var _activePriority = 0;
  DateTime? _activeUntil;

  bool get _allowed =>
      globalEnabled && style != Gameplay2HapticStyle.disabled && !_disposed;

  void prepare() {
    unawaited(transport.prepare());
  }

  void setGlobalEnabled(bool value) {
    globalEnabled = value;
    if (!value) cancel();
  }

  /// A style change drops any cue still waiting, including a late fallback.
  void applyStyle(Gameplay2HapticStyle value) {
    if (style == value) return;
    style = value;
    cancel();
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

  /// Studio preview. Explicit previews replace the active pattern.
  void previewWave(int wave) {
    if (!globalEnabled || style == Gameplay2HapticStyle.disabled || _disposed) {
      return;
    }
    if (style == Gameplay2HapticStyle.legacy) {
      cancel();
      legacyCues.add('w${wave.clamp(1, 5)}');
      _legacyImpact(wave >= 4 ? 'w5' : 'w1');
      return;
    }
    _dispatch(
      scaleGameplay2Haptic(gameplay2WavePattern(wave), intensity),
      force: true,
    );
  }

  void emit(Gameplay2HapticPattern pattern) {
    if (!_allowed) return;
    if (style == Gameplay2HapticStyle.legacy) {
      cancel();
      legacyCues.add(pattern.id);
      _legacyImpact(pattern.id);
      return;
    }
    _dispatch(scaleGameplay2Haptic(pattern, intensity));
  }

  void cancel() {
    _epoch++;
    _activePriority = 0;
    _activeUntil = null;
    transport.cancel();
  }

  void dispose() {
    _disposed = true;
    _epoch++;
    _activePriority = 0;
    _activeUntil = null;
    transport.dispose();
  }

  void _releaseExpiredPriority() {
    final until = _activeUntil;
    if (until == null) return;
    if (!now().isBefore(until)) {
      _activePriority = 0;
      _activeUntil = null;
    }
  }

  void _dispatch(Gameplay2HapticPattern pattern, {bool force = false}) {
    _releaseExpiredPriority();
    if (!force && _activePriority > 0 && pattern.priority < _activePriority) {
      return;
    }
    final epoch = ++_epoch;
    final replacing = _activePriority > 0;
    _activePriority = pattern.priority;
    _activeUntil = now().add(Duration(milliseconds: pattern.durationMs));
    if (replacing) transport.cancel();
    if (!transport.supported) {
      transport.play(pattern, onUnsupported: () => _fallback(pattern, epoch));
      return;
    }
    patterns.add(pattern);
    transport.play(
      pattern,
      onUnsupported: () {
        if (epoch != _epoch || _disposed) return;
        if (patterns.isNotEmpty && identical(patterns.last, pattern)) {
          patterns.removeLast();
        }
        _fallback(pattern, epoch);
      },
    );
  }

  void _fallback(Gameplay2HapticPattern pattern, int epoch) {
    if (epoch != _epoch || _disposed) return;
    fallbacks.add(pattern.id);
    _unsupportedFallback(pattern);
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
    final peak = pattern.peakIntensity;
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
