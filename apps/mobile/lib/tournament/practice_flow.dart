import 'dart:async';

import '../advertising/pzd_ad_configuration.dart';
import '../advertising/pzd_ad_manager.dart';
import '../advertising/pzd_ad_slot.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/badges/domain/badge_milestones.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_card_data.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_preview.dart';
import 'package:puzzle_duel_mobile/application/game_constants.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx_scope.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/score_flight_overlay.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/presentation/game/offer_tray.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_celestial_feedback_config.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_combo_friendly_config.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_dynamic_fun_config.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/practice_store.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Offline practice. It never calls the tournament API.
final class PracticeFlow extends StatefulWidget {
  const PracticeFlow({super.key, required this.controller});

  final TournamentController controller;

  @override
  State<PracticeFlow> createState() => _PracticeFlowState();
}

final class _PracticeFlowState extends State<PracticeFlow>
    with WidgetsBindingObserver {
  final GameSession _session = GameSession();
  late PracticeStore _store = widget.controller.practiceStore();
  DifficultyProfile? _profile;
  int? _seed;
  bool _recorded = false;
  bool _review = false;
  bool _replayed = false;
  bool _revealResults = false;
  bool _awaitingReveal = false;
  GameState? _finished;
  int? _deviceBest;
  RecordShareData? _shareData;
  int? _shareAccountEpoch;
  int? _roundAccountEpoch;
  int _seenResolution = 0;
  MoveFeedbackKind? _seenFeedback;
  Timer? _resultHold;
  int? _adCompletionBoundary;
  int _adRound = 0;
  int _adCompletionRound = 0;
  Future<void>? _adCompletionWrite;
  Gameplay2PracticeFeedbackController? _celestialFeedback;
  final GlobalKey _boardKey = GlobalKey(debugLabel: 'practice-board');
  final GlobalKey _scoreKey = GlobalKey(debugLabel: 'practice-score-anchor');
  GameSfx? _boundSfx;
  int? _frameEpoch;

  bool get _celestialEnabled => PracticeCelestialFeedbackConfig.enabled;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _session.addListener(_onSession);
    widget.controller.addListener(_ensureBoardFrame);
    _ensureBoardFrame();
    if (_celestialEnabled) {
      _celestialFeedback =
          Gameplay2PracticeFeedbackController.forProductionPractice(
            hapticsEnabled: widget.controller.settings.haptics,
          );
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final sfx = GameSfxScope.maybeOf(context);
    if (!identical(_boundSfx, sfx)) {
      _boundSfx?.removeListener(_syncCelestialMute);
      _boundSfx = sfx;
      _boundSfx?.addListener(_syncCelestialMute);
      _syncCelestialMute();
    }
    _celestialFeedback?.setHapticsEnabled(widget.controller.settings.haptics);
  }

  void _syncCelestialMute() {
    _celestialFeedback?.syncAudioMuted(_boundSfx?.muted ?? false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final feedback = _celestialFeedback;
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        feedback?.enterBackground();
        _session.reconcileScorePresentation();
      case AppLifecycleState.resumed:
        feedback?.leaveBackground();
      case AppLifecycleState.inactive:
        break;
    }
  }

  bool get _reduceMotion {
    final mq = MediaQuery.maybeOf(context);
    return (mq?.disableAnimations ?? false) ||
        WidgetsBinding
            .instance
            .platformDispatcher
            .accessibilityFeatures
            .reduceMotion;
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

  void _onSession() {
    if (!mounted) return;
    _celestialFeedback?.setHapticsEnabled(widget.controller.settings.haptics);
    final view = _session.view;
    final script = view.activeScript;
    final celestial = _celestialFeedback;
    if (script != null && script.resolutionId != _seenResolution) {
      _seenResolution = script.resolutionId;
      // Progressive Celestial owns placement/clear haptics when active.
      if (celestial == null) {
        if (script.applied.scoreDelta > 0) {
          widget.controller.haptics.cleared();
        } else {
          widget.controller.haptics.accepted();
        }
      }
    }
    if (view.feedbackKind == MoveFeedbackKind.rejected &&
        _seenFeedback != MoveFeedbackKind.rejected) {
      if (celestial != null) {
        celestial.handleRejected();
      } else {
        widget.controller.haptics.rejected();
        GameSfxScope.maybeOf(context)?.play(GameSfxEvent.reject);
      }
    }
    _seenFeedback = view.feedbackKind;

    // Stay on the board through terminal resolution; reveal results only after
    // the session reaches [GameScreenPhase.ended] (animation complete).
    if (view.phase == GameScreenPhase.ended &&
        !_revealResults &&
        !_awaitingReveal) {
      _awaitingReveal = true;
      unawaited(_maybeRecord());
      if (_reduceMotion) {
        setState(() => _revealResults = true);
        return;
      }
      _resultHold?.cancel();
      _resultHold = Timer(kResolutionCompletionBeat, () {
        if (!mounted || _session.view.phase != GameScreenPhase.ended) {
          return;
        }
        setState(() => _revealResults = true);
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _boundSfx?.removeListener(_syncCelestialMute);
    _resultHold?.cancel();
    _celestialFeedback?.dispose();
    _celestialFeedback = null;
    widget.controller.removeListener(_ensureBoardFrame);
    _session.removeListener(_onSession);
    _session.dispose();
    super.dispose();
  }

  Future<void> _start(
    DifficultyProfile profile, {
    int? seed,
    bool replay = false,
  }) async {
    _resultHold?.cancel();
    _celestialFeedback?.cancelActive();
    _adCompletionBoundary = null;
    _adCompletionWrite = null;
    _adRound++;
    final round = _adRound;
    final store = widget.controller.practiceStore();
    final accountEpoch = widget.controller.accountStateEpoch;
    bool current() =>
        mounted &&
        round == _adRound &&
        accountEpoch == widget.controller.accountStateEpoch;
    final freshCelestial = !_historicalPracticeTestOnly && seed == null && !replay;
    final difficulty = celestialPracticeDisplayDifficulty(profile).wire;
    final recent = freshCelestial
        ? await store.recentCelestialBoardHashes(difficulty)
        : const <String>[];
    if (!current()) return;

    var issued =
        seed ??
        (freshCelestial ? store.freshCelestialSeed() : await store.nextSeed());
    if (!current()) return;
    var started = false;
    String? acceptedHash;
    for (var attempt = 0; attempt < (freshCelestial ? 8 : 1); attempt++) {
      if (attempt > 0) issued = store.freshCelestialSeed();
      started = _historicalPracticeTestOnly
          ? _session.startRound(
              profile: profile,
              seed: issued,
              practiceComboFriendly: PracticeComboFriendlyConfig.enabled,
              practiceDynamicFun: PracticeDynamicFunConfig.enabled,
            )
          : _session.startFinalPatternPracticeRound(
              profile: profile,
              seed: issued,
            );
      if (!started) continue;
      if (!freshCelestial) break;
      final state = _session.view.canonicalState!;
      final hash = celestialPracticeInitialBoardFingerprint(state);
      if (!recent.contains(hash)) {
        acceptedHash = hash;
        break;
      }
      started = false;
    }
    if (!current()) return;
    if (!started) {
      if (freshCelestial) _openDifficultyPicker();
      return;
    }
    // Publish the actual accepted seed; Same Puzzle uses it without rerolling.
    _store = store;
    _roundAccountEpoch = accountEpoch;
    setState(() {
      _profile = profile;
      _seed = issued;
      _recorded = false;
      if (_isCelestialPracticeGenerator(_session.generatorVersionId)) {
        _deviceBest = null;
        _shareData = null;
        _shareAccountEpoch = null;
      }
      _review = false;
      _replayed = replay;
      _revealResults = false;
      _awaitingReveal = false;
      // Keep prior finished snapshot across replay so Back can return to results.
      if (!replay) {
        _finished = null;
        _shareData = null;
        _shareAccountEpoch = null;
      }
    });
    if (acceptedHash != null) {
      await store.rememberCelestialBoardHash(difficulty, acceptedHash);
    }
  }

  /// Shared legacy + Celestial completion path. Never blocks the result screen.
  void _recordPracticeBadgeCompletion(
    PracticeRecord record, {
    required int expectedEpoch,
  }) {
    if (!mounted || expectedEpoch != _roundAccountEpoch ||
        expectedEpoch != widget.controller.accountStateEpoch ||
        record.terminalReason.trim().isEmpty) {
      return;
    }
    if (!BadgeMilestones.isSupportedPracticePair(
      record.rulesVersion,
      record.generatorVersion,
    )) {
      return;
    }
    final completedAt = DateTime.tryParse(record.completedAt)?.toUtc();
    if (completedAt == null) return;
    final scope = widget.controller.identity.activeScope;
    final epoch = widget.controller.accountStateEpoch;
    unawaited(
      widget.controller.recordCompletedPracticeBadge(
        completionId: record.sessionId,
        completedAtMs: completedAt.millisecondsSinceEpoch,
        difficulty: record.difficulty,
        rulesVersion: record.rulesVersion,
        generatorVersion: record.generatorVersion,
        expectedScope: scope,
        expectedEpoch: epoch,
      ),
    );
  }

  Future<void> _maybeRecord() async {
    if (!mounted || _recorded) return;
    final state = _session.view.canonicalState;
    final profile = _profile;
    final seed = _seed;
    if (state == null ||
        profile == null ||
        seed == null ||
        state.status != GameStatus.ended) {
      return;
    }
    _recorded = true;
    _finished = state;
    _shareData = null;
    _shareAccountEpoch = null;
    final adRound = _adRound;
    final accountEpoch = widget.controller.accountStateEpoch;
    final recordStore = _store;
    final when = DateTime.now().toUtc().toIso8601String();
    final generatorVersion = _session.generatorVersionId;
    if (_isCelestialPracticeGenerator(generatorVersion)) {
      // Celestial Practice is a supported badge epoch when the canonical pair matches.
      // Persist into the round's pinned account store, never the active account
      // selected after an asynchronous logout or login.
      final record = PracticeRecord(
        sessionId: 'practice-$seed-$when',
        difficulty: celestialPracticeDisplayDifficulty(profile).wire,
        rulesVersion: switch (generatorVersion) {
          kFinalPatternCelestialPracticeGenerator =>
            kFinalPatternCelestialPracticeRules,
          kSharedPatternCelestialPracticeGenerator =>
            kSharedPatternCelestialPracticeRules,
          _ => kCelestialPracticeRules,
        },
        generatorVersion: generatorVersion,
        seed: seed,
        score: state.score,
        terminalReason: state.terminalReason?.wire ?? 'ended',
        completedAt: when,
        moveCount: state.turnsUsed,
      );
      final appended = await recordStore.append(record);
      if (appended) {
        _recordPracticeAdCompletion(recordStore, record.sessionId, adRound);
      }
      _recordPracticeBadgeCompletion(record, expectedEpoch: accountEpoch);
      final best = await recordStore.bestScore(
        record.difficulty,
        rulesVersion: record.rulesVersion,
        generatorVersion: record.generatorVersion,
      );
      if (!mounted ||
          adRound != _adRound ||
          accountEpoch != widget.controller.accountStateEpoch ||
          accountEpoch != _roundAccountEpoch ||
          !identical(_finished, state)) {
        return;
      }
      final celestial = _celestialFeedback;
      if (celestial != null) {
        celestial.handleGameEnded(
          identity: 'celestial-flow-candidate-$seed-$adRound',
        );
      } else {
        GameSfxScope.maybeOf(context)?.play(GameSfxEvent.roundEnd);
        widget.controller.haptics.completed();
      }
      setState(() => _deviceBest = best);
      return;
    }
    final priorBest = await recordStore.bestScore(
      profile.wire,
      rulesVersion: state.rulesVersion.id,
      generatorVersion: generatorVersion,
    );
    final record = PracticeRecord(
      sessionId: 'practice-$seed-$when',
      difficulty: profile.wire,
      rulesVersion: state.rulesVersion.id,
      generatorVersion: generatorVersion,
      seed: seed,
      score: state.score,
      terminalReason: state.terminalReason?.wire ?? 'ended',
      completedAt: when,
      moveCount: state.turnsUsed,
    );
    final appended = await recordStore.append(record);
    if (appended) {
      _recordPracticeAdCompletion(recordStore, record.sessionId, adRound);
    }
    final improved = priorBest == null || state.score > priorBest;
    unawaited(
      widget.controller.personalRecords.notifyLocalPracticeBest(
        record: record,
        improved: improved,
      ),
    );
    _recordPracticeBadgeCompletion(record, expectedEpoch: accountEpoch);
    final best = await recordStore.bestScore(
      profile.wire,
      rulesVersion: state.rulesVersion.id,
      generatorVersion: generatorVersion,
    );
    if (!mounted) return;
    final celestial = _celestialFeedback;
    if (celestial != null) {
      celestial.handleGameEnded(
        identity: 'practice-finale-${record.sessionId}',
      );
    } else {
      GameSfxScope.maybeOf(context)?.play(GameSfxEvent.roundEnd);
      widget.controller.haptics.completed();
    }
    setState(() {
      _deviceBest = best;
      if (adRound == _adRound &&
          accountEpoch == widget.controller.accountStateEpoch &&
          accountEpoch == _roundAccountEpoch &&
          identical(_finished, state)) {
        _shareData = RecordShareData.fromCompletedPractice(
          state: state,
          difficulty: profile,
          previousBestKnown: appended,
          previousBest: priorBest,
        );
        _shareAccountEpoch = accountEpoch;
      }
    });
  }

  void _recordPracticeAdCompletion(
    PracticeStore recordStore,
    String sessionId,
    int adRound,
  ) {
    final manager = widget.controller.ads;
    if (manager == null) return;
    _adCompletionRound = adRound;
    _adCompletionWrite = () async {
      final boundary = await manager.recordCompletion(
        'practice',
        '${recordStore.scope.storageKey}:$sessionId',
      );
      if (mounted && adRound == _adRound && boundary != null) {
        _adCompletionBoundary = boundary;
      }
    }();
  }

  void _openDifficultyPicker() {
    _adRound++;
    _adCompletionBoundary = null;
    _adCompletionWrite = null;
    _resultHold?.cancel();
    _celestialFeedback?.cancelActive();
    _session.returnToMenu();
    setState(() {
      _profile = null;
      _seed = null;
      _review = false;
      _revealResults = false;
      _awaitingReveal = false;
      // Keep _recorded / _deviceBest / last finished snapshot identity-safe;
      // menu phase prevents stale ended boards from reopening results.
      _finished = null;
    });
  }

  Future<void> _changeDifficulty() async {
    final state = _session.view.canonicalState;
    final inProgress =
        state != null &&
        state.turnsUsed > 0 &&
        state.status != GameStatus.ended;
    if (inProgress) {
      final copy = TournamentCopy.of(context);
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(copy.leaveTitle),
          content: Text(copy.leaveBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(copy.stay),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(copy.changeDifficulty),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    _openDifficultyPicker();
  }

  Future<void> _leave() async {
    final state = _session.view.canonicalState;
    final inProgress =
        state != null &&
        state.turnsUsed > 0 &&
        state.status != GameStatus.ended &&
        !_revealResults;
    if (inProgress) {
      final copy = TournamentCopy.of(context);
      final leave = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(copy.leaveTitle),
          content: Text(copy.leaveBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(copy.stay),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(copy.leave),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
      Navigator.pop(context);
      return;
    }
    if (_replayed && _finished != null) {
      setState(() {
        _review = true;
        _replayed = false;
        _revealResults = true;
      });
      return;
    }
    _openDifficultyPicker();
  }

  Future<void> _continueResult(FutureOr<void> Function() action) async {
    final manager = widget.controller.ads;
    final round = _adRound;
    bool current() =>
        mounted &&
        _adRound == round &&
        _revealResults &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    if (manager == null) {
      if (current()) await action();
      return;
    }
    // Wait only for the local completion ledger write. Never wait for an
    // interstitial load; a missing ad must fail open immediately.
    final pending = _adCompletionWrite;
    if (pending != null && _adCompletionRound == round) {
      try {
        await pending;
      } catch (_) {}
    }
    if (!current()) return;
    await manager.continueAfterResult(
      boundary: _review ? null : _adCompletionBoundary,
      stillCurrent: current,
      action: action,
    );
  }

  VoidCallback? _shareResult(TournamentCopy copy) {
    final data = _shareData;
    final epoch = _shareAccountEpoch;
    final controller = widget.controller;
    if (data == null ||
        epoch == null ||
        epoch != controller.accountStateEpoch ||
        data.score != _finished?.score) {
      return null;
    }
    return () => openSharePreview(
      context,
      controller: controller,
      expectedEpoch: epoch,
      copy: copy,
      record: data,
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final view = _session.view;
    final state = view.canonicalState;

    if (_review && _finished != null && _profile != null) {
      return PracticeResultView(
        copy: copy,
        state: _finished!,
        profile: _profile!,
        celestialFlow: _isCelestialPracticeGenerator(view.generatorVersionId),
        onReplay: () => _start(_profile!, seed: _seed, replay: true),
        onNew: () => _start(_profile!),
        onDifficulty: _openDifficultyPicker,
        onHome: () => Navigator.pop(context),
        deviceBest: _deviceBest,
        onShare: _shareResult(copy),
      );
    }

    final showResults =
        _revealResults &&
        _profile != null &&
        (_finished != null ||
            (state != null && state.status == GameStatus.ended));
    if (showResults) {
      final resultState = _finished ?? state!;
      return PracticeResultView(
        copy: copy,
        state: resultState,
        profile: _profile!,
        celestialFlow: _isCelestialPracticeGenerator(view.generatorVersionId),
        onReplay: () => unawaited(
          _continueResult(() => _start(_profile!, seed: _seed, replay: true)),
        ),
        onNew: () => unawaited(_continueResult(() => _start(_profile!))),
        onDifficulty: () => unawaited(_continueResult(_openDifficultyPicker)),
        onHome: () => unawaited(_continueResult(() => Navigator.pop(context))),
        deviceBest: _deviceBest,
        onShare: _shareResult(copy),
      );
    }

    if (_profile == null || view.phase == GameScreenPhase.menu) {
      return PracticeDifficultyPicker(
        copy: copy,
        celestialFlow: !_historicalPracticeTestOnly,
        onPick: _start,
        onClose: () => Navigator.pop(context),
      );
    }

    // Playing + resolving (including the terminal move) stay on the board.
    return ListenableBuilder(
      listenable: Listenable.merge([
        _session,
        widget.controller,
        PublicProfileCache.instance,
      ]),
      builder: (context, _) => _PracticePlay(
        copy: copy,
        session: _session,
        haptics: widget.controller.haptics,
        celestialFeedback: _celestialFeedback,
        frameTier: _practiceFrameTier(),
        hideLeagueFrame: _hidePracticeLeagueFrame(),
        boardKey: _boardKey,
        scoreKey: _scoreKey,
        onLeave: _leave,
        onChangeDifficulty: _changeDifficulty,
      ),
    );
  }
}

// Historical regression fixtures only; no release feature switch.
bool get _historicalPracticeTestOnly {
  var enabled = false;
  assert(() {
    enabled = PracticeComboFriendlyConfig.debugOverride == false ||
        PracticeDynamicFunConfig.debugOverride == false;
    return true;
  }());
  return enabled;
}

bool _isCelestialPracticeGenerator(String version) =>
    version == kCelestialPracticeGenerator ||
    version == kSharedPatternCelestialPracticeGenerator ||
    version == kFinalPatternCelestialPracticeGenerator;

String _practiceDifficultyLabel(
  TournamentCopy copy,
  DifficultyProfile difficulty,
) => switch (difficulty) {
  DifficultyProfile.easy => copy.easy,
  DifficultyProfile.medium => copy.medium,
  DifficultyProfile.hard => copy.hard,
};

String _practiceDifficultyBudget(
  TournamentCopy copy,
  DifficultyProfile difficulty,
  bool celestial,
) {
  final profile = celestial
      ? celestialPracticeBoardProfile(difficulty)
      : difficulty;
  return copy.budgetLine(
    profile.boardSize,
    celestial ? celestialPracticeMoveLimit(profile) : profile.moveLimit,
  );
}

final class PracticeDifficultyPicker extends StatelessWidget {
  const PracticeDifficultyPicker({
    super.key,
    this.celestialFlow = false,
    required this.copy,
    required this.onPick,
    required this.onClose,
  });

  final TournamentCopy copy;
  final void Function(DifficultyProfile profile) onPick;
  final VoidCallback onClose;
  final bool celestialFlow;

  @override
  Widget build(BuildContext context) {
    final celestial = celestialFlow;
    final children = <Widget>[
      SizedBox(
        height: 52,
        child: Row(
          children: [
            IconButton(
              key: const Key('nav-back'),
              tooltip: copy.back,
              onPressed: onClose,
              icon: const Icon(Icons.arrow_back),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                copy.practiceTitle,
                key: const Key('practice-title'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 8),
      Text(copy.practiceBlurb),
      const SizedBox(height: 18),
      Text(
        copy.chooseDifficulty,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 12),
      for (final difficulty in DifficultyProfile.values)
        _DifficultyButton(
          keyName: 'practice-${difficulty.wire}',
          label: _practiceDifficultyLabel(copy, difficulty),
          detail: _practiceDifficultyBudget(copy, difficulty, celestial),
          onPressed: () => onPick(
            celestial ? celestialPracticeBoardProfile(difficulty) : difficulty,
          ),
        ),
    ];
    final ads = PzdAdScope.of(context);
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: ads == null
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  children: children,
                )
              : CustomScrollView(
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      sliver: SliverList.list(children: children),
                    ),
                    SliverLayoutBuilder(
                      builder: (context, constraints) {
                        final remaining =
                            constraints.viewportMainAxisExtent -
                            constraints.precedingScrollExtent;
                        if (remaining < 274 ||
                            constraints.crossAxisExtent < 340) {
                          return const SliverToBoxAdapter(
                            child: SizedBox.shrink(),
                          );
                        }
                        return SliverToBoxAdapter(
                          child: SizedBox(
                            height: remaining,
                            child: const Center(
                              child: PzdAdSlot(
                                key: Key('practice-mrec'),
                                placement: PzdAdPlacement.practiceSelection,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

final class _DifficultyButton extends StatelessWidget {
  const _DifficultyButton({
    required this.keyName,
    required this.label,
    required this.detail,
    required this.onPressed,
  });

  final String keyName;
  final String label;
  final String detail;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FilledButton(
        key: Key(keyName),
        onPressed: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
              Text(detail),
            ],
          ),
        ),
      ),
    );
  }
}

final class _PracticePlay extends StatelessWidget {
  const _PracticePlay({
    required this.copy,
    required this.session,
    required this.haptics,
    required this.onLeave,
    required this.onChangeDifficulty,
    required this.frameTier,
    this.hideLeagueFrame = false,
    this.celestialFeedback,
    required this.boardKey,
    required this.scoreKey,
  });

  final TournamentCopy copy;
  final GameSession session;
  final TournamentHaptics haptics;
  final Gameplay2PracticeFeedbackController? celestialFeedback;
  final GlobalKey boardKey;
  final GlobalKey scoreKey;
  final Future<void> Function() onLeave;
  final Future<void> Function() onChangeDifficulty;
  final ProfileFrameTier frameTier;
  final bool hideLeagueFrame;

  @override
  Widget build(BuildContext context) {
    final view = session.view;
    final state = view.canonicalState!;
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
                        IconButton(
                          key: const Key('nav-back'),
                          tooltip: copy.back,
                          onPressed: () => onLeave(),
                          icon: const Icon(Icons.arrow_back),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            copy.practiceTitle,
                            key: const Key('practice-title'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        HudScoreReadout(
                          key: scoreKey,
                          feedback: celestialFeedback,
                          score: liveHudScore(
                            seriesScore: null,
                            canonical: view.score,
                            presented: view.presentationScore,
                          ),
                          pulse: view.scorePulse,
                          textKey: const Key('practice-score'),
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
                          '${copy.budgetLine(state.boardSize, state.moveLimit)} · ${copy.movesLeft(session.view.movesRemaining)}',
                          key: const Key('practice-budget'),
                        ),
                      ),
                      SizedBox(
                        height: 36,
                        child: TextButton(
                          key: const Key('practice-change'),
                          onPressed: view.isResolving
                              ? null
                              : () => onChangeDifficulty(),
                          child: Text(copy.changeDifficulty),
                        ),
                      ),
                      Expanded(
                        child: CelestialPlayBoard(
                          session: session,
                          tier: frameTier,
                          hideLeagueFrame: hideLeagueFrame,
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
                            selectedIndex: session.view.selectedOfferIndex,
                            enabled: session.view.acceptsInput,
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
                              // Placement WAV stays on an accepted board place.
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

final class PracticeResultView extends StatelessWidget {
  const PracticeResultView({
    super.key,
    required this.copy,
    required this.state,
    required this.profile,
    required this.onReplay,
    required this.onNew,
    required this.onDifficulty,
    required this.onHome,
    this.deviceBest,
    this.onShare,
    this.celestialFlow = false,
  });

  final TournamentCopy copy;
  final GameState state;
  final DifficultyProfile profile;
  final VoidCallback onReplay;
  final VoidCallback onNew;
  final VoidCallback onDifficulty;
  final VoidCallback onHome;
  final int? deviceBest;
  final VoidCallback? onShare;
  final bool celestialFlow;

  @override
  Widget build(BuildContext context) {
    final difficulty = celestialFlow
        ? celestialPracticeDisplayDifficulty(profile)
        : profile;
    final tone = GameTokens.difficultyAccent(difficulty);
    final best = deviceBest;
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            children: [
              Text(
                copy.practiceDone,
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              Text(
                '${_practiceDifficultyLabel(copy, difficulty)} · ${copy.budgetLine(state.boardSize, state.moveLimit)}',
                style: TextStyle(color: tone, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Text(
                copy.groupedScore(state.score),
                key: const Key('practice-result-score'),
                style: const TextStyle(
                  fontSize: 64,
                  fontWeight: FontWeight.w800,
                  color: GameTokens.scoreGlow,
                  height: 1,
                ),
              ),
              const SizedBox(height: 8),
              Text(copy.finishReason(state.terminalReason?.wire)),
              if (best != null) ...[
                const SizedBox(height: 8),
                Text(
                  state.score >= best
                      ? copy.personalBest
                      : '${copy.bestOnDevice} ${copy.groupedScore(best)}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
              const SizedBox(height: 8),
              Text(
                copy.practiceLocal,
                style: const TextStyle(color: GameTokens.textSecondary),
              ),
              const SizedBox(height: 22),
              FilledButton(
                key: const Key('practice-new'),
                onPressed: onNew,
                child: Text(copy.newPuzzle),
              ),
              const SizedBox(height: 10),
              OutlinedButton(
                key: const Key('practice-replay'),
                onPressed: onReplay,
                child: Text(copy.samePuzzle),
              ),
              if (onShare != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('practice-challenge-share'),
                  onPressed: onShare,
                  icon: const Icon(Icons.share),
                  label: Text(copy.pick('Take the challenge', 'Meydan Oku')),
                ),
              ],
              const SizedBox(height: 4),
              TextButton(
                key: const Key('practice-change-difficulty'),
                onPressed: onDifficulty,
                child: Text(copy.changeDifficulty),
              ),
              TextButton(
                key: const Key('practice-home'),
                onPressed: onHome,
                child: Text(copy.homeAction),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
