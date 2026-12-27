import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_flow_queue.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Shared presentation timing for Celestial row entry, score flight and LED.
///
/// Engine scoring, row order and tournament authority do not read these values.
abstract final class CelestialMotion {
  /// Depth alignment before the row crosses the board edge.
  static const zAxisMs = 100;

  /// Slide from the board edge into row 0.
  static const yAxisMs = 140;

  static const reducedZAxisMs = 40;
  static const reducedYAxisMs = 44;

  /// Floating score stays readable, then flies. Input is not held for this.
  static const scoreHoldMs = 220;
  static const scoreFlightMs = 460;
  static const reducedScoreHoldMs = 40;
  static const reducedScoreFlightMs = 90;
  static const reducedScoreStaggerMs = 36;

  static const hudPulseMs = 180;
  static const ledOpenMs = 160;
  static const ledBreathMs = 1800;
  static const ledColorMs = 180;

  /// Screen atmosphere for a realized 4× / 5× / 6×+ cascade.
  ///
  /// These clocks do not extend row entry, score flight, LED timing, or the
  /// resolution lock. Input stays on the existing unlock path.
  static const divinePulseMs = 1450;
  static const celestialLightningMs = 1700;
  static const divineSirenMs = 2200;
  static const reducedAtmosphereMs = 420;
  static const sirenReinforceMs = 380;
  static const sirenDurationCapMs = 3200;
  static const atmosphereFadeOutMs = 180;

  /// Matches the play-board padding around the Flame grid.
  static const gridPadding = 8.0;

  static int rowEntryMs({required bool reducedMotion}) =>
      reducedMotion ? reducedZAxisMs + reducedYAxisMs : zAxisMs + yAxisMs;
}

/// Live row-entry sample. Idle leaves the static queue in place.
final class CelestialRowEntryPose {
  const CelestialRowEntryPose({
    this.active = false,
    this.z = 0,
    this.y = 0,
    this.queue = 0,
    this.entering = const [],
    this.beforeQueue = const [],
    this.afterQueue = const [],
  });

  final bool active;
  final double z;
  final double y;
  final double queue;
  final List<Piece?> entering;
  final List<List<Piece?>> beforeQueue;
  final List<List<Piece?>> afterQueue;

  static const idle = CelestialRowEntryPose();
}

/// One notifier for the queue and the entering-row overlay. Not the board.
final class CelestialRowEntryBus extends ChangeNotifier {
  CelestialRowEntryPose pose = CelestialRowEntryPose.idle;
  var _disposed = false;

  void publish(CelestialRowEntryPose next) {
    if (_disposed) return;
    pose = next;
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      notifyListeners();
      return;
    }
    // playScript can start reduced-motion flow from didUpdateWidget.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) notifyListeners();
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

double celestialEase(double t) {
  final u = t.clamp(0.0, 1.0);
  return 1 - (1 - u) * (1 - u);
}

/// Z alignment completes before any Y insertion. [queue] compacts across both.
final class RowEntrySample {
  const RowEntrySample({
    required this.phase,
    required this.z,
    required this.y,
    required this.queue,
  });

  final String phase;
  final double z;
  final double y;
  final double queue;

  static const idle = RowEntrySample(phase: 'idle', z: 0, y: 0, queue: 0);

  bool get active => phase == 'z' || phase == 'y';
}

RowEntrySample sampleRowEntry({
  required double elapsedMs,
  required bool reducedMotion,
  double? zAxisMs,
  double? yAxisMs,
}) {
  final zMs =
      zAxisMs ??
      (reducedMotion ? CelestialMotion.reducedZAxisMs : CelestialMotion.zAxisMs)
          .toDouble();
  final yMs =
      yAxisMs ??
      (reducedMotion ? CelestialMotion.reducedYAxisMs : CelestialMotion.yAxisMs)
          .toDouble();
  if (zMs <= 0) {
    if (elapsedMs >= yMs) {
      return const RowEntrySample(phase: 'done', z: 1, y: 1, queue: 1);
    }
    final y = yMs <= 0 ? 1.0 : celestialEase(elapsedMs / yMs);
    return RowEntrySample(phase: 'y', z: 1, y: y, queue: y);
  }
  final total = zMs + yMs;
  if (elapsedMs >= total) {
    return const RowEntrySample(phase: 'done', z: 1, y: 1, queue: 1);
  }
  final queue = celestialEase(elapsedMs / total);
  if (elapsedMs < zMs) {
    return RowEntrySample(
      phase: 'z',
      z: celestialEase(elapsedMs / zMs),
      y: 0,
      queue: queue,
    );
  }
  return RowEntrySample(
    phase: 'y',
    z: 1,
    y: celestialEase((elapsedMs - zMs) / yMs),
    queue: queue,
  );
}

/// Grid-space rect of the row that is leaving the queue.
///
/// [y] is 0 while the row is still outside the grid. At [z] 1 and [y] 0 the
/// row matches the grid cell size and sits on the top edge. At [y] 1 it
/// occupies row 0 exactly.
final class EnteringRowFrame {
  const EnteringRowFrame({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.pieceScale,
    required this.opacity,
    required this.columns,
  });

