import 'dart:async' as async;
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/application/presentation_board.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/debug/interaction_perf.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/board_paint_utils.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

typedef ResolutionComplete = void Function({
  required int generation,
  required int resolutionId,
});

typedef AnimationSfx = void Function(GameSfxEvent event);

/// Fired at the same moment as legacy step SFX (place / clear / settle).
///
/// [clearCells] carries pre-clear shape color keys for explosion overlays.
typedef AnimationStepHook = void Function(
  AnimationStep step, {
  List<({int row, int col, Shape? shape})> clearCells,
});

final class _FlyingPiece {
  _FlyingPiece({
    required this.piece,
    required this.from,
    required this.to,
    required this.progress,
  });

  final Piece piece;
  final Coordinate from;
  final Coordinate to;
  double progress;
}

/// Flame board renderer. Canonical rules stay in the application layer.
final class PuzzleBoardGame extends FlameGame {
  PuzzleBoardGame({
    required this.onResolutionComplete,
    this.onSfx,
    this.onAnimationStep,
    this.onFlowProgress,
  });

  final ResolutionComplete onResolutionComplete;
  final AnimationSfx? onSfx;
  final AnimationStepHook? onAnimationStep;
  final void Function(int generation, int resolutionId, int completed)?
  onFlowProgress;

  /// When set, the Flutter overlay owns the entering row and the queue flight.
  CelestialRowEntryBus? rowEntryBus;
  CelestialFlowPresentation? _flowOutcome;
  int _flowIndex = 0;
  double _flowElapsed = 0;
  bool _reducedFlow = false;
  RowEntrySample _rowSample = RowEntrySample.idle;
  CelestialFlowStep<CelestialCell>? _flowStep;
  CelestialFlowStep<CelestialCell>? _posedStep;
  List<Piece?> _posedEntering = const [];
  List<List<Piece?>> _posedBefore = const [];
  List<List<Piece?>> _posedAfter = const [];

  /// When true, legacy [GameSfx] step events are suppressed so Celestial V2
  /// owns place/clear/chain audio without double playback.
  bool suppressLegacySfx = false;

  /// Tournament draws the blocked-cell X. Practice turns this off and keeps
  /// the dark empty plate.
  bool paintBlockedMark = true;

  PresentationBoard? _board;
  List<Coordinate> _highlight = const [];
  List<_FlyingPiece> _flying = const [];
  int _generation = 0;
  int _resolutionId = 0;
  async.Timer? _stepTimer;
  List<AnimationStep> _steps = const [];
  int _stepIndex = 0;
  bool _clearedAnyWave = false;
  bool _disposed = false;

  /// Prevents duplicate SFX across reduced-motion, skip, rebuild, or stale work.
  bool _sfxEmittedForResolution = false;
  double _shiftElapsed = 0;
  static const _shiftDuration = 0.28;
  double _placePulse = 1;
  Coordinate? _placeAt;
  PendingRankedPlacement? _pendingVisual;
  Stopwatch? _pendingVisualClock;

  Color cellColor = GameTokens.cellEmpty;
  Color blockedColor = GameTokens.cellBlocked;
  Color gridColor = GameTokens.gridLine;
  Color circleFill = GameTokens.circleFill;
  Color diamondFill = GameTokens.diamondFill;
  Color triangleFill = GameTokens.triangleFill;
  Color strokeColor = const Color(0xFF061018);
  Color clearFlash = GameTokens.cellFlash;

  void configurePalette({
    required Color cell,
    required Color blocked,
    required Color grid,
    required Color circle,
    required Color diamond,
    required Color triangle,
    required Color stroke,
    required Color flash,
  }) {
    cellColor = cell;
    blockedColor = blocked;
    gridColor = grid;
    circleFill = circle;
    diamondFill = diamond;
    triangleFill = triangle;
    strokeColor = stroke;
    clearFlash = flash;
  }

  void _resetFlow() {
    _flowOutcome = null;
    _flowStep = null;
    _flowIndex = 0;
    _flowElapsed = 0;
    _reducedFlow = false;
    _rowSample = RowEntrySample.idle;
    _posedStep = null;
    _publishPose();
  }

  double get _zMs => rowEntryBus == null
      ? 0
      : (_reducedFlow
                ? CelestialMotion.reducedZAxisMs
                : CelestialMotion.zAxisMs)
            .toDouble();

