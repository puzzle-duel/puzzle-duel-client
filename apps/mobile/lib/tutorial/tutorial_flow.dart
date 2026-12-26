import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/presentation/game/offer_tray.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/score_flight_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/practice_flow.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_page_route.dart';
import 'package:puzzle_duel_mobile/tutorial/shared_pattern_lesson.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_fixtures.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';

void openHowToPlayTutorial(
  BuildContext context,
  TournamentController controller, {
  bool popSourceOnStartPractice = true,
}) {
  Navigator.of(context).push(
    tournamentPageRoute<void>(
      settings: const RouteSettings(name: 'tutorial'),
      builder: (tutorialContext) => TutorialFlow(
        controller: controller,
        onSkip: () => Navigator.pop(tutorialContext),
        onStartPractice: () {
          final nav = Navigator.of(tutorialContext);
          nav.pop();
          if (popSourceOnStartPractice && nav.canPop()) nav.pop();
          nav.push(
            tournamentPageRoute<void>(
              settings: const RouteSettings(name: 'practice'),
              builder: (_) => PracticeFlow(controller: controller),
            ),
          );
        },
      ),
    ),
  );
}

/// Real-board tutorial. Isolated from Practice records, ads, XP, and league.
final class TutorialFlow extends StatefulWidget {
  const TutorialFlow({
    super.key,
    required this.controller,
    required this.onSkip,
    required this.onStartPractice,
  });

  final TournamentController controller;
  final VoidCallback onSkip;
  final VoidCallback onStartPractice;

  @override
  State<TutorialFlow> createState() => _TutorialFlowState();
}

