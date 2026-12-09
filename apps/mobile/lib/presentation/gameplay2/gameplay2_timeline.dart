import 'package:puzzle_duel_rules/core001_v4.dart';

/// Immutable presentation plan derived from authoritative [V4MoveApplied].
///
/// UI must not recompute score/matches. Generation fences cancel stale playback.
final class Gameplay2Timeline {
  const Gameplay2Timeline({
    required this.generation,
    required this.resolutionId,
    required this.applied,
    required this.frames,
    required this.events,
  });

  final int generation;
  final int resolutionId;
  final V4MoveApplied applied;
  final List<Gameplay2BoardFrame> frames;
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
    this.frameIdentity,
  });

  final Gameplay2EventKind kind;
  final int atMs;
  final int? wave;
  final V4PieceKind? activationKind;
  final int? comboTier;
  final int? bonusGranted;
  final String? frameIdentity;
}

/// Builds a 420ms-base wave timeline. Speeds may reduce under reduced motion
/// without changing [V4MoveApplied] results.
Gameplay2Timeline buildGameplay2Timeline({
  required int generation,
  required int resolutionId,
  required V4MoveApplied applied,
  required int offerIndex,
  bool reducedMotion = false,
}) {
  final frames = buildGameplay2PresentationFrames(
    applied: applied,
    resolutionId: resolutionId,
    offerIndex: offerIndex,
  );
  String? frameId(Gameplay2FrameKind kind, {int? wave}) {
    for (final f in frames) {
      if (f.kind == kind && f.wave == wave) return f.identity;
    }
    return null;
  }

  final events = <Gameplay2Event>[
    Gameplay2Event(
      kind: Gameplay2EventKind.placementAccepted,
      atMs: 0,
      frameIdentity: frameId(Gameplay2FrameKind.afterPlacement),
    ),
  ];
  var cursor = 40;
  final waveBudget = reducedMotion ? 150 : 420;
  for (final wave in applied.waves) {
    events.add(
      Gameplay2Event(
        kind: Gameplay2EventKind.waveStart,
        atMs: cursor,
        wave: wave.wave,
        frameIdentity: frameId(
          Gameplay2FrameKind.waveBeforeClear,
          wave: wave.wave,
        ),
      ),
    );
    events.add(
      Gameplay2Event(
        kind: Gameplay2EventKind.matchAnticipation,
        atMs: cursor + 20,
        wave: wave.wave,
        frameIdentity: frameId(
          Gameplay2FrameKind.waveBeforeClear,
          wave: wave.wave,
        ),
      ),
    );

    var actAt = cursor + 55;
    final activationKinds = <V4PieceKind>[
      for (final a in wave.activations) a.kind,
    ];
    // Presentation-only wild cue: engine does not emit wild activations.
    final before = frames.cast<Gameplay2BoardFrame?>().firstWhere(
      (f) =>
          f!.kind == Gameplay2FrameKind.waveBeforeClear && f.wave == wave.wave,
      orElse: () => null,
    );
    if (before != null) {
      for (final c in wave.cleared) {
        final piece = before.cells[c.row][c.column];
        if (piece != null &&
            piece.isWild &&
            !activationKinds.contains(V4PieceKind.wild)) {
          activationKinds.add(V4PieceKind.wild);
          break;
        }
      }
    }
    for (final kind in activationKinds) {
      events.add(
        Gameplay2Event(
          kind: Gameplay2EventKind.specialActivation,
          atMs: actAt,
          wave: wave.wave,
          activationKind: kind,
          frameIdentity: frameId(
            Gameplay2FrameKind.waveBeforeClear,
            wave: wave.wave,
          ),
        ),
      );
      actAt += reducedMotion ? 10 : 30;
    }

    events.add(
      Gameplay2Event(
        kind: Gameplay2EventKind.clearImpact,
        atMs: cursor + 100,
        wave: wave.wave,
        frameIdentity: frameId(
          Gameplay2FrameKind.waveAfterClear,
          wave: wave.wave,
        ),
      ),
    );
    if (wave.moved.isNotEmpty) {
      events.add(
        Gameplay2Event(
          kind: Gameplay2EventKind.survivorShift,
          atMs: cursor + 160,
          wave: wave.wave,
          frameIdentity: frameId(
            Gameplay2FrameKind.waveAfterShift,
            wave: wave.wave,
          ),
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
    Gameplay2Event(
      kind: Gameplay2EventKind.finalStatePresented,
      atMs: cursor,
      frameIdentity: frameId(Gameplay2FrameKind.finalBoard),
    ),
  );
  return Gameplay2Timeline(
    generation: generation,
    resolutionId: resolutionId,
    applied: applied,
    frames: frames,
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