  double get _yMs =>
      (_reducedFlow ? CelestialMotion.reducedYAxisMs : CelestialMotion.yAxisMs)
          .toDouble();

  void _publishPose() {
    final bus = rowEntryBus;
    if (bus == null) return;
    final step = _flowStep;
    if (step == null || !_rowSample.active) {
      if (bus.pose.active) bus.publish(CelestialRowEntryPose.idle);
      return;
    }
    if (!identical(step, _posedStep)) {
      _posedStep = step;
      _posedEntering = [for (final cell in step.entered) cell.piece];
      _posedAfter = [
        for (final row in step.after.queue)
          List<Piece?>.unmodifiable([for (final cell in row) cell.piece]),
      ];
      _posedBefore = List<List<Piece?>>.unmodifiable([
        _posedEntering,
        ..._posedAfter.take(_posedAfter.isEmpty ? 0 : _posedAfter.length - 1),
      ]);
    }
    bus.publish(
      CelestialRowEntryPose(
        active: true,
        z: _rowSample.z,
        y: _rowSample.y,
        queue: _rowSample.queue,
        entering: _posedEntering,
        beforeQueue: _posedBefore,
        afterQueue: _posedAfter,
      ),
    );
  }

  void showSettled(
    GameState state, {
    required int generation,
    required int resolutionId,
  }) {
    _cancelTimer();
    _resetFlow();
    _generation = generation;
    _resolutionId = resolutionId;
    _board = PresentationBoard.fromGameState(state);
    _pendingVisual = null;
    _pendingVisualClock = null;
    _highlight = const [];
    _flying = const [];
    _placeAt = null;
    _placePulse = 1;
    _steps = const [];
    _stepIndex = 0;
  }

  /// Display the known landing only. No move, score, offers or queue mutation.
  void showPendingPlacement(
    GameState state,
    PendingRankedPlacement pending, {
    required bool reducedMotion,
  }) {
    if (_disposed || identical(_pendingVisual, pending)) return;
    showSettled(state, generation: pending.generation, resolutionId: 0);
    _pendingVisual = pending;
    _pendingVisualClock = Stopwatch()..start();
    _board?.place(pending.landing, pending.piece);
    _placeAt = pending.landing;
    _placePulse = reducedMotion ? 1.0 : 0.55;
    InteractionPerf.mark('board.pendingRankedPlacement.armed');
  }

  void setReducedMotion(bool value) {
    // Host passes the concrete flag into [playScript].
  }

  void playScript(AnimationScript script, {required bool reducedMotion}) {
    if (_disposed) return;
    _cancelTimer();
    _resetFlow();
    final preplaced =
        _pendingVisual != null &&
        identical(_pendingVisual, script.pendingRankedPlacement);
    final elapsed = _pendingVisualClock?.elapsedMilliseconds ?? 0;
    final pulse = _placePulse;
    _pendingVisual = null;
    _pendingVisualClock = null;
    _placeAt = null;
    _placePulse = 1;
    _flowOutcome = script.celestialFlow;
    _clearedAnyWave = false;
    _sfxEmittedForResolution = false;
    _generation = script.generation;
    _resolutionId = script.resolutionId;
    _board = PresentationBoard.fromGameState(script.preState);
    _highlight = const [];
    _flying = const [];
    InteractionPerf.mark('board.playScript.begin');
    if (reducedMotion) {
      final flow = script.celestialFlow;
      final before = flow?.beforeFlow;
      if (flow != null && flow.flowSteps.isNotEmpty && before != null) {
        _reducedFlow = true;
        _board = PresentationBoard.fromGameState(before.finalState);
        if (!suppressLegacySfx) {
          _emitScriptSfxOnce(script);
        } else {
          _sfxEmittedForResolution = true;
        }
        _runNextFlow();
        return;
      }
      _board = PresentationBoard.fromGameState(script.finalState);
      // Preserve outcome audio from actual MoveApplied waves (no invented clears).
      // Celestial feedback owns playback when [suppressLegacySfx] is set; the
      // host adapter walks the same script and must not receive a second emit.
      if (!suppressLegacySfx) {
        _emitScriptSfxOnce(script);
      } else {
        _sfxEmittedForResolution = true;
      }
      async.scheduleMicrotask(
        () => _finish(
          generation: script.generation,
          resolutionId: script.resolutionId,
        ),
      );
      return;
    }
    final initial = script.celestialFlow?.beforeFlow;
    _steps = initial == null
        ? buildAnimationSteps(script)
        : [
            AnimationStep.place(script.landing, script.placedPiece),
            for (final wave in initial.waves) ...[
              AnimationStep.clear(wave.wave, wave.cleared),
              if (wave.moved.isNotEmpty)
                AnimationStep.shift(wave.wave, wave.moved),
            ],
          ];
    _stepIndex = 0;
    if (preplaced) {
      // The provisional landing is now confirmed. Do not pulse it twice.
      _board?.place(script.landing, script.placedPiece);
      _placeAt = script.landing;
      _placePulse = pulse;
      _stepIndex = 1;
      _emitStepHook(AnimationStep.place(script.landing, script.placedPiece));
      _emitStepSfx(GameSfxEvent.place);
      final remaining = (260 - elapsed).clamp(0, 260).toInt();
      _schedule(Duration(milliseconds: remaining));
    } else {
      _runNextStep();
    }
    InteractionPerf.mark('board.playScript.first_step_scheduled');
  }

