import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_flow_queue.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_row_entry.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/accessible_board.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/ghost_movement_preview.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Practice board ornament. The grid size is decided before this paints.
///
/// Source canvas 1024. The reference border centerline is
/// `[24, 24, 1000, 1000]` (span 976). The overlay is
/// `boardSide * 1024 / 976`, centered on the existing board rect.
/// Visible rail ink stays outside the grid padding on the supported
/// viewports. The PNG is not cropped or stretched.
abstract final class GameBoardLevelFrameCatalog {
  static const String assetDirectory = 'assets/game_board_frames';

  static const double sourceCanvas = 1024;
  static const double referenceOrigin = 24;
  static const double referenceSpan = 976;
  static const double safeApertureOrigin = 40;

  /// Inner edge of painted rail ink (alpha > 8) on the 400 px export.
  static const double paintedRailInnerPx = 13;
  static const double paintedRailExportPx = 400;

  /// First painted pixel from the canvas edge on the 400 px export.
  /// Legendary and Immortal reach x=3; every tier's top ink starts at y=2.
  static const double paintedOuterPx = 2;

  /// Vertical rail ink on the 400 px export. Top and bottom joints sit outside
  /// this band, so clipping to it keeps the side rails and drops the rectangle.
  static const double railClipOuterPx = 18;
  static const double railClipTopPx = 15;
  static const double railClipBottomPx = 385;

  static String assetPath(ProfileFrameTier tier) =>
      '$assetDirectory/${tier.wire}.png';

  static double overlaySide(double boardSide) =>
      boardSide * sourceCanvas / referenceSpan;

  /// Distance from the board's outer edge to the manifest-clear hole.
  static double safeApertureInset(double boardSide) =>
      boardSide * (safeApertureOrigin - referenceOrigin) / referenceSpan;

  /// Distance from the board's outer edge to visible rail ink.
  static double paintedRailInset(double boardSide) {
    final overlay = overlaySide(boardSide);
    final fromOverlay = paintedRailInnerPx / paintedRailExportPx * overlay;
    return fromOverlay - (overlay - boardSide) / 2;
  }
}

/// Guest, signed-out, unknown and unavailable progression stay on Neutral.
ProfileFrameTier resolvePracticeBoardFrame({
  required bool verified,
  required bool progressionEnabled,
  required bool cacheMatchesAccount,
  ProfileFrameTier? tier,
}) {
  if (!verified ||
      !progressionEnabled ||
      !cacheMatchesAccount ||
      tier == null) {
    return ProfileFrameTier.neutral;
  }
  return tier;
}

/// How far painted ink extends past the board edge at the reference scale.
double gameBoardFrameInkBeyond(double boardSide) {
  final overlay = GameBoardLevelFrameCatalog.overlaySide(boardSide);
  final outset = (overlay - boardSide) / 2;
  final margin =
      GameBoardLevelFrameCatalog.paintedOuterPx /
      GameBoardLevelFrameCatalog.paintedRailExportPx *
      overlay;
  return outset - margin;
}

/// Shared Practice and Tournament board. The grid uses the existing padded
/// square. The frame is the same PNG overlay. Ink that would pass the slot
/// is clipped at the header and tray boundary; the grid is not resized.
final class CelestialPlayBoard extends StatefulWidget {
  const CelestialPlayBoard({
    super.key,
    required this.session,
    required this.tier,
    this.hideLeagueFrame = false,
    this.celestialFeedback,
    this.comboLocaleTurkish = false,
    this.cornerLegalPreview = true,
    this.boardKey,
    this.padding = const EdgeInsets.all(8),
    this.maxWidthFraction,
    this.guidedTap,
    this.allowGhostPreview = true,
  });

  final GameSession session;
  final ProfileFrameTier tier;
  final bool hideLeagueFrame;
  final Gameplay2PracticeFeedbackController? celestialFeedback;
  final bool comboLocaleTurkish;
  final bool cornerLegalPreview;
  final Key? boardKey;

  /// Practice keeps the historical 8 px inset. Tournament play may pass a
  /// tighter inset so the board can approach the owner width target.
  final EdgeInsets padding;

  /// When set, the square board side is also capped at this fraction of the
  /// current screen width. Practice leaves this null and keeps prior sizing.
  final double? maxWidthFraction;

  /// Tutorial Dual Line LED target. Practice leaves this null.
  final Coordinate? guidedTap;

  /// Tutorial keeps the guided Dual Line LED as the only movement cue.
  final bool allowGhostPreview;

  @override
  State<CelestialPlayBoard> createState() => _CelestialPlayBoardState();
}

