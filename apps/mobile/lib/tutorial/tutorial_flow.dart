import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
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
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_page_route.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_fixtures.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';

void openHowToPlayTutorial(
  BuildContext context,
  TournamentController controller,
) {
  Navigator.of(context).push(
    tournamentPageRoute<void>(
      settings: const RouteSettings(name: 'tutorial'),
      builder: (tutorialContext) => TutorialFlow(
        controller: controller,
        onSkip: () => Navigator.pop(tutorialContext),
        onStartPractice: () {
          final nav = Navigator.of(tutorialContext);
          nav.pop();
          if (nav.canPop()) nav.pop();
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
  var _seenResolution = 0;
  var _exiting = false;
  var _advanceScheduled = false;

  TutorialFixture get _fixture => kTutorialFixtures[_stage];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _feedback = Gameplay2PracticeFeedbackController.forProductionPractice(
      hapticsEnabled: widget.controller.settings.haptics,
    );
    _session.addListener(_onSession);
    _loadStage(0);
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

  void _loadStage(int stage) {
    _stage = stage;
    _awaitingSelect = true;
    _seenResolution = 0;
    final fixture = kTutorialFixtures[stage];
    _session.startPinnedTutorialRound(
      board: fixture.state,
      queueSeed: fixture.queueSeed,
      guidedOfferIndex: fixture.offerIndex,
      guidedTap: fixture.tap,
    );
  }

  void _onSession() {
    if (!mounted) return;
    final view = _session.view;
    if (view.selectedOfferIndex != null) {
      _awaitingSelect = false;
    }
    final script = view.activeScript;
    if (script != null && script.resolutionId != _seenResolution) {
      _seenResolution = script.resolutionId;
    }
    if (view.phase == GameScreenPhase.playing &&
        view.canonicalState != null &&
        view.canonicalState!.turnsUsed > 0 &&
        !_finished &&
        !_advanceScheduled) {
      _advanceScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _advanceAfterMove();
      });
    }
    setState(() {});
  }

  void _advanceAfterMove() {
    _advanceScheduled = false;
    final view = _session.view;
    if (view.phase != GameScreenPhase.playing) return;
    final appliedTurns = view.canonicalState?.turnsUsed ?? 0;
    if (appliedTurns < 1 || _finished) return;
    if (_stage >= kTutorialFixtures.length - 1) {
      setState(() => _finished = true);
      return;
    }
    setState(() => _loadStage(_stage + 1));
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
    _session.removeListener(_onSession);
    _session.dispose();
    _feedback.dispose();
    super.dispose();
  }

  String _prompt(TournamentCopy copy) {
    if (_finished) return copy.tutorialReadyBody;
    if (_stage == 0) {
      return _awaitingSelect ? copy.tutorialSelectGreen : copy.tutorialTapGlow;
    }
    if (_stage == 1) {
      return _awaitingSelect
          ? copy.tutorialSelectGreen
          : copy.tutorialWatchArrows;
    }
    return _awaitingSelect ? copy.tutorialSelectFinale : copy.tutorialTapGlow;
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    if (_finished) {
      return _TutorialReady(
        copy: copy,
        onStartPractice: () =>
            unawaited(_persistAndExit(widget.onStartPractice, skipped: false)),
      );
    }
    final view = _session.view;
    final state = view.canonicalState;
    if (state == null) {
      return const Scaffold(
        backgroundColor: GameTokens.bgDeep,
        body: SizedBox.shrink(),
      );
    }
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
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Text(
                          _prompt(copy),
                          key: const Key('tutorial-prompt'),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Expanded(
                        child: CelestialPlayBoard(
                          session: _session,
                          tier: ProfileFrameTier.neutral,
                          hideLeagueFrame: true,
                          celestialFeedback: _feedback,
                          comboLocaleTurkish: copy.isTurkish,
                          boardKey: _boardKey,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          guidedTap: view.selectedOfferIndex == null
                              ? null
                              : _fixture.tap,
                        ),
                      ),
                      SizedBox(
                        key: const Key('offer-tray-frame'),
                        height: 132,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: _awaitingSelect
                                  ? Border.all(
                                      color: GameTokens.success,
                                      width: 1.4,
                                    )
                                  : null,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: OfferTray(
                              offers: state.offers,
                              selectedIndex: view.selectedOfferIndex,
                              enabled: view.acceptsInput,
                              selectionLabel: copy.selectPiece,
                              translucentChrome: true,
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
            ],
          ),
        ),
      ),
    );
  }
}

final class _TutorialReady extends StatelessWidget {
  const _TutorialReady({required this.copy, required this.onStartPractice});

  final TournamentCopy copy;
  final VoidCallback onStartPractice;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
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
                const SizedBox(height: 28),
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
    );
  }
}
