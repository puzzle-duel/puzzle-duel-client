/// Authoritative intermediate board frames for Gameplay 2.0 presentation.
///
/// Replays [V4MoveApplied] waves from [before] + landing without re-scoring.
/// UI must display these snapshots; never invent clears from [before] alone.
library;

import 'resolution.dart';
import 'types.dart';

/// One visual stage within a resolved move.
enum Gameplay2FrameKind {
  preMove,
  afterPlacement,
  waveBeforeClear,
  waveAfterClear,
  waveAfterShift,
  finalBoard,
}

final class Gameplay2BoardFrame {
  Gameplay2BoardFrame({
    required this.kind,
    required this.wave,
    required List<List<V4Piece?>> cells,
    required this.identity,
  }) : cells = List<List<V4Piece?>>.unmodifiable([
         for (final row in cells) List<V4Piece?>.unmodifiable(row),
       ]);

  final Gameplay2FrameKind kind;
  final int? wave;
  final List<List<V4Piece?>> cells;

  /// Unique id to restart animation controllers (resolution + kind + wave).
  final String identity;
}

/// Reconstructs intermediate boards from an authoritative applied move.
List<Gameplay2BoardFrame> buildGameplay2PresentationFrames({
  required V4MoveApplied applied,
  required int resolutionId,
  required int offerIndex,
}) {
  final frames = <Gameplay2BoardFrame>[
    Gameplay2BoardFrame(
      kind: Gameplay2FrameKind.preMove,
      wave: null,
      cells: copyCells(applied.before.cells),
      identity: 'r$resolutionId-pre',
    ),
  ];

  final board = copyCells(applied.before.cells);
  final placed = applied.before.offers[offerIndex].pieceOrNull;
  if (placed != null) {
    board[applied.landing.row][applied.landing.column] = placed;
  }
  frames.add(
    Gameplay2BoardFrame(
      kind: Gameplay2FrameKind.afterPlacement,
      wave: null,
      cells: copyCells(board),
      identity: 'r$resolutionId-place',
    ),
  );

  for (final wave in applied.waves) {
    frames.add(
      Gameplay2BoardFrame(
        kind: Gameplay2FrameKind.waveBeforeClear,
        wave: wave.wave,
        cells: copyCells(board),
        identity: 'r$resolutionId-w${wave.wave}-before',
      ),
    );

    for (final c in wave.cleared) {
      board[c.row][c.column] = null;
    }
    frames.add(
      Gameplay2BoardFrame(
        kind: Gameplay2FrameKind.waveAfterClear,
        wave: wave.wave,
        cells: copyCells(board),
        identity: 'r$resolutionId-w${wave.wave}-clear',
      ),
    );

    if (wave.moved.isNotEmpty) {
      final next = copyCells(board);
      for (final m in wave.moved) {
        next[m.from.row][m.from.column] = null;
      }
      for (final m in wave.moved) {
        next[m.to.row][m.to.column] = m.piece;
      }
      for (var r = 0; r < board.length; r++) {
        for (var c = 0; c < board[r].length; c++) {
          board[r][c] = next[r][c];
        }
      }
      frames.add(
        Gameplay2BoardFrame(
          kind: Gameplay2FrameKind.waveAfterShift,
          wave: wave.wave,
          cells: copyCells(board),
          identity: 'r$resolutionId-w${wave.wave}-shift',
        ),
      );
    }
  }

  frames.add(
    Gameplay2BoardFrame(
      kind: Gameplay2FrameKind.finalBoard,
      wave: null,
      cells: copyCells(applied.finalState.cells),
      identity: 'r$resolutionId-final',
    ),
  );
  return List.unmodifiable(frames);
}

/// Cleared-piece descriptors for a wave, taken from that wave's pre-clear board.
List<({int row, int col, V4Shape? shape, V4PieceKind? kind})>
clearedDescriptorsForWave({
  required V4MoveApplied applied,
  required int waveNumber,
  required List<Gameplay2BoardFrame> frames,
}) {
  Gameplay2BoardFrame? before;
  for (final f in frames) {
    if (f.kind == Gameplay2FrameKind.waveBeforeClear && f.wave == waveNumber) {
      before = f;
      break;
    }
  }
  V4WaveResult? wave;
  for (final w in applied.waves) {
    if (w.wave == waveNumber) {
      wave = w;
      break;
    }
  }
  if (before == null || wave == null) return const [];
  return [
    for (final c in wave.cleared)
      (
        row: c.row,
        col: c.column,
        shape: before.cells[c.row][c.column]?.shape,
        kind: before.cells[c.row][c.column]?.kind,
      ),
  ];
}