final class _CelestialPlayBoardState extends State<CelestialPlayBoard> {
  final CelestialRowEntryBus _bus = CelestialRowEntryBus();

  @override
  void dispose() {
    _bus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final tier = widget.tier;
    final celestialFeedback = widget.celestialFeedback;
    final comboLocaleTurkish = widget.comboLocaleTurkish;
    final cornerLegalPreview = widget.cornerLegalPreview;
    return ClipRect(
      child: Padding(
        padding: widget.padding,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final queue = session.view.celestialQueue;
            final ratio = queue == null
                ? 0.0
                : CelestialFlowQueue.heightRatio(
                    queue.first.length,
                    queue.length,
                  );
            final widthCap = widget.maxWidthFraction == null
                ? constraints.maxWidth
                : math.min(
                    constraints.maxWidth,
                    MediaQuery.sizeOf(context).width * widget.maxWidthFraction!,
                  );
            final side = math.min(
              widthCap,
              math.max(0.0, constraints.maxHeight / (1 + ratio)),
            );
            final queueHeight = side * ratio;
            final overlay = GameBoardLevelFrameCatalog.overlaySide(side);
            final outset = (overlay - side) / 2;
            final sizedBoard = SizedBox(
              key: const Key('play-board'),
              width: side,
              height: side,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  AccessibleBoard(
                    session: session,
                    view: session.view,
                    showPlacementPreview: true,
                    hideBlockedMark: true,
                    cornerLegalPreview: cornerLegalPreview,
                    decorativeBorder: false,
                    celestialFeedback: celestialFeedback,
                    comboLocaleTurkish: comboLocaleTurkish,
                    rowEntryBus: _bus,
                    boardSide: side,
                    guidedTap: widget.guidedTap,
                    ghostMovementPreview:
                        widget.allowGhostPreview &&
                        widget.guidedTap == null &&
                        session.view.canonicalState != null &&
                        ghostMovementPreviewEnabled(
                          ranked: session.isRankedCelestial,
                          boardSize: session.view.canonicalState!.boardSize,
                        ),
                  ),
                  if (!widget.hideLeagueFrame)
                    Positioned(
                      left: -outset,
                      top: -outset,
                      width: overlay,
                      height: overlay,
                      child: GameBoardLevelFrame(
                        key: const Key('level-board-frame'),
                        tier: tier,
                      ),
                    ),
                ],
              ),
            );
            final board = widget.boardKey == null
                ? sizedBoard
                : KeyedSubtree(key: widget.boardKey, child: sizedBoard);
            if (queue == null) return Center(child: board);
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: queueHeight,
                    child: ListenableBuilder(
                      listenable: _bus,
                      builder: (context, _) {
                        final pose = _bus.pose;
                        if (!pose.active) {
                          return CelestialFlowQueue(
                            rows: queue,
                            boardSide: side,
                            turkish: comboLocaleTurkish,
                          );
                        }
                        return CelestialQueueFlight(
                          pose: pose,
                          boardSide: side,
                          turkish: comboLocaleTurkish,
                        );
                      },
                    ),
                  ),
                  board,
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Decorative level frame. It does not take hits and does not change layout.
final class GameBoardLevelFrame extends StatelessWidget {
  const GameBoardLevelFrame({super.key, required this.tier});

  final ProfileFrameTier tier;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: ClipPath(
          clipper: const VerticalLeagueRailClipper(),
          child: Image.asset(
            GameBoardLevelFrameCatalog.assetPath(tier),
            fit: BoxFit.contain,
            alignment: Alignment.center,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            excludeFromSemantics: true,
          ),
        ),
      ),
    );
  }
}

/// Keeps the existing league PNG and shows only the left and right rails.
final class VerticalLeagueRailClipper extends CustomClipper<Path> {
  const VerticalLeagueRailClipper();

  @override
  Path getClip(Size size) {
    final export = GameBoardLevelFrameCatalog.paintedRailExportPx;
    final rail =
        size.width * GameBoardLevelFrameCatalog.railClipOuterPx / export;
    final top = size.height * GameBoardLevelFrameCatalog.railClipTopPx / export;
    final bottom =
        size.height * GameBoardLevelFrameCatalog.railClipBottomPx / export;
    final height = math.max(0.0, bottom - top);
    return Path()
      ..addRect(Rect.fromLTWH(0, top, rail, height))
      ..addRect(Rect.fromLTWH(size.width - rail, top, rail, height));
  }

  @override
  bool shouldReclip(covariant VerticalLeagueRailClipper oldClipper) => false;
}