final class _TutorialFlowState extends State<TutorialFlow>
    with WidgetsBindingObserver {
  final GameSession _session = GameSession();
  late final Gameplay2PracticeFeedbackController _feedback;
  final GlobalKey _boardKey = GlobalKey(debugLabel: 'tutorial-board');
  final GlobalKey _scoreKey = GlobalKey(debugLabel: 'tutorial-score');
  var _stage = 0;
  var _awaitingSelect = true;
  var _finished = false;
  var _exiting = false;
  var _advanceScheduled = false;
  var _rebuildScheduled = false;
  var _guideReady = true;
  var _showingExplanation = false;
  var _continueConsumed = false;
  var _lastWaves = 0;
  var _lastCombo = 0;
  int? _frameEpoch;

  TutorialMove get _move => kTutorialFixture.moves[_stage];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _feedback = Gameplay2PracticeFeedbackController.forProductionPractice(
      hapticsEnabled: widget.controller.settings.haptics,
    );
    _session.addListener(_onSession);
    _feedback.addListener(_onSession);
    widget.controller.addListener(_ensureBoardFrame);
    _ensureBoardFrame();
    _session.startPinnedTutorialRound(
      board: kTutorialFixture.state,
      queueSeed: kTutorialFixture.queueSeed,
      guidedOfferIndex: kTutorialFixture.moves.first.offerIndex,
      guidedTap: kTutorialFixture.moves.first.tap,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _feedback.enterBackground();
        _session.reconcileScorePresentation();
      case AppLifecycleState.resumed:
        _feedback.leaveBackground();
      case AppLifecycleState.inactive:
        break;
    }
  }

  void _ensureBoardFrame() {
    final epoch = widget.controller.accountStateEpoch;
    if (_frameEpoch == epoch) return;
    _frameEpoch = epoch;
    unawaited(
      OwnPublicSettingsCoordinator.instance.load(
        api: widget.controller.api,
        epoch: epoch,
        verified:
            widget.controller.sessionAuth?.cachedAccess?.isVerified == true,
      ),
    );
  }

  ProfileFrameTier _practiceFrameTier() {
    final epoch = widget.controller.accountStateEpoch;
    final verified =
        widget.controller.sessionAuth?.cachedAccess?.isVerified == true;
    if (adaptiveLeagueFramesEnabled()) {
      return presentationFrameTier(
            leagueEnabled: true,
            verified: verified,
            leagueId: PublicProfileCache.instance.own?.leagueId,
            levelTier: PublicProfileCache.instance.tierForEpoch(epoch),
          ) ??
          ProfileFrameTier.neutral;
    }
    return resolvePracticeBoardFrame(
      verified: verified,
      progressionEnabled: playerProgressionFeatureEnabled(),
      cacheMatchesAccount: PublicProfileCache.instance.epoch == epoch,
      tier: PublicProfileCache.instance.tierForEpoch(epoch),
    );
  }

  bool _hidePracticeLeagueFrame() {
    final verified =
        widget.controller.sessionAuth?.cachedAccess?.isVerified == true;
    return verified &&
        PublicProfileCache.instance.hidesLeagueOrnamentForEpoch(
          widget.controller.accountStateEpoch,
        );
  }

  bool get _presentationSettled {
    final view = _session.view;
    if (view.phase != GameScreenPhase.playing) return false;
    if (view.canonicalState == null) return false;
    if (view.presentationScore != view.score) return false;
    if (view.scoreFlights.isNotEmpty && view.presentationScore != view.score) {
      return false;
    }
    if (_feedback.comboCue != null) return false;
    return true;
  }

  void _captureEngineResult() {
    final applied = _session.view.activeScript?.applied;
    if (applied == null) return;
    _lastWaves = applied.waves.length;
    _lastCombo = applied.comboCount;
  }

  void _onSession() {
    if (!mounted) return;
    final view = _session.view;
    if (view.selectedOfferIndex != null) {
      _awaitingSelect = false;
    }
    _captureEngineResult();
    final turnsUsed = view.canonicalState?.turnsUsed ?? 0;
    if (turnsUsed == _stage + 1 && !_finished) {
      _guideReady = false;
    }
    if (_presentationSettled &&
        turnsUsed == _stage + 1 &&
        !_finished &&
        !_showingExplanation &&
        !_advanceScheduled) {
      _advanceScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _showExplanationAfterMove();
      });
    }
    _scheduleRebuild();
  }

  void _scheduleRebuild() {
    if (_rebuildScheduled) return;
    _rebuildScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _rebuildScheduled = false;
      if (mounted) setState(() {});
    });
  }

  void _showExplanationAfterMove() {
    _advanceScheduled = false;
    if (!_presentationSettled || _finished || _showingExplanation) return;
    final turnsUsed = _session.view.canonicalState?.turnsUsed ?? 0;
    if (turnsUsed != _stage + 1) return;
    _captureEngineResult();
    final lastMove = _stage >= kTutorialFixture.moves.length - 1;
    if (lastMove) {
      _session.clearTutorialGuide();
    }
    setState(() {
      _showingExplanation = true;
      _continueConsumed = false;
      _guideReady = false;
      if (lastMove) {
        _finished = true;
      }
    });
  }

  void _continueAfterExplanation() {
    if (!mounted ||
        !_showingExplanation ||
        _finished ||
        _continueConsumed ||
        !_presentationSettled) {
      return;
    }
    if (_stage >= kTutorialFixture.moves.length - 1) return;
    _continueConsumed = true;
    final next = _stage + 1;
    _session.setTutorialGuide(
      guidedOfferIndex: kTutorialFixture.moves[next].offerIndex,
      guidedTap: kTutorialFixture.moves[next].tap,
    );
    setState(() {
      _stage = next;
      _awaitingSelect = true;
      _guideReady = true;
      _showingExplanation = false;
    });
  }

  Future<void> _persistAndExit(
    VoidCallback action, {
    required bool skipped,
  }) async {
    if (_exiting) return;
    _exiting = true;
    final store = TutorialStore.forDirectory(widget.controller.stateDirectory);
    if (skipped) {
      store.markSkipped();
    } else {
      store.markCompleted();
    }
    action();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.controller.removeListener(_ensureBoardFrame);
    _session.removeListener(_onSession);
    _feedback.removeListener(_onSession);
    _session.dispose();
    _feedback.dispose();
    super.dispose();
  }

  String _guidancePrompt(TournamentCopy copy) {
    if (_stage == 0) {
      return _awaitingSelect ? copy.tutorialSelectGreen : copy.tutorialTapGlow;
    }
    if (_stage == 1) {
      return _awaitingSelect
          ? copy.tutorialSelectCombo
          : copy.tutorialWatchArrows;
    }
    return _awaitingSelect ? copy.tutorialSelectFinale : copy.tutorialTapGlow;
  }

  String _explanation(TournamentCopy copy) {
    if (_stage == 0) {
      return _lastWaves >= 1
          ? copy.tutorialExplainFirst
          : copy.tutorialExplainResolved;
    }
    if (_stage == 1) {
      return _lastWaves >= 2
          ? copy.tutorialExplainChain
          : copy.tutorialExplainResolved;
    }
    return _lastCombo >= 2 && _lastWaves >= 2
        ? copy.tutorialExplainAdvanced
        : copy.tutorialExplainResolved;
  }

  String _prompt(TournamentCopy copy) {
    if (_showingExplanation || _finished) return _explanation(copy);
    return _guidancePrompt(copy);
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final view = _session.view;
    final state = view.canonicalState;
    if (state == null) {
      return const Scaffold(
        backgroundColor: GameTokens.bgDeep,
        body: SizedBox.shrink(),
      );
    }
    final turnsUsed = state.turnsUsed;
    final guiding =
        !_finished &&
        !_showingExplanation &&
        _guideReady &&
        _presentationSettled &&
        turnsUsed == _stage;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: const Color(0x00000000),
        systemNavigationBarColor: const Color(0xFF070B14),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ArcadeBackdrop(
          child: Stack(
            children: [
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xC4070B14),
                          Color(0x66070B14),
                          Color(0x00070B14),
                        ],
                        stops: [0.0, 0.18, 0.42],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: GameplayAtmosphereScaffold(
                  navigationBar: SizedBox(
                    height: 52,
                    child: Row(
                      children: [
                        TextButton(
                          key: const Key('tutorial-skip'),
                          onPressed: _exiting
                              ? null
                              : () => unawaited(
                                  _persistAndExit(widget.onSkip, skipped: true),
                                ),
                          child: Text(copy.tutorialSkip),
                        ),
                        Expanded(
                          child: Text(
                            copy.tutorialProgress(_stage + 1, 3),
                            key: const Key('tutorial-progress'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: GameTokens.textSecondary,
                            ),
                          ),
                        ),
                        HudScoreReadout(
                          key: _scoreKey,
                          feedback: _feedback,
                          score: liveHudScore(
                            seriesScore: null,
                            canonical: view.score,
                            presented: view.presentationScore,
                          ),
                          pulse: view.scorePulse,
                          textKey: const Key('tutorial-score'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                    ),
                  ),
                  atmosphere: CelestialComboAtmosphereOverlay(
                    source: _feedback,
                    readCue: () => _feedback.atmosphereCue,
                  ),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 28,
                        child: Text(
                          '${copy.budgetLine(state.boardSize, state.moveLimit)} · ${copy.movesLeft(view.movesRemaining)}',
                          key: const Key('tutorial-budget'),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SizedBox(
                              key: const Key('tutorial-prompt'),
                              height: _TutorialPromptSlot.height,
                              child: Align(
                                alignment: Alignment.center,
                                child: AnimatedSwitcher(
                                  duration: const Duration(milliseconds: 220),
                                  switchInCurve: Curves.easeOut,
                                  switchOutCurve: Curves.easeIn,
                                  child: Text(
                                    _prompt(copy),
                                    key: ValueKey(
                                      'tutorial-prompt-${_finished
                                          ? 'ready'
                                          : _showingExplanation
                                          ? 'explain-$_stage'
                                          : '$_stage-$_awaitingSelect-$_guideReady'}',
                                    ),
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: IgnorePointer(
                          ignoring: _showingExplanation || _finished,
                          child: CelestialPlayBoard(
                            session: _session,
                            tier: _practiceFrameTier(),
                            hideLeagueFrame: _hidePracticeLeagueFrame(),
                            celestialFeedback: _feedback,
                            comboLocaleTurkish: copy.isTurkish,
                            boardKey: _boardKey,
                            guidedTap:
                                guiding && view.selectedOfferIndex != null
                                ? _move.tap
                                : null,
                          ),
                        ),
                      ),
                      SizedBox(
                        key: const Key('offer-tray-frame'),
                        height: 152,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: IgnorePointer(
                                ignoring: _showingExplanation || _finished,
                                child: OfferTray(
                                  offers: state.offers,
                                  selectedIndex: view.selectedOfferIndex,
                                  enabled:
                                      view.acceptsInput &&
                                      !_finished &&
                                      !_showingExplanation,
                                  selectionLabel: copy.selectPiece,
                                  translucentChrome: true,
                                  guidedIndex: guiding && _awaitingSelect
                                      ? _move.offerIndex
                                      : null,
                                  onSelect: (index) {
                                    applyTraySelection(
                                      select: _session.selectOffer,
                                      readSelection: () =>
                                          _session.view.selectedOfferIndex,
                                      feedback: _feedback,
                                      index: index,
                                    );
                                    widget.controller.haptics.selection();
                                  },
                                ),
                              ),
                            ),
                            if (_showingExplanation && !_finished)
                              _TutorialContinueOverlay(
                                label: copy.tutorialContinue,
                                onContinue: _continueConsumed
                                    ? null
                                    : _continueAfterExplanation,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: ScoreFlightLayer(
                  session: _session,
                  boardKey: _boardKey,
                  scoreKey: _scoreKey,
                  turkish: copy.isTurkish,
                ),
              ),
              if (_finished)
                Positioned.fill(
                  child: _TutorialReadyOverlay(
                    copy: copy,
                    onStartPractice: () => unawaited(
                      _persistAndExit(widget.onStartPractice, skipped: false),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Reserved prompt slot. Guidance and explanation share this height so the
/// board does not reflow when the longer explanation replaces the short cue.
abstract final class _TutorialPromptSlot {
  static const height = 96.0;
}

/// Continue overlay anchored to the existing offer tray.
///
/// Fills the tray bounds only. It does not add height to the tutorial column,
/// so the board, spawn queue, and tray stay put while **DEVAM** is visible.
final class _TutorialContinueOverlay extends StatelessWidget {
  const _TutorialContinueOverlay({
    required this.label,
    required this.onContinue,
  });

  final String label;
  final VoidCallback? onContinue;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Opacity(opacity: value, child: child);
      },
      child: ColoredBox(
        key: const Key('tutorial-continue-overlay'),
        color: GameTokens.bgDeep.withValues(alpha: 0.42),
        child: Center(
          child: _TutorialContinueButton(label: label, onPressed: onContinue),
        ),
      ),
    );
  }
}

/// Compact continue control centered on the offer-tray overlay.
///
/// Height stays 50 logical pixels. Width is 144, or 132 on narrow phones.
final class _TutorialContinueButton extends StatelessWidget {
  const _TutorialContinueButton({required this.label, required this.onPressed});

  static const designWidth = 144.0;
  static const narrowWidth = 132.0;
  static const designHeight = 50.0;

  final String label;
  final VoidCallback? onPressed;

  static double widthForScreen(double screenWidth) =>
      screenWidth < 360 ? narrowWidth : designWidth;

  @override
  Widget build(BuildContext context) {
    final width = widthForScreen(MediaQuery.sizeOf(context).width);
    const height = designHeight;
    final radius = BorderRadius.circular(14);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: GameTokens.bgDeep.withValues(alpha: 0.35),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SizedBox(
        width: width,
        height: height,
        child: FilledButton(
          key: const Key('tutorial-continue'),
          onPressed: onPressed,
          style: FilledButton.styleFrom(
            backgroundColor: GameTokens.accent,
            foregroundColor: GameTokens.bgDeep,
            disabledBackgroundColor: GameTokens.accent.withValues(alpha: 0.45),
            disabledForegroundColor: GameTokens.bgDeep.withValues(alpha: 0.7),
            elevation: 0,
            shadowColor: Colors.transparent,
            padding: EdgeInsets.zero,
            minimumSize: Size(width, height),
            maximumSize: Size(width, height),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            shape: RoundedRectangleBorder(borderRadius: radius),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.6,
              height: 1,
            ),
          ),
          child: Text(label, textAlign: TextAlign.center),
        ),
      ),
    );
  }
}

final class _TutorialReadyOverlay extends StatelessWidget {
  const _TutorialReadyOverlay({
    required this.copy,
    required this.onStartPractice,
  });

  final TournamentCopy copy;
  final VoidCallback onStartPractice;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - value)),
            child: child,
          ),
        );
      },
      child: ColoredBox(
        color: GameTokens.bgDeep.withValues(alpha: 0.55),
        child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: GameTokens.surfaceHigh.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        copy.tutorialReadyTitle,
                        key: const Key('tutorial-ready-title'),
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        copy.tutorialReadyBody,
                        key: const Key('tutorial-ready-body'),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      SharedPatternLesson(turkish: copy.isTurkish),
                      const SizedBox(height: 20),
                      FilledButton(
                        key: const Key('tutorial-start-practice'),
                        onPressed: onStartPractice,
                        child: Text(copy.tutorialStartPractice),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
