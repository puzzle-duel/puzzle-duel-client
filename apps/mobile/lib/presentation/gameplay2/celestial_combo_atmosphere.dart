import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';

/// Screen atmosphere for a realized cascade reward.
///
/// 1×–3× stay on the existing local combo effects. This layer starts at 4×.
enum CelestialAtmosphereKind {
  none,
  divinePulse,
  celestialLightning,
  divineSiren,
}

enum AtmosphereAction { start, takeover, reinforce }

/// One accepted cascade. There is never a queue of overlapping effects.
final class AtmosphereCue {
  const AtmosphereCue({
    required this.serial,
    required this.eventKey,
    required this.kind,
    required this.action,
    required this.combo,
    required this.durationMs,
    required this.intensity,
    required this.particleScale,
    required this.reducedMotion,
    this.fromKind,
  });

  final int serial;
  final String eventKey;
  final CelestialAtmosphereKind kind;
  final AtmosphereAction action;
  final int combo;
  final int durationMs;
  final double intensity;
  final double particleScale;
  final bool reducedMotion;
  final CelestialAtmosphereKind? fromKind;
}

/// Seen cascade identities for the active resolution. Capped, not a queue.
final class AtmosphereLedger {
  const AtmosphereLedger({
    this.seen = const [],
    this.serial = 0,
    this.kind = CelestialAtmosphereKind.none,
    this.combo = 0,
    this.durationMs = 0,
    this.intensity = 0,
    this.particleScale = 1,
    this.reducedMotion = false,
  });

  static const empty = AtmosphereLedger();
  static const seenCap = 24;

  final List<String> seen;
  final int serial;
  final CelestialAtmosphereKind kind;
  final int combo;
  final int durationMs;
  final double intensity;
  final double particleScale;
  final bool reducedMotion;

  AtmosphereLedger copyWith({
    List<String>? seen,
    int? serial,
    CelestialAtmosphereKind? kind,
    int? combo,
    int? durationMs,
    double? intensity,
    double? particleScale,
    bool? reducedMotion,
  }) {
    return AtmosphereLedger(
      seen: seen ?? this.seen,
      serial: serial ?? this.serial,
      kind: kind ?? this.kind,
      combo: combo ?? this.combo,
      durationMs: durationMs ?? this.durationMs,
      intensity: intensity ?? this.intensity,
      particleScale: particleScale ?? this.particleScale,
      reducedMotion: reducedMotion ?? this.reducedMotion,
    );
  }
}

/// Studio comparison ranges. Production uses [CelestialAtmosphereTuning.production].
final class CelestialAtmosphereTuning {
  const CelestialAtmosphereTuning({
    required this.durationScale,
    required this.glowScale,
    required this.particleScale,
  });

  static const production = CelestialAtmosphereTuning(
    durationScale: 1,
    glowScale: 0.92,
    particleScale: 1,
  );

  final double durationScale;
  final double glowScale;
  final double particleScale;

  CelestialAtmosphereTuning clamped() {
    return CelestialAtmosphereTuning(
      durationScale: durationScale.clamp(0.75, 1.25),
      glowScale: glowScale.clamp(0.45, 1),
      particleScale: particleScale.clamp(0, 1),
    );
  }
}

/// Result of one realized cascade. `null` means the same event was ignored.
final class AtmosphereDecision {
  const AtmosphereDecision({required this.ledger, this.cue});

  final AtmosphereLedger ledger;
  final AtmosphereCue? cue;
}

CelestialAtmosphereKind atmosphereKindForCombo(int combo) {
  if (combo >= 6) return CelestialAtmosphereKind.divineSiren;
  if (combo == 5) return CelestialAtmosphereKind.celestialLightning;
  if (combo == 4) return CelestialAtmosphereKind.divinePulse;
  return CelestialAtmosphereKind.none;
}

int atmosphereRank(CelestialAtmosphereKind kind) => switch (kind) {
  CelestialAtmosphereKind.none => 0,
  CelestialAtmosphereKind.divinePulse => 4,
  CelestialAtmosphereKind.celestialLightning => 5,
  CelestialAtmosphereKind.divineSiren => 6,
};

