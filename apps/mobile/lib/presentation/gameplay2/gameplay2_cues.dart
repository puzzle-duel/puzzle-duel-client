import 'package:puzzle_duel_rules/core001_v4.dart';

/// Active combo presentation cue (timeline or Practice-adapter derived).
///
/// Shared by Gameplay 2.0 Studio and production Practice Celestial feedback.
/// [bonusPoints] stays 0 for Phase 1A Practice (no bonus-move copy).
final class Gameplay2ComboCue {
  const Gameplay2ComboCue({
    required this.wave,
    required this.bonusPoints,
    required this.generation,
    this.resolutionId = 0,
    this.previewIdentity = 0,
  });

  final int wave;
  final int bonusPoints;
  final int generation;
  final int resolutionId;

  /// Non-zero while a Studio preview owns the headline. Authoritative cues use 0.
  final int previewIdentity;
}

/// Cells flashing on clear impact (row, col, shape color key).
final class Gameplay2ExplosionFlash {
  const Gameplay2ExplosionFlash({
    required this.cells,
    required this.generation,
    required this.identity,
    this.wave = 1,
  });

  final List<({int row, int col, V4Shape? shape})> cells;
  final int generation;
  final String identity;
  final int wave;
}

/// Survivor shift animation descriptors for one wave (Studio V4 board only).
final class Gameplay2ShiftCue {
  const Gameplay2ShiftCue({
    required this.moved,
    required this.generation,
    required this.identity,
  });

  final List<V4MovedPiece> moved;
  final int generation;
  final String identity;
}
