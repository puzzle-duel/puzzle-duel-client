import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/application/game_constants.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx_scope.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/presentation/game/offer_tray.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/score_flight_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/icons/pzd_lucide_icons.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Full Wombo Combo flow on the shared GameSession / CORE-001 engine.
final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

final class WomboComboFlow extends StatefulWidget {
  const WomboComboFlow({super.key, required this.controller});

  final TournamentController controller;

  @override
  State<WomboComboFlow> createState() => _WomboComboFlowState();
}

final class _WomboComboFlowState extends State<WomboComboFlow>
    with WidgetsBindingObserver {
  final GameSession _session = GameSession();
  final GlobalKey _boardKey = GlobalKey(debugLabel: 'wombo-board');
  final GlobalKey _scoreKey = GlobalKey(debugLabel: 'wombo-score');
  Gameplay2PracticeFeedbackController? _celestialFeedback;
  bool _started = false;
  bool _revealResults = false;
  bool _awaitingReveal = false;
  bool _recorded = false;
  int? _seed;
  String? _sessionId;
  int? _adBoundary;
  Future<void>? _adWrite;
  int? _awardedXp;
  int? _awardedLevel;
  bool _xpPending = false;
  Timer? _resultHold;
  int _seenResolution = 0;
  List<WomboComboReward> _visibleRewards = const [];
  Future<void>? _remoteOpen;
  String? _adIdentity;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.addListener(_onSession);
    _celestialFeedback =
        Gameplay2PracticeFeedbackController.forProductionPractice(
          hapticsEnabled: widget.controller.settings.haptics,
        );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resultHold?.cancel();
    _celestialFeedback?.dispose();
    _session.removeListener(_onSession);
    _session.dispose();
    super.dispose();
  }

  void _onSession() {
    if (!mounted) return;
    final view = _session.view;
    final script = view.activeScript;
    if (script != null && script.resolutionId != _seenResolution) {
      _seenResolution = script.resolutionId;
      _celestialFeedback?.beginResolution(
        script,
        reducedMotion: MediaQuery.disableAnimationsOf(context),
      );
      if (view.womboLastRewards.isNotEmpty) {
        setState(() => _visibleRewards = view.womboLastRewards);
      }
    }
    if (view.phase == GameScreenPhase.ended &&
        !_revealResults &&
        !_awaitingReveal) {
      _awaitingReveal = true;
      unawaited(_finalize());
      _resultHold?.cancel();
      _resultHold = Timer(kResolutionCompletionBeat, () {
        if (!mounted || _session.view.phase != GameScreenPhase.ended) return;
        setState(() => _revealResults = true);
      });
    } else {
      setState(() {});
    }
  }

  Future<void> _start() async {
    final seed = Random.secure().nextInt(1 << 32);
    _seed = seed;
    _adIdentity =
        'wombo-${DateTime.now().toUtc().microsecondsSinceEpoch}-$seed';
    _sessionId = _adIdentity;
    _recorded = false;
    _revealResults = false;
    _awaitingReveal = false;
    _awardedXp = null;
    _awardedLevel = null;
    _xpPending = false;
    _adBoundary = null;
    _visibleRewards = const [];
    final ok = _session.startWomboRound(seed: seed);
    if (!ok) return;
    setState(() => _started = true);
    _remoteOpen = _openRemoteSession(seed);
    unawaited(_remoteOpen);
  }

  Future<void> _openRemoteSession(int seed) async {
    try {
      final result = await widget.controller.api.post('/v1/wombo/sessions', {
        'seed': seed,
        'clientSessionId': _sessionId,
        'rulesVersion': kWomboComboRules,
        'generatorVersion': kWomboComboGenerator,
        'boardSize': kWomboComboBoardSize,
      });
      final remoteId = result.map['sessionId'];
      if (remoteId is String && remoteId.isNotEmpty) {
        _sessionId = remoteId;
      }
    } catch (_) {
      // Offline play stays available; XP remains pending until a later submit.
    }
  }

  Future<void> _finalize() async {
    if (_recorded) return;
    final state = _session.view.canonicalState;
    if (state == null || state.status != GameStatus.ended) return;
    _recorded = true;
    _recordAdCompletion();
    await _submitResult(state);
  }

  void _recordAdCompletion() {
    final manager = widget.controller.ads;
    final sessionId = _adIdentity;
    if (manager == null || sessionId == null) return;
    _adWrite = () async {
      final boundary = await manager.recordWomboCompletion(sessionId);
      if (mounted && boundary != null) _adBoundary = boundary;
    }();
  }

  Future<void> _submitResult(GameState state) async {
    final seed = _seed;
    final pendingOpen = _remoteOpen;
    if (pendingOpen != null) {
      try {
        await pendingOpen;
      } catch (_) {}
    }
    final sessionId = _sessionId;
    if (sessionId == null || seed == null || !_uuid.hasMatch(sessionId)) {
      setState(() => _xpPending = true);
      return;
    }
    try {
      final result = await widget.controller.api.post(
        '/v1/wombo/sessions/$sessionId/results',
        {
          'seed': seed,
          'moves': [for (final move in _session.womboMoves) move.toJson()],
          'clientScore': state.score,
          'clientExtraMoves': _session.view.womboExtraMoves,
        },
      );
      if (!mounted) return;
      if (result.status == 200 || result.status == 201) {
        setState(() {
          _awardedXp = result.map['xpDelta'] as int?;
          _awardedLevel = result.map['level'] as int?;
          if (_awardedXp == null) {
            _xpPending = true;
            return;
          }
          _xpPending = false;
        });
      } else {
        setState(() => _xpPending = true);
      }
    } catch (_) {
      if (mounted) setState(() => _xpPending = true);
    }
  }

  Future<void> _continueHome() async {
    final manager = widget.controller.ads;
    if (manager == null) {
      if (mounted) Navigator.pop(context);
      return;
    }
    final pending = _adWrite;
    if (pending != null) {
      try {
        await pending;
      } catch (_) {}
    }
    if (!mounted) return;
    await manager.continueAfterWomboResult(
      boundary: _adBoundary,
      stillCurrent: () => mounted && _revealResults,
      action: () {
        if (mounted) Navigator.pop(context);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    if (!_started) {
      return _WomboIntro(
        copy: copy,
        onStart: _start,
        onClose: () => Navigator.pop(context),
      );
    }
    if (_revealResults) {
      final state = _session.view.canonicalState!;
      return _WomboResults(
        copy: copy,
        state: state,
        extraMoves: _session.view.womboExtraMoves,
        bestCombo: _session.view.womboBestCombo,
        awardedXp: _awardedXp,
        awardedLevel: _awardedLevel,
        xpPending: _xpPending,
        onHome: () => unawaited(_continueHome()),
        onAgain: () => unawaited(_start()),
      );
    }
    return _WomboPlay(
      copy: copy,
      session: _session,
      haptics: widget.controller.haptics,
      celestialFeedback: _celestialFeedback,
      boardKey: _boardKey,
      scoreKey: _scoreKey,
      rewards: _visibleRewards,
      onLeave: () => Navigator.pop(context),
      onRewardsConsumed: () => setState(() => _visibleRewards = const []),
    );
  }
}

final class _WomboIntro extends StatelessWidget {
  const _WomboIntro({
    required this.copy,
    required this.onStart,
    required this.onClose,
  });

  final TournamentCopy copy;
  final VoidCallback onStart;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton(
                      key: const Key('nav-back'),
                      tooltip: copy.back,
                      onPressed: onClose,
                      icon: const Icon(Icons.arrow_back),
                    ),
                    Expanded(
                      child: Text(
                        copy.womboCombo,
                        key: const Key('wombo-title'),
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
                const Spacer(),
                const Center(
                  child: PzdLucideIcon(
                    glyph: PzdLucideGlyph.zap,
                    color: Color(0xFFC084FC),
                    size: 56,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  copy.womboComboNew,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Color(0xFFC084FC),
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  copy.womboComboIntro,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: GameTokens.textSecondary),
                ),
                const SizedBox(height: 8),
                Text(
                  copy.budgetLine(
                    kWomboComboBoardSize,
                    kWomboComboBaseMoveLimit,
                  ),
                  textAlign: TextAlign.center,
                ),
                const Spacer(),
                FilledButton(
                  key: const Key('wombo-start'),
                  onPressed: onStart,
                  child: Text(copy.womboComboStart),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _WomboPlay extends StatelessWidget {
  const _WomboPlay({
    required this.copy,
    required this.session,
    required this.haptics,
    required this.boardKey,
    required this.scoreKey,
    required this.rewards,
    required this.onLeave,
    required this.onRewardsConsumed,
    this.celestialFeedback,
  });

  final TournamentCopy copy;
  final GameSession session;
  final TournamentHaptics haptics;
  final Gameplay2PracticeFeedbackController? celestialFeedback;
  final GlobalKey boardKey;
  final GlobalKey scoreKey;
  final List<WomboComboReward> rewards;
  final VoidCallback onLeave;
  final VoidCallback onRewardsConsumed;

  @override
  Widget build(BuildContext context) {
    final view = session.view;
    final state = view.canonicalState!;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: const Color(0x00000000),
        systemNavigationBarColor: const Color(0xFF070B14),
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
                          tooltip: copy.back,
                          onPressed: onLeave,
                          icon: const Icon(Icons.arrow_back),
                        ),
                        Expanded(
                          child: Text(
                            copy.womboCombo,
                            key: const Key('wombo-play-title'),
                            style: Theme.of(context).textTheme.titleLarge
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        HudScoreReadout(
                          key: scoreKey,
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
                  atmosphere: celestialFeedback == null
                      ? null
                      : CelestialComboAtmosphereOverlay(
                          source: celestialFeedback!,
                          readCue: () => celestialFeedback!.atmosphereCue,
                        ),
                  child: Column(
                    children: [
                      SizedBox(
                        height: 28,
                        child: Text(
                          '${copy.budgetLine(state.boardSize, state.moveLimit)} · ${copy.movesLeft(view.movesRemaining)}',
                          key: const Key('wombo-budget'),
                        ),
                      ),
                      if (view.womboBestCombo >= 2)
                        Text(
                          comboCopyTr(view.womboBestCombo.clamp(2, 6)),
                          key: const Key('wombo-combo-label'),
                          style: const TextStyle(
                            color: Color(0xFFC084FC),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      Expanded(
                        child: CelestialPlayBoard(
                          session: session,
                          tier: ProfileFrameTier.neutral,
                          celestialFeedback: celestialFeedback,
                          comboLocaleTurkish: copy.isTurkish,
                          boardKey: boardKey,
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
                                select: session.selectOffer,
                                readSelection: () =>
                                    session.view.selectedOfferIndex,
                                feedback: celestialFeedback,
                                index: index,
                              );
                              if (celestialFeedback == null) {
                                GameSfxScope.maybeOf(context)
                                    ?.play(GameSfxEvent.place);
                              }
                              haptics.selection();
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (rewards.isNotEmpty)
                _WomboRewardBanner(
                  rewards: rewards,
                  copy: copy,
                  onDone: onRewardsConsumed,
                ),
              Positioned.fill(
                child: ScoreFlightLayer(
                  session: session,
                  boardKey: boardKey,
                  scoreKey: scoreKey,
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

final class _WomboRewardBanner extends StatefulWidget {
  const _WomboRewardBanner({
    required this.rewards,
    required this.copy,
    required this.onDone,
  });

  final List<WomboComboReward> rewards;
  final TournamentCopy copy;
  final VoidCallback onDone;

  @override
  State<_WomboRewardBanner> createState() => _WomboRewardBannerState();
}

final class _WomboRewardBannerState extends State<_WomboRewardBanner> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) widget.onDone();
    });
  }

  @override
  Widget build(BuildContext context) {
    final extra = widget.rewards.fold<int>(
      0,
      (sum, reward) => sum + reward.extraMoves,
    );
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: Padding(
          padding: const EdgeInsets.only(top: 88),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xEE24143F),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFC084FC)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                '${widget.rewards.map((reward) => reward.labelTr).join(' · ')}  ${widget.copy.womboComboExtraMoves(extra)}',
                key: const Key('wombo-extra-move-banner'),
                style: const TextStyle(
                  color: GameTokens.textPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _WomboResults extends StatelessWidget {
  const _WomboResults({
    required this.copy,
    required this.state,
    required this.extraMoves,
    required this.bestCombo,
    required this.onHome,
    required this.onAgain,
    this.awardedXp,
    this.awardedLevel,
    this.xpPending = false,
  });

  final TournamentCopy copy;
  final GameState state;
  final int extraMoves;
  final int bestCombo;
  final int? awardedXp;
  final int? awardedLevel;
  final bool xpPending;
  final VoidCallback onHome;
  final VoidCallback onAgain;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  copy.womboComboDone,
                  key: const Key('wombo-results-title'),
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                Text(
                  copy.groupedScore(state.score),
                  key: const Key('wombo-results-score'),
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    color: GameTokens.scoreGlow,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text('${copy.womboComboDone} · ${state.turnsUsed}'),
                if (extraMoves > 0) Text(copy.womboComboExtraMoves(extraMoves)),
                if (bestCombo >= 2) Text(comboCopyTr(bestCombo.clamp(2, 6))),
                const SizedBox(height: 12),
                Text(
                  awardedXp != null
                      ? copy.womboComboXpAwarded(awardedXp!)
                      : copy.womboComboXpPending,
                  key: const Key('wombo-results-xp'),
                ),
                if (awardedLevel != null) Text('Lv $awardedLevel'),
                const Spacer(),
                FilledButton(
                  key: const Key('wombo-again'),
                  onPressed: onAgain,
                  child: Text(copy.womboComboStart),
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('wombo-home'),
                  onPressed: onHome,
                  child: Text(copy.back),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