int atmosphereDurationMs(
  CelestialAtmosphereKind kind, {
  required bool reducedMotion,
  required double durationScale,
}) {
  if (reducedMotion || kind == CelestialAtmosphereKind.none) {
    return CelestialMotion.reducedAtmosphereMs;
  }
  final base = switch (kind) {
    CelestialAtmosphereKind.divinePulse => CelestialMotion.divinePulseMs,
    CelestialAtmosphereKind.celestialLightning =>
      CelestialMotion.celestialLightningMs,
    CelestialAtmosphereKind.divineSiren => CelestialMotion.divineSirenMs,
    CelestialAtmosphereKind.none => CelestialMotion.reducedAtmosphereMs,
  };
  return (base * durationScale).round().clamp(900, 2800);
}

int atmosphereParticleBudget(
  CelestialAtmosphereKind kind, {
  required bool reducedMotion,
  required double particleScale,
}) {
  if (reducedMotion || particleScale <= 0) return 0;
  final base = switch (kind) {
    CelestialAtmosphereKind.divinePulse => 18,
    CelestialAtmosphereKind.celestialLightning => 14,
    CelestialAtmosphereKind.divineSiren => 10,
    CelestialAtmosphereKind.none => 0,
  };
  return (base * particleScale).round().clamp(0, AtmosphereLedger.seenCap);
}

/// Accept one realized cascade. Duplicate keys and future levels never enter.
///
/// A higher tier replaces the single active effect. 6× and above extends the
/// same siren instead of enqueueing another one. A lower tier is remembered
/// and does not downgrade what is already on screen.
AtmosphereDecision? decideAtmosphereEvent({
  required AtmosphereLedger ledger,
  required String eventKey,
  required int combo,
  required bool reducedMotion,
  CelestialAtmosphereTuning tuning = CelestialAtmosphereTuning.production,
}) {
  if (eventKey.isEmpty || ledger.seen.contains(eventKey)) return null;
  final safe = tuning.clamped();
  final seen = _remember(ledger.seen, eventKey);
  final kind = atmosphereKindForCombo(combo);
  if (kind == CelestialAtmosphereKind.none ||
      atmosphereRank(kind) < atmosphereRank(ledger.kind)) {
    return AtmosphereDecision(ledger: ledger.copyWith(seen: seen));
  }
  final duration = atmosphereDurationMs(
    kind,
    reducedMotion: reducedMotion,
    durationScale: safe.durationScale,
  );
  final particles = safe.particleScale;
  if (kind == CelestialAtmosphereKind.divineSiren &&
      ledger.kind == CelestialAtmosphereKind.divineSiren) {
    final extra = reducedMotion
        ? 0
        : (CelestialMotion.sirenReinforceMs * safe.durationScale).round();
    final nextDuration = reducedMotion
        ? CelestialMotion.reducedAtmosphereMs
        : math.min(
            CelestialMotion.sirenDurationCapMs,
            ledger.durationMs + extra,
          );
    final cue = AtmosphereCue(
      serial: ledger.serial + 1,
      eventKey: eventKey,
      kind: kind,
      action: AtmosphereAction.reinforce,
      combo: combo,
      durationMs: nextDuration,
      intensity: math.min(1.15, ledger.intensity + 0.06),
      particleScale: particles,
      reducedMotion: reducedMotion,
      fromKind: CelestialAtmosphereKind.divineSiren,
    );
    return AtmosphereDecision(
      ledger: ledger.copyWith(
        seen: seen,
        serial: cue.serial,
        kind: kind,
        combo: combo,
        durationMs: cue.durationMs,
        intensity: cue.intensity,
        particleScale: particles,
        reducedMotion: reducedMotion,
      ),
      cue: cue,
    );
  }
  final action = ledger.kind == CelestialAtmosphereKind.none
      ? AtmosphereAction.start
      : AtmosphereAction.takeover;
  final cue = AtmosphereCue(
    serial: ledger.serial + 1,
    eventKey: eventKey,
    kind: kind,
    action: action,
    combo: combo,
    durationMs: duration,
    intensity: safe.glowScale,
    particleScale: particles,
    reducedMotion: reducedMotion,
    fromKind: action == AtmosphereAction.takeover ? ledger.kind : null,
  );
  return AtmosphereDecision(
    ledger: AtmosphereLedger(
      seen: seen,
      serial: cue.serial,
      kind: kind,
      combo: combo,
      durationMs: duration,
      intensity: cue.intensity,
      particleScale: particles,
      reducedMotion: reducedMotion,
    ),
    cue: cue,
  );
}

