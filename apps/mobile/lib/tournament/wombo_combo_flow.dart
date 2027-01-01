import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/application/game_constants.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/score_flight_overlay.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/advertising/wombo_ad_ledger.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx_scope.dart';
import 'package:puzzle_duel_mobile/presentation/game/offer_tray.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_completion_outbox.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_exit_confirmation.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_result_screen.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tutorial/shared_pattern_lesson.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Wombo uses the shared geometric resolver and Celestial queue presentation.
final class WomboComboFlow extends StatefulWidget {
  const WomboComboFlow({
    super.key,
    required this.controller,
    this.seed,
  });

  final TournamentController controller;
  final int? seed;

  @override
  State<WomboComboFlow> createState() => _WomboComboFlowState();
}

final class _WomboComboFlowState extends State<WomboComboFlow>
    with WidgetsBindingObserver {
  final GameSession _session = GameSession();
  final GlobalKey _boardKey = GlobalKey(debugLabel: 'wombo-board');
  final GlobalKey _scoreKey = GlobalKey(debugLabel: 'wombo-score');
  late final Gameplay2PracticeFeedbackController _feedback;
  GameSfx? _boundSfx;
  late int _seed;
  late String _completionId;
  late int _accountEpoch;
  PracticeIdentityScope? _completionScope;
  bool _xpPending = false;
  bool _finishing = false;
  bool _finished = false;
  bool _leaveInFlight = false;
  int? _adBoundary;
  Timer? _resultHold;
  MoveFeedbackKind? _seenFeedback;

  WomboPlayState get _play => _session.womboPlay!;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _feedback = Gameplay2PracticeFeedbackController.forProductionPractice(
      hapticsEnabled: widget.controller.settings.haptics,
    );
    _seed = widget.seed ?? Random().nextInt(1 << 31);
    _accountEpoch = widget.controller.accountStateEpoch;
    _completionScope = _captureScope();
    try {
      _session.startWomboPresentation(
        startRefillWomboCelestialPlay(_seed),
      );
    } on StateError {
      _seed = 42;
      _session.startWomboPresentation(
        startRefillWomboCelestialPlay(_seed),
      );
    }
    _completionId = _newCompletionId();
    _session.addListener(_onSession);
    widget.controller.addListener(_onWomboSync);
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'wombo_combo',
        ),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sfx = GameSfxScope.maybeOf(context);
    if (!identical(_boundSfx, sfx)) {
      _boundSfx?.removeListener(_syncMute);
      _boundSfx = sfx;
      _boundSfx?.addListener(_syncMute);
      _syncMute();
    }
    _feedback.setHapticsEnabled(widget.controller.settings.haptics);
  }

  void _syncMute() => _feedback.syncAudioMuted(_boundSfx?.muted ?? false);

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

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _boundSfx?.removeListener(_syncMute);
    _resultHold?.cancel();
    widget.controller.removeListener(_onWomboSync);
    _session.removeListener(_onSession);
    _session.dispose();
    _feedback.dispose();
    super.dispose();
  }

  String _newCompletionId() =>
      'wombo-$_seed-${DateTime.now().microsecondsSinceEpoch}-'
      '${Random.secure().nextInt(1 << 32).toRadixString(16)}';

  void _onSession() {
    if (!mounted) return;
    final view = _session.view;
    _feedback.setHapticsEnabled(widget.controller.settings.haptics);
    if (view.feedbackKind != MoveFeedbackKind.none &&
        view.feedbackKind != _seenFeedback) {
      _feedback.handleRejected();
    }
    _seenFeedback = view.feedbackKind;
    if (view.phase == GameScreenPhase.ended && !_finishing && !_finished) {
      _finishing = true;
      // The shared board has finished the actual resolver trace.
      unawaited(_finalize());
    }
    setState(() {});
  }

  void _onWomboSync() {
    if (mounted && _finished) setState(() {});
  }

  bool get _currentAccount =>
      widget.controller.accountStateEpoch == _accountEpoch;

  PracticeIdentityScope? _captureScope() {
    try {
      return widget.controller.identity.activeScope;
    } catch (_) {
      return null;
    }
  }

  Future<void> _finalize() async {
    final generation = _session.view.generation;
    final completionId = _completionId;
    final play = _play;
    final moves = _session.womboMoves;
    try {
      final ledger = WomboAdLedger(
        DirectoryKvStore(widget.controller.stateDirectory),
      );
      final completed = await ledger.recordCompletion(completionId);
      if (mounted && _session.view.generation == generation) {
        _adBoundary = WomboAdLedger.boundaryForCompleted(completed);
      }
    } catch (_) {
      _adBoundary = null;
    }
    if (!mounted || _session.view.generation != generation) return;
    final scope = _completionScope;
    var recorded = false;
    // Persist locally before attempting any account-bound network sync.
    if (_currentAccount && scope?.kind == PracticeIdentityKind.player) {
      try {
        final proof = WomboCompletionProof.verify(
          completionId: completionId,
          play: play,
          moves: moves,
        );
        await widget.controller.womboCompletions.record(
          scope: scope!,
          proof: proof,
        );
        recorded = true;
      } catch (_) {
        // No persisted proof means no XP claim in the result.
      }
    }
    if (!mounted || _session.view.generation != generation) return;
    _xpPending = recorded && _currentAccount;
    if (_xpPending) unawaited(widget.controller.syncWomboCompletions());
    void reveal() {
      if (!mounted || _session.view.generation != generation) return;
      setState(() {
        _finishing = false;
        _finished = true;
      });
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      reveal();
    } else {
      _resultHold = Timer(kResolutionCompletionBeat, reveal);
    }
  }

  Future<void> _leave() async {
    if (_leaveInFlight || _session.view.isResolving || _finishing) return;
    _leaveInFlight = true;
    final generation = _session.view.generation;
    try {
      if (!_finished) {
        final abandon = await confirmWomboExit(
          context,
          score: _play.board.score,
          turkish: TournamentCopy.of(context).isTurkish,
        );
        if (!abandon || !mounted || _session.view.generation != generation ||
            _session.view.isResolving || _finishing || _finished) return;
        // Active game only: no finalize, no proof or natural completion count.
        Navigator.of(context).pop();
        return;
      }
      final manager = widget.controller.ads;
      if (manager == null || !_currentAccount) {
        if (mounted) Navigator.of(context).pop();
        return;
      }
      await manager.continueAfterWomboResult(
        ledger: WomboAdLedger(DirectoryKvStore(widget.controller.stateDirectory)),
        boundary: _adBoundary,
        stillCurrent: () => mounted && _currentAccount &&
            _session.view.generation == generation,
        action: () {
          if (mounted) Navigator.of(context).pop();
        },
      );
    } finally {
      _leaveInFlight = false;
    }
  }

  Future<void> _restart() async {
    if (!_finished || _finishing) return;
    final manager = widget.controller.ads;
    if (manager == null || !_currentAccount) {
      _startAgain();
      return;
    }
    await manager.continueAfterWomboResult(
      ledger: WomboAdLedger(DirectoryKvStore(widget.controller.stateDirectory)),
      boundary: _adBoundary,
      stillCurrent: () => mounted && _finished && _currentAccount,
      action: _startAgain,
    );
  }

  void _startAgain() {
    if (!mounted) return;
    _resultHold?.cancel();
    _feedback.cancelActive();
    _completionId = _newCompletionId();
    _accountEpoch = widget.controller.accountStateEpoch;
    _completionScope = _captureScope();
    _adBoundary = null;
    _finishing = false;
    _finished = false;
    _xpPending = false;
    _seenFeedback = null;
    _session.startWomboPresentation(
      startRefillWomboCelestialPlay(_seed),
    );
  }

  ProfileFrameTier _frameTier() {
    final verified =
        widget.controller.sessionAuth?.cachedAccess?.isVerified == true;
    return presentationFrameTier(
          verified: verified,
          leagueId: PublicProfileCache.instance.own?.leagueId,
        ) ??
        ProfileFrameTier.neutral;
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    if (_finished) {
      final isPlayer = _completionScope?.kind == PracticeIdentityKind.player;
      final confirmation = _currentAccount
          ? widget.controller.womboConfirmation(_completionId)
          : null;
      final state = _currentAccount
          ? widget.controller.womboCompletionState(_completionId)
          : null;
      final xpStatus = !_currentAccount
          ? WomboResultXpStatus.unavailable
          : !isPlayer
          ? WomboResultXpStatus.guest
          : state == WomboCompletionState.confirmed && confirmation != null
          ? WomboResultXpStatus.confirmed
          : state == WomboCompletionState.rejected
          ? WomboResultXpStatus.rejected
          : _xpPending
          ? WomboResultXpStatus.pending
          : WomboResultXpStatus.unavailable;
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) unawaited(_leave());
        },
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: WomboResultScreen(
            turkish: copy.isTurkish,
            score: _play.board.score,
            bestWave: _play.bestWaveCount,
            bonusMoves: _play.bonusMovesGranted,
            xpStatus: xpStatus,
            confirmedXp: confirmation?.xpDelta,
            levelsGained: confirmation?.levelsGained,
            profile: _currentAccount && isPlayer
                ? PublicProfileCache.instance.progressionForEpoch(_accountEpoch)
                : null,
            onAgain: _restart,
            onHome: _leave,
          ),
        ),
      );
    }
    final view = _session.view;
    final state = view.canonicalState!;
    final verified =
        widget.controller.sessionAuth?.cachedAccess?.isVerified == true;
    final hideFrame = verified &&
        PublicProfileCache.instance.hidesLeagueOrnamentForEpoch(
          widget.controller.accountStateEpoch,
        );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leave());
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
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
                        IconButton(
                          key: const Key('nav-back'),
                          tooltip: copy.pick('End game', 'Oyunu bitir'),
                          onPressed: view.isResolving || _finishing
                              ? null
                              : _leave,
                          icon: const Icon(Icons.arrow_back),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            copy.womboCombo,
                            key: const Key('wombo-play-title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        IconButton(
                          key: const Key('wombo-pattern-help'),
                          tooltip: copy.isTurkish ? 'Patlama şekilleri' : 'Matching patterns',
                          onPressed: view.isResolving || _finishing ? null : () =>
                              showSharedPatternCatalog(context, turkish: copy.isTurkish),
                          icon: const Icon(Icons.help_outline),
                        ),
                        HudScoreReadout(
                          key: _scoreKey,
                          feedback: _feedback,
                          score: view.presentationScore,
                          pulse: view.scorePulse,
                          textKey: const Key('wombo-score'),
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
                        height: 48,
                        child: Row(
                          children: [
                            const SizedBox(width: 12),
                            Expanded(child: _WomboBudgetReadout(
                              view: view,
                              copy: copy,
                              boardSize: state.boardSize,
                              moveLimit: view.presentationMoveLimit ?? state.moveLimit,
                            )),
                            TextButton(
                              key: const Key('wombo-end-game'),
                              onPressed: view.isResolving || _finishing ? null : _leave,
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                minimumSize: const Size(0, 48),
                              ),
                              child: Text(copy.pick('End game', 'Oyunu bitir')),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: KeyedSubtree(
                          key: const Key('wombo-board'),
                          child: CelestialPlayBoard(
                            session: _session,
                            tier: _frameTier(),
                            hideLeagueFrame: hideFrame,
                            celestialFeedback: _feedback,
                            comboLocaleTurkish: copy.isTurkish,
                            boardKey: _boardKey,
                          ),
                        ),
                      ),
                        SizedBox(
                          key: const Key('offer-tray-frame'),
                          height: 152,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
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
      ),
    );
  }
}

