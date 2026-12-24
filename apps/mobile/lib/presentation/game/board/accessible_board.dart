import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx_scope.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/puzzle_board_game.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/dual_line_led.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/ghost_movement_preview.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_row_entry.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_escalation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_explosion_layer.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/piece_glyph.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Flame visual board with a Flutter semantics/input overlay.
final class AccessibleBoard extends StatefulWidget {
  const AccessibleBoard({
    super.key,
    required this.session,
    required this.view,
    this.showPlacementPreview = false,
    this.celestialFeedback,
    this.comboLocaleTurkish = false,
    this.hideBlockedMark = false,
    this.cornerLegalPreview = false,
    this.decorativeBorder = true,
    this.rowEntryBus,
    this.boardSide = 0,
    this.guidedTap,
    this.ghostMovementPreview = false,
  });

  final GameSession session;
  final GameSessionView view;

  /// Highlights empty legal taps for the selected piece. Off unless a caller
  /// opts in, so existing board goldens keep their pixels.
  final bool showPlacementPreview;

  /// When non-null, Celestial Impact V2 owns place/clear audio and overlays.
  /// Tournament leaves this null so the legacy pipeline is unchanged.
  final Gameplay2PracticeFeedbackController? celestialFeedback;

  /// Turkish combo headlines when [celestialFeedback] is active.
  final bool comboLocaleTurkish;

  /// Play screens leave the blocked cell as a dark empty plate.
  final bool hideBlockedMark;

  /// Play screens draw four thin corner brackets on a legal empty cell.
  /// The inset outline remains when this is false.
  final bool cornerLegalPreview;

  /// Play screens hide the hairline border when the level frame replaces it.
  /// The border width stays so the grid rect does not grow.
  final bool decorativeBorder;

  /// Shared with the queue so the entering row is not drawn twice.
  final CelestialRowEntryBus? rowEntryBus;

  /// Outer board edge. Zero falls back to the grid plus [CelestialMotion.gridPadding].
  final double boardSide;

  /// Tutorial-only Dual Line LED focus. When set, only this legal tap glows.
  final Coordinate? guidedTap;

  /// Decorative ghost preview of engine-approved shifts. Off unless the play
  /// board opts in for a supported mode and difficulty.
  final bool ghostMovementPreview;

  @override
  State<AccessibleBoard> createState() => _AccessibleBoardState();
}

final class _AccessibleBoardState extends State<AccessibleBoard> {
  late final PuzzleBoardGame _game;
  AnimationScript? _playing;

  @override
  void initState() {
    super.initState();
    _game = PuzzleBoardGame(
      onResolutionComplete: ({required generation, required resolutionId}) {
        widget.session.completeResolution(
          generation: generation,
          resolutionId: resolutionId,
        );
      },
      onFlowProgress: (generation, resolutionId, completed) {
        if (!mounted) return;
        widget.session.showCelestialFlowProgress(
          generation: generation,
          resolutionId: resolutionId,
          completed: completed,
        );
      },
      onSfx: (event) {
        if (!mounted) return;
        GameSfxScope.maybeOf(context)?.play(event);
      },
      onAnimationStep: (step, {clearCells = const []}) {
        widget.celestialFeedback?.handleStep(step, clearCells: clearCells);
        if (step.kind == AnimationStepKind.clearWave) {
          widget.session.releaseScoreWave(step.wave ?? 1);
        }
      },
    );
    _game.rowEntryBus = widget.rowEntryBus;
    _game.suppressLegacySfx = widget.celestialFeedback != null;
    _game.paintBlockedMark = !widget.hideBlockedMark;
    widget.celestialFeedback?.addListener(_onCelestialFeedback);
  }

  void _onCelestialFeedback() {
    if (mounted) setState(() {});
  }