List<String> _remember(List<String> seen, String eventKey) {
  final next = [...seen, eventKey];
  if (next.length <= AtmosphereLedger.seenCap) return next;
  return next.sublist(next.length - AtmosphereLedger.seenCap);
}

/// Smooth attack and a single decay. No second peak and no blink.
double atmosphereEnvelope(double t, {required bool reducedMotion}) {
  final u = t.clamp(0.0, 1.0);
  if (reducedMotion) {
    if (u < 0.22) return u / 0.22;
    if (u < 0.62) return 1.0;
    return (1 - u) / 0.38;
  }
  if (u < 0.14) return celestialEase(u / 0.14);
  if (u < 0.58) return 1.0;
  final d = (u - 0.58) / 0.42;
  return (1 - d) * (1 - d);
}

double pulseTravel(double t, {required bool reducedMotion}) {
  if (reducedMotion) return 0;
  final u = t.clamp(0.0, 1.0);
  final move = u < 0.72 ? u / 0.72 : 1.0;
  return celestialEase(move);
}

({double left, double right}) pulseHeads({
  required double width,
  required double t,
  required bool reducedMotion,
}) {
  final center = width / 2;
  final reach =
      math.max(0.0, width / 2 - 12) *
      pulseTravel(t, reducedMotion: reducedMotion);
  return (left: center - reach, right: center + reach);
}

/// Horizontal channel in band space (0–1). Not a regular zigzag.
List<Offset> celestialLightningChannel() {
  const dy = <double>[
    0,
    0.012,
    0.034,
    0.02,
    -0.04,
    -0.09,
    -0.028,
    0.06,
    0.082,
    0.018,
    -0.012,
    0.05,
    0.036,
    0,
  ];
  return [
    for (var i = 0; i < dy.length; i++)
      Offset(i / (dy.length - 1), (0.16 + dy[i]).clamp(0.04, 0.42)),
  ];
}

/// Downward forks, still inside the upper band.
List<List<Offset>> celestialLightningBranches() {
  return const [
    [
      Offset(0.22, 0.18),
      Offset(0.16, 0.36),
      Offset(0.25, 0.52),
      Offset(0.14, 0.7),
    ],
    [Offset(0.47, 0.14), Offset(0.56, 0.3), Offset(0.44, 0.48)],
    [
      Offset(0.7, 0.2),
      Offset(0.8, 0.38),
      Offset(0.66, 0.58),
      Offset(0.76, 0.74),
    ],
    [Offset(0.88, 0.16), Offset(0.94, 0.32), Offset(0.82, 0.5)],
  ];
}

double sirenUnit(double t, {required int index, required bool reducedMotion}) {
  if (reducedMotion) return index == 0 ? 0.28 : 0.72;
  final phase = t.clamp(0.0, 1.0) * math.pi * 2 * 1.15;
  return (0.5 + 0.38 * math.sin(phase + index * math.pi)).clamp(0.08, 0.92);
}

double atmosphereGhostOpacity(double progress) {
  final u = progress.clamp(0.0, 1.0);
  if (u >= 0.22) return 0;
  return (1 - u / 0.22) * 0.4;
}

double atmosphereCurrentOpacity({
  required double envelope,
  required double intensity,
  required double ghost,
}) {
  final base = (envelope * intensity.clamp(0.0, 1.0)).clamp(0.0, 0.92);
  final room = (0.92 - ghost.clamp(0.0, 0.92)).clamp(0.0, 0.92);
  return math.min(base, room);
}

/// Top band. Board size does not change the screen footprint.
double atmosphereBandHeight(Size size, {int boardSize = 5}) {
  final supported = boardSize.clamp(5, 7);
  return math.min(size.height * 0.34, 300) * (supported / supported);
}

/// Siren colors stay in gold, amber, and crimson. No blue-red alarm pair.
abstract final class CelestialSirenPalette {
  static const champagne = Color(0xFFF7E7C6);
  static const divineGold = Color(0xFFE6C36A);
  static const warmWhite = Color(0xFFFFF6E8);
  static const amber = Color(0xFFFFB03A);
  static const crimson = Color(0xFFD04A2A);