  void skipToFinal(
    GameState finalState, {
    required int generation,
    required int resolutionId,
  }) {
    if (_disposed) return;
    _cancelTimer();
    _resetFlow();
    _generation = generation;
    _resolutionId = resolutionId;
    _board = PresentationBoard.fromGameState(finalState);
    _highlight = const [];
    _flying = const [];
    // Do not re-fire SFX on skip — animated steps (or reduced-motion emit)
    // already covered what was heard; remaining waves stay silent.
    _sfxEmittedForResolution = true;
    _finish(generation: generation, resolutionId: resolutionId);
  }

  void _emitScriptSfxOnce(AnimationScript script) {
    if (_disposed || _sfxEmittedForResolution) return;
    if (script.generation != _generation ||
        script.resolutionId != _resolutionId) {
      return;
    }
    _sfxEmittedForResolution = true;
    for (final event in sfxEventsForWaves(script.waves.map((w) => w.wave))) {
      onSfx?.call(event);
    }
  }

  void _emitStepSfx(GameSfxEvent event) {
    if (_disposed || _sfxEmittedForResolution || suppressLegacySfx) return;
    onSfx?.call(event);
  }

  void _emitStepHook(
    AnimationStep step, {
    List<({int row, int col, Shape? shape})> clearCells = const [],
  }) {
    if (_disposed) return;
    onAnimationStep?.call(step, clearCells: clearCells);
  }

  void disposeGame() {
    _disposed = true;
    _cancelTimer();
    _resetFlow();
  }