  final double left;
  final double top;
  final double width;
  final double height;
  final double pieceScale;
  final double opacity;
  final int columns;

  double get bottom => top + height;
  double get cell => columns == 0 ? 0 : width / columns;
}

double _lerp(double a, double b, double t) => a + (b - a) * t;

EnteringRowFrame enteringRowFrame({
  required double z,
  required double y,
  required double gridSide,
  required double boardSide,
  required int columns,
  double gridPadding = CelestialMotion.gridPadding,
}) {
  final clampedZ = z.clamp(0.0, 1.0);
  final clampedY = y.clamp(0.0, 1.0);
  final gridCell = columns == 0 ? 0.0 : gridSide / columns;
  final queueScale = CelestialFlowQueue.rowScale(0);
  final queueCell = boardSide * queueScale / columns;
  final width = _lerp(boardSide * queueScale, gridSide, clampedZ);
  final height = _lerp(
    queueCell * CelestialFlowQueue.visibleFraction,
    gridCell,
    clampedZ,
  );
  final bottom = _lerp(-gridPadding, 0, clampedZ) + clampedY * gridCell;
  return EnteringRowFrame(
    left: (gridSide - width) / 2,
    top: bottom - height,
    width: width,
    height: height,
    pieceScale: _lerp(0.64, 0.90, clampedZ),
    opacity: _lerp(0.88, 1, clampedZ),
    columns: columns,
  );
}

/// Perspective scale of the row that moves from queue index [from] to [to].
double queueSlotScale({
  required int from,
  required int to,
  required double queueT,
}) {
  final t = queueT.clamp(0.0, 1.0);
  return _lerp(
    CelestialFlowQueue.rowScale(from),
    CelestialFlowQueue.rowScale(to),
    t,
  );
}

double queueSlotOpacity({
  required int from,
  required int to,
  required double queueT,
}) {
  final t = queueT.clamp(0.0, 1.0);
  final index = _lerp(from.toDouble(), to.toDouble(), t);
  return (1.0 - 0.14 * index).clamp(0.0, 1.0);
}

/// Top of a resting queue row. Index 0 is nearest the board, so it sits lowest.
double restingQueueTop({
  required int index,
  required double width,
  required int columns,
  required int count,
}) {
  return CelestialFlowQueue.rowTop(
    index: index,
    width: width,
    columns: columns,
    count: count,
  );
}

/// y = start + (end - start) * t². Horizontal progress stays linear in t.
Offset parabolicFlight({
  required Offset start,
  required Offset end,
  required double t,
}) {
  final u = t.clamp(0.0, 1.0);
  return Offset(
    start.dx + (end.dx - start.dx) * u,
    start.dy + (end.dy - start.dy) * u * u,
  );
}

double scoreFlightScale({required double t, required int multiplier}) {
  final u = t.clamp(0.0, 1.0);
  final shrink = (0.22 + (multiplier.clamp(1, 6) * 0.02)).clamp(0.0, 0.4);
  return 1 - shrink * u * u;
}

/// HUD total while flights are outstanding.
///
/// When the server series total already includes the canonical game score,
/// the lag is subtracted so the series number does not jump early. Otherwise
/// the live game presentation score is shown on its own.
int liveHudScore({
  required int? seriesScore,
  required int canonical,
  required int presented,
}) {
  final lag = canonical - presented;
  if (seriesScore != null && seriesScore >= canonical && lag >= 0) {
    return seriesScore - lag;
  }
  return presented;
}

List<int> splitScorePoints(int total, List<int> weights) {
  if (total <= 0) return const [];
  if (weights.isEmpty) return [total];
  final safe = [for (final weight in weights) weight < 0 ? 0 : weight];
  final sum = safe.fold<int>(0, (a, b) => a + b);
  if (sum <= 0) return [total, for (var i = 1; i < safe.length; i++) 0];
  final parts = [for (final weight in safe) total * weight ~/ sum];
  var used = parts.fold<int>(0, (a, b) => a + b);
  var index = 0;
  while (used < total) {
    parts[index % parts.length] += 1;
    used += 1;
    index += 1;
  }
  return parts;
}

/// Presentation grouping of one wave's cleared cells. Does not score.
List<List<Coordinate>> partitionClearedGroups(
  List<({int row, int col, Shape? shape})> cells,
) {
  if (cells.isEmpty) return const [];
  if (cells.any((cell) => cell.shape == null)) {
    return [
      [for (final cell in cells) Coordinate(row: cell.row, column: cell.col)],
    ];
  }
  final shapeAt = <String, Shape>{
    for (final cell in cells) '${cell.row},${cell.col}': cell.shape!,
  };
  final runs = <List<Coordinate>>[];

  void collect(bool horizontal) {
    final keys = horizontal
        ? cells.map((cell) => cell.row).toSet()
        : cells.map((cell) => cell.col).toSet();
    for (final key in keys) {
      final line =
          cells
              .where((cell) => horizontal ? cell.row == key : cell.col == key)
              .map((cell) => horizontal ? cell.col : cell.row)
              .toList()
            ..sort();
      var start = 0;
      while (start < line.length) {
        final origin = line[start];
        final shape = shapeAt[horizontal ? '$key,$origin' : '$origin,$key']!;
        var end = start + 1;
        while (end < line.length &&
            line[end] == line[end - 1] + 1 &&
            shapeAt[horizontal ? '$key,${line[end]}' : '${line[end]},$key'] ==
                shape) {
          end += 1;
        }
        if (end - start >= 3) {
          runs.add([
            for (var i = start; i < end; i++)
              horizontal
                  ? Coordinate(row: key, column: line[i])
                  : Coordinate(row: line[i], column: key),
          ]);
        }
        start = end;
      }
    }
  }

  collect(true);
  collect(false);
  if (runs.isEmpty) {
    return [
      [for (final cell in cells) Coordinate(row: cell.row, column: cell.col)],
    ];
  }

  final parent = List<int>.generate(runs.length, (index) => index);
  int find(int index) {
    while (parent[index] != index) {
      parent[index] = parent[parent[index]];
      index = parent[index];
    }
    return index;
  }

  final owner = <String, int>{};
  for (var run = 0; run < runs.length; run++) {
    for (final cell in runs[run]) {
      final key = '${cell.row},${cell.column}';
      final prior = owner[key];
      if (prior == null) {
        owner[key] = run;
      } else {
        parent[find(run)] = find(prior);
      }
    }
  }

  final grouped = <int, List<Coordinate>>{};
  for (final entry in owner.entries) {
    final parts = entry.key.split(',');
    final root = find(entry.value);
    grouped
        .putIfAbsent(root, () => [])
        .add(Coordinate(row: int.parse(parts[0]), column: int.parse(parts[1])));
  }
  for (final group in grouped.values) {
    group.sort((a, b) {
      final byRow = a.row.compareTo(b.row);
      return byRow != 0 ? byRow : a.column.compareTo(b.column);
    });
  }
  final ordered = grouped.values.toList()
    ..sort((a, b) {
      final ar = a.first.row.compareTo(b.first.row);
      return ar != 0 ? ar : a.first.column.compareTo(b.first.column);
    });
  return ordered;
}

/// One HUD-bound presentation of an already scored wave fragment.
final class ScoreFlightLaunch {
  const ScoreFlightLaunch({
    required this.id,
    required this.epoch,
    required this.points,
    required this.multiplier,
    required this.cells,
    required this.boardSize,
    this.spawnDelayMs = 0,
  });