  static const colors = <Color>[
    champagne,
    divineGold,
    warmWhite,
    amber,
    crimson,
  ];
}

/// The field top is the navigation bar bottom, below the status bar.
bool atmosphereAnchoredBelowNavigation({
  required double fieldTop,
  required double navigationBarBottom,
  required double statusBarBottom,
}) {
  return fieldTop == navigationBarBottom && fieldTop >= statusBarBottom;
}

/// Band stays above the combo anchor. [field] is the area under the bar.
bool atmosphereBandClearsComboAnchor({
  required Size field,
  required double fieldTop,
  required double comboAnchor,
  int boardSize = 5,
}) {
  return fieldTop + atmosphereBandHeight(field, boardSize: boardSize) <
      comboAnchor;
}

final class AtmosphereParticleSeed {
  const AtmosphereParticleSeed(
    this.angle,
    this.distance,
    this.size,
    this.delay,
  );

  final double angle;
  final double distance;
  final double size;
  final double delay;
}

List<AtmosphereParticleSeed> buildAtmosphereParticles(
  int budget, {
  int salt = 1,
}) {
  final count = budget.clamp(0, AtmosphereLedger.seenCap);
  return [
    for (var i = 0; i < count; i++)
      AtmosphereParticleSeed(
        i * 2.399963 + salt * 0.17,
        0.22 + (i % 5) * 0.12,
        1.1 + (i % 3) * 0.55,
        (i % 6) * 0.045,
      ),
  ];
}

/// Isolated studio player. It does not touch score, XP, or records.
final class AtmospherePreviewController extends ChangeNotifier {
  AtmospherePreviewController({this.autoTimers = true});

  final bool autoTimers;
  AtmosphereLedger _ledger = AtmosphereLedger.empty;
  AtmosphereCue? cue;
  CelestialAtmosphereTuning tuning = CelestialAtmosphereTuning.production;
  Timer? _timer;
  void Function()? _pending;
  var _epoch = 0;
  var _alive = true;

  void setTuning(CelestialAtmosphereTuning next) {
    tuning = next.clamped();
    if (_alive) notifyListeners();
  }

  void playCombo(int combo, {required bool reducedMotion}) {
    _cancelTimer();
    _ledger = AtmosphereLedger.empty;
    _epoch++;
    _emit(combo, reducedMotion: reducedMotion, eventKey: 'preview-$_epoch');
  }

  void playSequence(List<int> combos, {required bool reducedMotion}) {
    _cancelTimer();
    _ledger = AtmosphereLedger.empty;
    final epoch = ++_epoch;
    var index = 0;
    void step() {
      if (!_alive || epoch != _epoch || index >= combos.length) return;
      _emit(
        combos[index],
        reducedMotion: reducedMotion,
        eventKey: 'preview-$epoch-$index',
      );
      index++;
      if (index >= combos.length) return;
      _arm(step);
    }

    step();
  }

  /// Steps a sequence that was started with [autoTimers] false.
  void debugAdvance() {
    final pending = _pending;
    _pending = null;
    pending?.call();
  }

  void _arm(void Function() step) {
    _timer?.cancel();
    _pending = step;
    if (!autoTimers) return;
    _timer = Timer(const Duration(milliseconds: 640), () {
      final pending = _pending;
      _pending = null;
      pending?.call();
    });
  }

  void interrupt() {
    _cancelTimer();
    _ledger = AtmosphereLedger.empty;
    cue = null;
    if (_alive) notifyListeners();
  }

  void _emit(
    int combo, {
    required bool reducedMotion,
    required String eventKey,
  }) {
    final decision = decideAtmosphereEvent(
      ledger: _ledger,
      eventKey: eventKey,
      combo: combo,
      reducedMotion: reducedMotion,
      tuning: tuning,
    );
    if (decision == null) return;
    _ledger = decision.ledger;
    if (decision.cue != null) cue = decision.cue;
    if (_alive) notifyListeners();
  }

  void _cancelTimer() {
    _timer?.cancel();
    _timer = null;
    _pending = null;
  }

  @override
  void dispose() {
    _alive = false;
    _cancelTimer();
    cue = null;
    super.dispose();
  }
}
