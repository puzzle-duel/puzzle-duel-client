import 'package:puzzle_duel_rules/core001_v4.dart';

/// Immutable presentation plan derived from authoritative [V4MoveApplied].
///
/// UI must not recompute score/matches. Generation fences cancel stale playback.
final class Gameplay2Timeline {
  const Gameplay2Timeline({
    required this.generation,
    required this.resolutionId,
    required this.applied,
    required this.events,
  });

  final int generation;
  final int resolutionId;
  final V4MoveApplied applied;
  final List<Gameplay2Event> events;
}

enum Gameplay2EventKind {
  placementAccepted,
  waveStart,
  matchAnticipation,
  specialActivation,
  clearImpact,
  survivorShift,
  comboAnnounce,
  bonusGrant,
  finalStatePresented,
}

final class Gameplay2Event {
  const Gameplay2Event({
    required this.kind,
    required this.atMs,
    this.wave,
    this.activationKind,
    this.comboTier,
    this.bonusGranted,
  });

  final Gameplay2EventKind kind;
  final int atMs;
  final int? wave;
  final V4PieceKind? activationKind;
  final int? comboTier;
  final int? bonusGranted;
}

/// Builds a 420ms-base wave timeline. Speeds may reduce under reduced motion
/// without changing [V4MoveApplied] results.
Gameplay2Timeline buildGameplay2Timeline({
  required int generation,
  required int resolutionId,
  required V4MoveApplied applied,
  bool reducedMotion = false,
}) {
  final events = <Gameplay2Event>[
    const Gameplay2Event(kind: Gameplay2EventKind.placementAccepted, atMs: 0),
  ];
  var cursor = 40;
  final waveBudget = reducedMotion ? 150 : 420;
  for (final wave in applied.waves) {
    events.add(
      Gameplay2Event(
        kind: Gameplay2EventKind.waveStart,
        atMs: cursor,
        wave: wave.wave,
      ),
    );
    events.add(
      Gameplay2Event(
        kind: Gameplay2EventKind.matchAnticipation,
        atMs: cursor + 20,
        wave: wave.wave,
      ),
    );
    var actAt = cursor + 55;
    for (final act in wave.activations) {
      events.add(
        Gameplay2Event(
          kind: Gameplay2EventKind.specialActivation,
          atMs: actAt,
          wave: wave.wave,
          activationKind: act.kind,
        ),
      );
      actAt += reducedMotion ? 10 : 30;
    }
    events.add(
      Gameplay2Event(
        kind: Gameplay2EventKind.clearImpact,
        atMs: cursor + 100,
        wave: wave.wave,
      ),
    );
    if (wave.moved.isNotEmpty) {
      events.add(
        Gameplay2Event(
          kind: Gameplay2EventKind.survivorShift,
          atMs: cursor + 160,
          wave: wave.wave,
        ),
      );
    }
    if (wave.wave >= 2) {
      events.add(
        Gameplay2Event(
          kind: Gameplay2EventKind.comboAnnounce,
          atMs: cursor + 110,
          wave: wave.wave,
          comboTier: wave.wave,
        ),
      );
    }
    cursor += waveBudget;
  }
  if (applied.bonusGrantedThisMove > 0) {
    events.add(
      Gameplay2Event(
        kind: Gameplay2EventKind.bonusGrant,
        atMs: cursor,
        bonusGranted: applied.bonusGrantedThisMove,
      ),
    );
    cursor += 80;
  }
  events.add(
    Gameplay2Event(kind: Gameplay2EventKind.finalStatePresented, atMs: cursor),
  );
  return Gameplay2Timeline(
    generation: generation,
    resolutionId: resolutionId,
    applied: applied,
    events: List.unmodifiable(events),
  );
}

String comboCopyTr(int wave) => switch (wave) {
  2 => 'BRAVO!',
  3 => 'HARİKA!',
  4 => 'EFSANE!',
  5 => 'İNANILMAZ!',
  _ => wave >= 6 ? 'DURDURULAMAZ!' : '',
};

String comboCopyEn(int wave) => switch (wave) {
  2 => 'BRAVO!',
  3 => 'AMAZING!',
  4 => 'LEGENDARY!',
  5 => 'INCREDIBLE!',
  _ => wave >= 6 ? 'UNSTOPPABLE!' : '',
};