  final String id;
  final int epoch;
  final int points;
  final int multiplier;
  final List<Coordinate> cells;
  final int boardSize;
  final int spawnDelayMs;

  ScoreFlightLaunch copyWithEpoch(int epoch) => ScoreFlightLaunch(
    id: id,
    epoch: epoch,
    points: points,
    multiplier: multiplier,
    cells: cells,
    boardSize: boardSize,
    spawnDelayMs: spawnDelayMs,
  );
}

/// Reads authoritative wave score deltas and splits them for display only.
List<ScoreFlightLaunch> buildScoreFlights({
  required AnimationScript script,
  bool reducedMotion = false,
}) {
  final size = script.preState.boardSize;
  final wombo = script.womboMove;
  if (wombo != null) {
    var stagger = 0;
    return [
      for (final wave in wombo.core.waves)
        for (final group in wave.matchedGroups)
          ScoreFlightLaunch(
            id: '${script.resolutionId}:${wave.waveIndex}:${group.groupId}',
            epoch: 0,
            points: womboGroupScore(
              groupSize: group.groupSize,
              waveIndex: wave.waveIndex,
              config: wombo.play.board.config,
            ),
            multiplier: wave.waveIndex,
            cells: group.cells,
            boardSize: size,
            spawnDelayMs: reducedMotion
                ? (stagger++ * CelestialMotion.reducedScoreStaggerMs)
                : 0,
          ),
    ];
  }
  final board = [
    for (final row in script.preState.cells) [for (final cell in row) cell],
  ];
  final landing = script.landing;
  if (landing.row >= 0 &&
      landing.row < size &&
      landing.column >= 0 &&
      landing.column < size) {
    board[landing.row][landing.column] = script.placedPiece;
  }
  final launches = <ScoreFlightLaunch>[];
  var stagger = 0;

  void consume(WaveResult wave) {
    if (wave.scoreDelta > 0) {
      final marked = <({int row, int col, Shape? shape})>[
        for (final cell in wave.cleared)
          (
            row: cell.row,
            col: cell.column,
            shape: _shapeAt(board, cell.row, cell.column),
          ),
      ];
      final groups = partitionClearedGroups(marked);
      final parts = splitScorePoints(wave.scoreDelta, [
        for (final group in groups) group.length,
      ]);
      for (var i = 0; i < groups.length; i++) {
        if (parts[i] <= 0) continue;
        launches.add(
          ScoreFlightLaunch(
            id: '${script.resolutionId}:${wave.wave}:$i',
            epoch: 0,
            points: parts[i],
            multiplier: wave.wave,
            cells: groups[i],
            boardSize: size,
            spawnDelayMs: reducedMotion ? stagger : 0,
          ),
        );
        if (reducedMotion) stagger += CelestialMotion.reducedScoreStaggerMs;
      }
    }
    _applyPresentedWave(board, wave);
  }

  final flow = script.celestialFlow;
  final before = flow?.beforeFlow;
  if (before != null && flow != null) {
    for (final wave in before.waves) {
      consume(wave);
    }
    for (var step = 0; step < flow.flowSteps.length; step++) {
      _insertPresentedRow(board, flow.flowSteps[step]);
      for (final seam in flow.seamWaves) {
        if (seam.rowNumber == step + 1) consume(seam.reward);
      }
    }
  } else {
    for (final wave in script.waves) {
      consume(wave);
    }
  }
  return launches;
}

Shape? _shapeAt(List<List<Piece?>> board, int row, int column) {
  if (row < 0 || column < 0 || row >= board.length) return null;
  final line = board[row];
  if (column >= line.length) return null;
  return line[column]?.shape;
}

void _applyPresentedWave(List<List<Piece?>> board, WaveResult wave) {
  for (final cell in wave.cleared) {
    if (cell.row >= 0 &&
        cell.row < board.length &&
        cell.column >= 0 &&
        cell.column < board[cell.row].length) {
      board[cell.row][cell.column] = null;
    }
  }
  final moving = <({int row, int column, Piece piece})>[];
  for (final move in wave.moved) {
    final carried = _shapeAt(board, move.from.row, move.from.column) == null
        ? Piece(shape: move.shape, direction: move.direction)
        : board[move.from.row][move.from.column]!;
    moving.add((row: move.to.row, column: move.to.column, piece: carried));
    if (move.from.row >= 0 &&
        move.from.row < board.length &&
        move.from.column >= 0 &&
        move.from.column < board[move.from.row].length) {
      board[move.from.row][move.from.column] = null;
    }
  }
  for (final move in moving) {
    if (move.row >= 0 &&
        move.row < board.length &&
        move.column >= 0 &&
        move.column < board[move.row].length) {
      board[move.row][move.column] = move.piece;
    }
  }
}

void _insertPresentedRow(
  List<List<Piece?>> board,
  CelestialFlowStep<CelestialCell> step,
) {
  if (board.isEmpty) return;
  for (var row = board.length - 1; row > 0; row--) {
    board[row] = [for (final piece in board[row - 1]) piece];
  }
  board[0] = [for (final cell in step.entered) cell.piece];
}