  bool get _reducedMotion {
    final mq = MediaQuery.maybeOf(context);
    final disableAnim = mq?.disableAnimations ?? false;
    final platformReduce = WidgetsBinding
        .instance
        .platformDispatcher
        .accessibilityFeatures
        .reduceMotion;
    return disableAnim || platformReduce;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncTheme();
    _syncBoard();
  }

  @override
  void didUpdateWidget(covariant AccessibleBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.celestialFeedback != widget.celestialFeedback) {
      oldWidget.celestialFeedback?.removeListener(_onCelestialFeedback);
      widget.celestialFeedback?.addListener(_onCelestialFeedback);
      _game.suppressLegacySfx = widget.celestialFeedback != null;
    }
    _game.rowEntryBus = widget.rowEntryBus;
    _syncBoard();
  }

  void _syncTheme() {
    _game.paintBlockedMark = !widget.hideBlockedMark;
    _game.configurePalette(
      cell: GameTokens.cellEmpty,
      blocked: GameTokens.cellBlocked,
      grid: GameTokens.gridLine,
      circle: GameTokens.circleFill,
      diamond: GameTokens.diamondFill,
      triangle: GameTokens.triangleFill,
      stroke: const Color(0xFF061018),
      flash: GameTokens.cellFlash,
    );
  }

  void _syncBoard() {
    final view = widget.view;
    final state = view.canonicalState;
    if (state == null) return;

    final reducedMotion = _reducedMotion;
    _game.setReducedMotion(reducedMotion);

    final script = view.activeScript;
    if (view.isResolving && script != null) {
      final same =
          _playing != null &&
          _playing!.generation == script.generation &&
          _playing!.resolutionId == script.resolutionId;
      if (!same) {
        _playing = script;
        final celestial = widget.celestialFeedback;
        if (celestial != null) {
          celestial.beginResolution(script, reducedMotion: reducedMotion);
        }
        _game.playScript(script, reducedMotion: reducedMotion);
        if (reducedMotion) {
          final epoch = widget.session.view.scoreEpoch;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted || widget.session.view.scoreEpoch != epoch) return;
            widget.session.releaseAllScoreFlights(reducedMotion: true);
          });
        }
        // First visible frame of a prediction-armed script (latency contract).
        widget.session.notePredictionAnimationFirstFrame();
      }
      return;
    }

    final pending = view.pendingRankedPlacement;
    if (pending != null) {
      _game.showPendingPlacement(state, pending, reducedMotion: reducedMotion);
      widget.celestialFeedback?.notePendingRankedPlacement(pending);
      return;
    }

    if (!view.isResolving) {
      // Skip path: settle visuals to canonical final before clearing script id.
      if (_playing != null) {
        _game.showSettled(state, generation: view.generation, resolutionId: 0);
      } else {
        _game.showSettled(state, generation: view.generation, resolutionId: 0);
      }
      _playing = null;
    }
  }

  @override
  void dispose() {
    widget.celestialFeedback?.removeListener(_onCelestialFeedback);
    _game.disposeGame();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.view.canonicalState;
    if (state == null) {
      return const SizedBox.shrink();
    }

    // Interactive labels must reflect the pre-move board while resolving so
    // that "empty" semantics are not rewritten by the committed finalState.
    // Input is disabled during resolving; settled play uses canonical state.
    final interactionState =
        widget.view.isResolving && widget.view.activeScript != null
        ? widget.view.activeScript!.preState
        : state;
    final selectedIndex = widget.showPlacementPreview
        ? widget.view.selectedOfferIndex
        : null;
    final selectedPiece =
        selectedIndex == null ||
            selectedIndex < 0 ||
            selectedIndex >= interactionState.offers.length
        ? null
        : interactionState.offers[selectedIndex].pieceOrNull;
    final legalCells = <Coordinate>[];
    if (widget.cornerLegalPreview && selectedPiece != null) {
      for (var row = 0; row < interactionState.boardSize; row++) {
        for (var column = 0; column < interactionState.boardSize; column++) {
          if (canPlaceAt(
            boardSize: interactionState.boardSize,
            cells: interactionState.cells,
            blocked: interactionState.blocked,
            piece: selectedPiece,
            tap: Coordinate(row: row, column: column),
          )) {
            legalCells.add(Coordinate(row: row, column: column));
          }
        }
      }
      final guided = widget.guidedTap;
      if (guided != null) {
        legalCells.removeWhere((cell) => cell != guided);
      }
    }
    final led = widget.cornerLegalPreview
        ? DualLineLedLayer(
            boardSize: interactionState.boardSize,
            cells: legalCells,
            color: selectedPiece == null
                ? GameTokens.accent
                : GameTokens.pieceFill(selectedPiece.shape),
            reducedMotion: _reducedMotion,
          )
        : null;
    final entering = widget.rowEntryBus == null
        ? null
        : CelestialEnteringRow(
            bus: widget.rowEntryBus!,
            boardSide: widget.boardSide,
          );
    final ghostMoves =
        widget.ghostMovementPreview &&
            !widget.view.isResolving &&
            !widget.view.isEnded &&
            widget.view.pendingRankedPlacement == null
        ? ghostPreviewMoves(cells: state.cells, blocked: state.blocked)
        : const <MovedPiece>[];
    final ghosts = widget.ghostMovementPreview
        ? GhostMovementPreviewLayer(
            moves: ghostMoves,
            boardSize: state.boardSize,
            reducedMotion: _reducedMotion,
            revision: widget.view.generation,
          )
        : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        return Center(
          child: SizedBox(
            width: side,
            height: side,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: GameTokens.bgDeep.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(GameTokens.radiusMd),
                border: Border.all(
                  color: widget.decorativeBorder
                      ? GameTokens.borderBright
                      : const Color(0x00000000),
                  width: 1.4,
                ),
                boxShadow: widget.decorativeBorder
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.4),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ]
                    : null,
              ),
              child: Padding(
                padding: const EdgeInsets.all(CelestialMotion.gridPadding),
                child: Semantics(
                  label:
                      'Puzzle board, ${state.boardSize} by ${state.boardSize}',
                  child: _CelestialPracticeBoardStack(
                    boardSize: state.boardSize,
                    reducedMotion: _reducedMotion,
                    comboLocaleTurkish: widget.comboLocaleTurkish,
                    feedback: widget.celestialFeedback,
                    board: IgnorePointer(child: GameWidget(game: _game)),
                    ghosts: ghosts,
                    led: led,
                    entering: entering,
                    input: _SemanticsGrid(
                      state: interactionState,
                      enabled: widget.view.acceptsInput,
                      previewOfferIndex: widget.showPlacementPreview
                          ? widget.view.selectedOfferIndex
                          : null,
                      cornerMarks: widget.cornerLegalPreview,
                      onTapCell: (coord) => widget.session.submitTap(coord),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Keeps hit-testing on the untransformed semantics grid while Celestial
/// shake / explosions / typography paint over the Flame board.
final class _CelestialPracticeBoardStack extends StatelessWidget {
  const _CelestialPracticeBoardStack({
    required this.boardSize,
    required this.reducedMotion,
    required this.comboLocaleTurkish,
    required this.feedback,
    required this.board,
    required this.input,
    this.ghosts,
    this.led,
    this.entering,
  });

  final int boardSize;
  final bool reducedMotion;
  final bool comboLocaleTurkish;
  final Gameplay2PracticeFeedbackController? feedback;
  final Widget board;
  final Widget input;
  final Widget? ghosts;
  final Widget? led;
  final Widget? entering;

  @override
  Widget build(BuildContext context) {
    final celestial = feedback;
    if (celestial == null) {
      return Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [board, ?ghosts, ?led, ?entering, input],
      );
    }
    final flash = celestial.explosionFlash;
    final combo = celestial.comboCue;
    final wave = flash?.wave ?? combo?.wave ?? 1;
    final tier = ComboEscalationProfile.of(wave);
    final shakeDp = reducedMotion ? 0.0 : tier.shakeDp;
    return LayoutBuilder(
      builder: (context, constraints) {
        final side = constraints.biggest.shortestSide;
        final cell = side / boardSize;
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            Gameplay2VisualShake(
              shakeDp: shakeDp,
              token: flash?.identity,
              child: board,
            ),
            ?ghosts,
            ?led,
            ?entering,
            if (flash != null && !reducedMotion)
              IgnorePointer(
                child: Gameplay2ExplosionLayer(
                  key: ValueKey(flash.identity),
                  boardSize: boardSize,
                  cellExtent: cell,
                  gap: 0,
                  padding: 0,
                  flashes: flash.cells,
                  wave: flash.wave,
                  celestial: true,
                ),
              ),
            input,
            if (combo != null)
              Positioned.fill(
                child: Center(
                  child: Gameplay2ComboOverlay(
                    key: ValueKey(
                      'practice-combo-${combo.generation}-${combo.resolutionId}',
                    ),
                    wave: combo.wave,
                    bonusPoints: 0,
                    localeTurkish: comboLocaleTurkish,
                    celestial: true,
                    reducedMotion: reducedMotion,
                    boardWidth: side,
                    generation: combo.generation,
                    resolutionId: combo.resolutionId,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

final class _SemanticsGrid extends StatelessWidget {
  const _SemanticsGrid({
    required this.state,
    required this.enabled,
    required this.previewOfferIndex,
    required this.cornerMarks,
    required this.onTapCell,
  });

  final GameState state;
  final bool enabled;
  final int? previewOfferIndex;
  final bool cornerMarks;
  final ValueChanged<Coordinate> onTapCell;

  @override
  Widget build(BuildContext context) {
    final n = state.boardSize;
    final blocked = {for (final b in state.blocked) '${b.row}:${b.column}'};
    final selected = previewOfferIndex;
    final piece =
        selected == null || selected < 0 || selected >= state.offers.length
        ? null
        : state.offers[selected].pieceOrNull;
    return Column(
      children: [
        for (var row = 0; row < n; row++)
          Expanded(
            child: Row(
              children: [
                for (var col = 0; col < n; col++)
                  Expanded(
                    child: _CellSemantics(
                      key: ValueKey('board-cell-$row-$col'),
                      row: row,
                      column: col,
                      piece: state.cells[row][col],
                      blocked: blocked.contains('$row:$col'),
                      legalPreview:
                          piece != null &&
                          canPlaceAt(
                            boardSize: state.boardSize,
                            cells: state.cells,
                            blocked: state.blocked,
                            piece: piece,
                            tap: Coordinate(row: row, column: col),
                          ),
                      cornerMarks: cornerMarks,
                      enabled: enabled,
                      onTap: () => onTapCell(Coordinate(row: row, column: col)),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

final class _CellSemantics extends StatelessWidget {
  const _CellSemantics({
    super.key,
    required this.row,
    required this.column,
    required this.piece,
    required this.blocked,
    required this.legalPreview,
    required this.cornerMarks,
    required this.enabled,
    required this.onTap,
  });

  final int row;
  final int column;
  final Piece? piece;
  final bool blocked;
  final bool legalPreview;
  final bool cornerMarks;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final content = blocked
        ? 'blocked'
        : piece == null
        ? 'empty'
        : PieceGlyph.semanticsLabel(piece!);
    final label = 'Row ${row + 1}, column ${column + 1}, $content';
    return Semantics(
      button: enabled && !blocked,
      enabled: enabled && !blocked,
      label: label,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('board-ink-$row-$column'),
          onTap: enabled && !blocked ? onTap : null,
          child: legalPreview
              ? (cornerMarks
                    ? DualLineLedSlot(key: ValueKey('board-legal-$row-$column'))
                    : Padding(
                        padding: const EdgeInsets.all(5),
                        child: DecoratedBox(
                          key: ValueKey('board-legal-$row-$column'),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: GameTokens.accent.withValues(alpha: 0.85),
                              width: 1,
                            ),
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ))
              : const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// Legacy corner brackets or an inset square light for Celestial Practice.
///
/// Geometry matches the archived `target_overlay.svg` (viewBox 256, inset 28,
/// arm to 78). Stroke is 4.5/256. The center stays clear. Glow is clipped
/// to the cell.
final class LegalCornerTarget extends StatelessWidget {
  const LegalCornerTarget({
    super.key,
    this.softGlow = false,
    this.glowColor = GameTokens.accent,
  });

  final bool softGlow;
  final Color glowColor;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: LegalCornerTargetPainter(
        softGlow: softGlow,
        glowColor: glowColor,
      ),
      child: const SizedBox.expand(),
    );
  }
}

final class LegalCornerTargetPainter extends CustomPainter {
  const LegalCornerTargetPainter({
    this.softGlow = false,
    this.glowColor = GameTokens.accent,
  });

  final bool softGlow;
  final Color glowColor;

  static const _view = 256.0;

  /// Owner 2026-12-11: half of the archived 9/256 stroke.
  static const _stroke = 4.5;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    if (side <= 0) return;
    final origin = Offset((size.width - side) / 2, (size.height - side) / 2);
    double map(double value) => value / _view * side;
    Offset at(double x, double y) => origin + Offset(map(x), map(y));

    final path = Path()
      ..moveTo(at(28, 78).dx, at(28, 78).dy)
      ..lineTo(at(28, 40).dx, at(28, 40).dy)
      ..quadraticBezierTo(
        at(28, 28).dx,
        at(28, 28).dy,
        at(40, 28).dx,
        at(40, 28).dy,
      )
      ..lineTo(at(78, 28).dx, at(78, 28).dy)
      ..moveTo(at(178, 28).dx, at(178, 28).dy)
      ..lineTo(at(216, 28).dx, at(216, 28).dy)
      ..quadraticBezierTo(
        at(228, 28).dx,
        at(228, 28).dy,
        at(228, 40).dx,
        at(228, 40).dy,
      )
      ..lineTo(at(228, 78).dx, at(228, 78).dy)
      ..moveTo(at(228, 178).dx, at(228, 178).dy)
      ..lineTo(at(228, 216).dx, at(228, 216).dy)
      ..quadraticBezierTo(
        at(228, 228).dx,
        at(228, 228).dy,
        at(216, 228).dx,
        at(216, 228).dy,
      )
      ..lineTo(at(178, 228).dx, at(178, 228).dy)
      ..moveTo(at(78, 228).dx, at(78, 228).dy)
      ..lineTo(at(40, 228).dx, at(40, 228).dy)
      ..quadraticBezierTo(
        at(28, 228).dx,
        at(28, 228).dy,
        at(28, 216).dx,
        at(28, 216).dy,
      )
      ..lineTo(at(28, 178).dx, at(28, 178).dy);

    final width = map(_stroke);
    canvas.save();
    canvas.clipRect(origin & Size(side, side));
    if (softGlow) {
      // Continuous inset square light in the selected offer's material hue.
      // Keep the center empty and the halo inside the cell.
      final square = Path()..addRect(Rect.fromPoints(at(28, 28), at(228, 228)));
      canvas.drawPath(
        square,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 3.0
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, map(7))
          ..color = glowColor.withValues(alpha: 0.27),
      );
      canvas.drawPath(
        square,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = width * 0.85
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = ui.MaskFilter.blur(ui.BlurStyle.normal, map(2))
          ..color = glowColor.withValues(alpha: 0.30),
      );
      canvas.restore();
      return;
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width * 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = GameTokens.accent.withValues(alpha: 0.14),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = GameTokens.accent.withValues(alpha: 0.92),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant LegalCornerTargetPainter oldDelegate) =>
      oldDelegate.softGlow != softGlow || oldDelegate.glowColor != glowColor;
}