  /// Test-only: run presentation steps without a full [AnimationScript].
  @visibleForTesting
  void debugRunSteps(List<AnimationStep> steps) {
    if (_disposed) return;
    _cancelTimer();
    _clearedAnyWave = false;
    _sfxEmittedForResolution = false;
    _resetFlow();
    _generation = 1;
    _resolutionId = 1;
    _highlight = const [];
    _flying = const [];
    _steps = steps;
    _stepIndex = 0;
    _runNextStep();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_placeAt != null && _placePulse < 1.0) {
      _placePulse = (_placePulse + dt * 4.2).clamp(0.0, 1.0);
    }
    final flowStep = _flowStep;
    if (flowStep != null) {
      _flowElapsed += dt;
      _rowSample = sampleRowEntry(
        elapsedMs: _flowElapsed * 1000,
        reducedMotion: _reducedFlow,
        zAxisMs: _zMs,
        yAxisMs: _yMs,
      );
      _publishPose();
      if (_rowSample.phase == 'done') {
        final board = _board!;
        board.blocked.clear();
        for (var r = 0; r < board.boardSize; r++) {
          for (var c = 0; c < board.boardSize; c++) {
            final cell = flowStep.after.board[r][c];
            board.cells[r][c] = cell.piece;
            if (cell.blocked) {
              board.blocked.add(Coordinate(row: r, column: c));
            }
          }
        }
        _flowStep = null;
        _rowSample = RowEntrySample.idle;
        _publishPose();
        _flowIndex++;
        onFlowProgress?.call(_generation, _resolutionId, _flowIndex);
        _steps = [
          for (final seam in _flowOutcome!.seamWaves)
            if (seam.rowNumber == _flowIndex) ...[
              AnimationStep.clear(seam.reward.wave, seam.reward.cleared),
              if (seam.reward.moved.isNotEmpty)
                AnimationStep.shift(seam.reward.wave, seam.reward.moved),
            ],
        ];
        _stepIndex = 0;
        _runNextStep();
      }
      return;
    }
    if (_flying.isEmpty) return;
    _shiftElapsed += dt;
    final shiftSeconds = _reducedFlow ? 0.05 : _shiftDuration;
    final raw = (_shiftElapsed / shiftSeconds).clamp(0.0, 1.0);
    final t = 1 - (1 - raw) * (1 - raw) * (1 - raw);
    for (final flyer in _flying) {
      flyer.progress = t;
    }
    if (raw >= 1.0) {
      final moved = [
        for (final flyer in _flying)
          MovedPiece(
            sourceIndex:
                flyer.from.row * (_board?.boardSize ?? 0) + flyer.from.column,
            from: flyer.from,
            to: flyer.to,
            shape: flyer.piece.shape,
            direction: flyer.piece.direction,
          ),
      ];
      _board?.applyMoves(moved);
      _flying = const [];
      _schedule(Duration.zero);
    }
  }

  void _runNextStep() {
    if (_disposed) return;
    if (_stepIndex >= _steps.length) {
      if (_flowOutcome != null) {
        _runNextFlow();
      } else {
        _finish(generation: _generation, resolutionId: _resolutionId);
      }
      return;
    }
    final step = _steps[_stepIndex++];
    switch (step.kind) {
      case AnimationStepKind.place:
        _board?.place(step.landing!, step.piece!);
        _placeAt = step.landing;
        _placePulse = 0.55;
        _emitStepHook(step);
        _emitStepSfx(GameSfxEvent.place);
        _schedule(const Duration(milliseconds: 260));
      case AnimationStepKind.clearWave:
        _highlight = step.cleared;
        _clearedAnyWave = true;
        final clearCells = <({int row, int col, Shape? shape})>[
          for (final c in step.cleared)
            (
              row: c.row,
              col: c.column,
              shape: _board?.pieceAt(c.row, c.column)?.shape,
            ),
        ];
        _emitStepHook(step, clearCells: clearCells);
        _emitStepSfx(sfxForClearWave(step.wave ?? 1));
        _schedule(
          const Duration(milliseconds: 220),
          after: () {
            _board?.clearCells(step.cleared);
            _highlight = const [];
          },
        );
      case AnimationStepKind.shiftWave:
        // Lift pieces off the grid and interpolate presentation-only.
        _emitStepHook(step);
        for (final item in step.moved) {
          _board?.cells[item.from.row][item.from.column] = null;
        }
        _flying = [
          for (final item in step.moved)
            _FlyingPiece(
              piece: Piece(shape: item.shape, direction: item.direction),
              from: item.from,
              to: item.to,
              progress: 0,
            ),
        ];
        _shiftElapsed = 0;
      // Advancement continues from [update] when interpolation completes.
      case AnimationStepKind.settle:
        _emitStepHook(step);
        if (_clearedAnyWave) {
          _emitStepSfx(GameSfxEvent.chainComplete);
        }
        // Mark complete so skip/rebuild cannot duplicate the sequence.
        _sfxEmittedForResolution = true;
        _finish(generation: _generation, resolutionId: _resolutionId);
    }
  }

  void _runNextFlow() {
    if (_disposed || _resolutionId == 0) return;
    final outcome = _flowOutcome;
    if (outcome == null) return;
    _placeAt = null;
    if (_flowIndex < outcome.flowSteps.length) {
      _flowStep = outcome.flowSteps[_flowIndex];
      _flowElapsed = 0;
      _rowSample = sampleRowEntry(
        elapsedMs: 0,
        reducedMotion: _reducedFlow,
        zAxisMs: _zMs,
        yAxisMs: _yMs,
      );
      _publishPose();
      return;
    }
    _board = PresentationBoard.fromGameState(outcome.finalBoard);
    _resetFlow();
    _steps = [const AnimationStep.settle()];
    _stepIndex = 0;
    _runNextStep();
  }

  void _schedule(Duration delay, {void Function()? after}) {
    final paced = _reducedFlow
        ? Duration(
            milliseconds: math.max(12, (delay.inMilliseconds * 0.18).round()),
          )
        : delay;
    _stepTimer = async.Timer(paced, () {
      if (_disposed) return;
      if (_resolutionId == 0) return;
      after?.call();
      _runNextStep();
    });
  }

  void _finish({required int generation, required int resolutionId}) {
    _cancelTimer();
    if (_disposed) return;
    final g = generation;
    final r = resolutionId;
    async.scheduleMicrotask(() {
      if (_disposed) return;
      // Drop if a newer resolution replaced this one while deferred.
      if (g != _generation || r != _resolutionId) return;
      onResolutionComplete(generation: g, resolutionId: r);
    });
  }

  void _cancelTimer() {
    _stepTimer?.cancel();
    _stepTimer = null;
  }

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final board = _board;
    if (board == null) return;
    final size = board.boardSize;
    final w = canvasSize.x;
    final h = canvasSize.y;
    final cell = (w < h ? w : h) / size;
    final originX = (w - cell * size) / 2;
    final originY = (h - cell * size) / 2;

    final flowing = _flowStep;
    final slide = flowing == null ? 0.0 : _rowSample.y;
    final drawEntering = flowing != null && rowEntryBus == null && slide > 0;
    final offset = slide * cell;
    if (flowing != null) {
      canvas.save();
      canvas.clipRect(
        Rect.fromLTWH(originX, originY, cell * size, cell * size),
      );
    }
    for (var row = drawEntering ? -1 : 0; row < size; row++) {
      for (var col = 0; col < size; col++) {
        final rect = Rect.fromLTWH(
          originX + col * cell,
          originY + row * cell + offset,
          cell,
          cell,
        );
        final blocked = row < 0
            ? flowing!.entered[col].blocked
            : board.isBlocked(row, col);
        final flash = _highlight.any((c) => c.row == row && c.column == col);
        final paint = Paint()
          ..color = flash ? clearFlash : (blocked ? blockedColor : cellColor);
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(1.5), const Radius.circular(6)),
          paint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(rect.deflate(1.5), const Radius.circular(6)),
          Paint()
            ..color = gridColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1,
        );
        if (flash) {
          final spark = Paint()..color = clearFlash.withValues(alpha: 0.9);
          final c = rect.center;
          final r = cell * 0.08;
          canvas.drawCircle(c.translate(-cell * 0.22, -cell * 0.18), r, spark);
          canvas.drawCircle(
            c.translate(cell * 0.2, -cell * 0.12),
            r * 0.7,
            spark,
          );
          canvas.drawCircle(c.translate(0, cell * 0.2), r * 0.85, spark);
        }
        if (blocked) {
          if (paintBlockedMark) {
            final p = Paint()
              ..color = strokeColor.withValues(alpha: 0.55)
              ..strokeWidth = 2;
            canvas.drawLine(
              Offset(rect.left + 8, rect.top + 8),
              Offset(rect.right - 8, rect.bottom - 8),
              p,
            );
            canvas.drawLine(
              Offset(rect.right - 8, rect.top + 8),
              Offset(rect.left + 8, rect.bottom - 8),
              p,
            );
          }
          continue;
        }
        final piece = row < 0
            ? flowing!.entered[col].piece
            : board.pieceAt(row, col);
        if (piece != null) {
          final pulse = (_placeAt?.row == row && _placeAt?.column == col)
              ? (0.86 + 0.14 * _placePulse)
              : 1.0;
          _paintPiece(canvas, rect.center, cell * pulse, piece);
        }
      }
    }

    if (flowing != null) canvas.restore();

    for (final flyer in _flying) {
      final from = Offset(
        originX + (flyer.from.column + 0.5) * cell,
        originY + (flyer.from.row + 0.5) * cell,
      );
      final to = Offset(
        originX + (flyer.to.column + 0.5) * cell,
        originY + (flyer.to.row + 0.5) * cell,
      );
      final pos = Offset.lerp(from, to, flyer.progress)!;
      _paintPiece(canvas, pos, cell, flyer.piece);
    }
  }

  void _paintPiece(Canvas canvas, Offset center, double cell, Piece piece) {
    final fill = switch (piece.shape) {
      Shape.circle => circleFill,
      Shape.diamond => diamondFill,
      Shape.triangle => triangleFill,
    };
    paintPieceGlyph(
      canvas,
      center: center,
      size: cell * 0.9,
      piece: piece,
      fill: fill,
      stroke: strokeColor,
    );
  }
}
