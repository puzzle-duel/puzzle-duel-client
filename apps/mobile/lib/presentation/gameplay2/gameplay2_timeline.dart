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
  boardStabilize,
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

  /// Dedup key within one resolution (kind + wave + activation).
  String get dedupeKey =>
      '${kind.name}|${wave ?? "-"}|${activationKind?.wire ?? "-"}|$atMs';
}

/// Builds a wave timeline from engine frames only.
///
/// Normal motion: place → anticipate → special → clear → survivor flight →
/// stabilize → (combo) → next wave. Reduced motion keeps the same ordered
/// frame visits with compressed delays (no invented boards).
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
  var cursor = reducedMotion ? 20 : 40;
  final waveBudget = reducedMotion ? 120 : 520;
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
        atMs: cursor + (reducedMotion ? 10 : 30),
        wave: wave.wave,
        frameIdentity: frameId(
          Gameplay2FrameKind.waveBeforeClear,
          wave: wave.wave,
        ),
      ),
    );

    var actAt = cursor + (reducedMotion ? 25 : 70);
    final activationKinds = <V4PieceKind>[
      for (final a in wave.activations) a.kind,
    ];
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
      actAt += reducedMotion ? 8 : 28;
    }

    final clearAt = cursor + (reducedMotion ? 45 : 120);
    events.add(
      Gameplay2Event(
        kind: Gameplay2EventKind.clearImpact,
        atMs: clearAt,
        wave: wave.wave,
        frameIdentity: frameId(
          Gameplay2FrameKind.waveAfterClear,
          wave: wave.wave,
        ),
      ),
    );

    if (wave.wave >= 2) {
      events.add(
        Gameplay2Event(
          kind: Gameplay2EventKind.comboAnnounce,
          atMs: clearAt + (reducedMotion ? 5 : 20),
          wave: wave.wave,
          comboTier: wave.wave,
        ),
      );
    }

    if (wave.moved.isNotEmpty) {
      // Flight starts on after-clear board; stabilize applies after-shift.
      events.add(
        Gameplay2Event(
          kind: Gameplay2EventKind.survivorShift,
          atMs: clearAt + (reducedMotion ? 15 : 50),
          wave: wave.wave,
          frameIdentity: frameId(
            Gameplay2FrameKind.waveAfterClear,
            wave: wave.wave,
          ),
        ),
      );
      events.add(
        Gameplay2Event(
          kind: Gameplay2EventKind.boardStabilize,
          atMs: clearAt + (reducedMotion ? 35 : 200),
          wave: wave.wave,
          frameIdentity: frameId(
            Gameplay2FrameKind.waveAfterShift,
            wave: wave.wave,
          ),
        ),
      );
    } else {
      events.add(
        Gameplay2Event(
          kind: Gameplay2EventKind.boardStabilize,
          atMs: clearAt + (reducedMotion ? 20 : 80),
          wave: wave.wave,
          frameIdentity: frameId(
            Gameplay2FrameKind.waveAfterClear,
            wave: wave.wave,
          ),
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
    cursor += reducedMotion ? 30 : 90;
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