/// Presentation only: the canonical budget remains authoritative for play and XP.
final class _WomboBudgetReadout extends StatefulWidget {
  const _WomboBudgetReadout({required this.view, required this.copy,
    required this.boardSize, required this.moveLimit});
  final GameSessionView view;
  final TournamentCopy copy;
  final int boardSize;
  final int moveLimit;

  @override
  State<_WomboBudgetReadout> createState() => _WomboBudgetReadoutState();
}

final class _WomboBudgetReadoutState extends State<_WomboBudgetReadout> {
  int _delta = 0;
  int _pulse = 0;

  @override
  void didUpdateWidget(covariant _WomboBudgetReadout oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.view.generation != oldWidget.view.generation) {
      _delta = 0;
    } else if (widget.view.bonusMovePulse != oldWidget.view.bonusMovePulse &&
        widget.view.bonusMoveDelta > 0) {
      _delta = widget.view.bonusMoveTotal;
      _pulse++;
    }
  }

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      Flexible(child: Text(
        '${widget.copy.budgetLine(widget.boardSize, widget.moveLimit)} · ${widget.copy.movesLeft(widget.view.presentationMovesRemaining)}',
        key: const Key('wombo-budget'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      )),
      SizedBox(width: 42, child: _delta == 0 ? null : TweenAnimationBuilder<double>(
        key: ValueKey(_pulse),
        tween: Tween(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 900),
        builder: (context, progress, child) {
          final opacity = progress < 0.7 ? 1.0 : ((1 - progress) / 0.3).clamp(0.0, 1.0).toDouble();
          return Opacity(opacity: opacity, child: Transform.translate(
            offset: Offset(0, MediaQuery.disableAnimationsOf(context) ? 0 : -5 * progress),
            child: child,
          ));
        },
        child: Text('+$_delta', key: const Key('wombo-bonus-pulse'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF8AFFA6), fontWeight: FontWeight.w900)),
      )),
    ],
  );
}

