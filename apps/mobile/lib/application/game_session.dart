import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/application/challenge_factory.dart';
import 'package:puzzle_duel_mobile/application/game_constants.dart';
import 'package:puzzle_duel_mobile/presentation/debug/interaction_perf.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

enum GameScreenPhase {
  /// Difficulty picker / home.
  menu,

  /// Active round; accepting selection and taps when not resolving.
  playing,

  /// Engine returned MoveApplied; presentation animating toward finalState.
  resolving,

  /// Round finished (status ended) and settled.
  ended,
}

enum MoveFeedbackKind { none, rejected, unsafe }

/// Immutable view published to presentation.
final class GameSessionView {
  const GameSessionView({
    required this.phase,
    required this.generation,
    required this.activeResolutionId,
    required this.supportedProfiles,
    this.profile,
    this.seed,
    this.canonicalState,
    this.selectedOfferIndex,
    this.activeScript,
    this.feedbackKind = MoveFeedbackKind.none,
    this.feedbackCode,
    this.generationFailure,
    this.generatorVersionId = 'gen-001.v1',
    this.balanceLabel,
    this.celestialQueue,
    this.pendingRankedPlacement,
    this.presentationScore = 0,
    this.scorePulse = 0,
    this.scoreEpoch = 0,
    this.scoreFlights = const [],
    this.presentationMoveLimit,
    this.bonusMovePulse = 0,
    this.bonusMoveDelta = 0,
    this.bonusMoveTotal = 0,
  });

  final GameScreenPhase phase;
  final int generation;

  /// Active per-move resolution token, or 0 when not resolving.
  final int activeResolutionId;

  final List<DifficultyProfile> supportedProfiles;
  final DifficultyProfile? profile;
  final int? seed;
  final GameState? canonicalState;
  final int? selectedOfferIndex;
  final AnimationScript? activeScript;
  final MoveFeedbackKind feedbackKind;
  final String? feedbackCode;
  final ChallengeGenerationError? generationFailure;
  final String generatorVersionId;
  final String? balanceLabel;
  final List<List<Piece?>>? celestialQueue;
  final PendingRankedPlacement? pendingRankedPlacement;

  /// Animated total. Canonical [score] stays authoritative for results.
  final int presentationScore;
  final int scorePulse;
  final int scoreEpoch;
  final List<ScoreFlightLaunch> scoreFlights;
  final int? presentationMoveLimit;
  final int bonusMovePulse;
  final int bonusMoveDelta;
  final int bonusMoveTotal;

  int get presentationMovesRemaining {
    final state = canonicalState;
    if (state == null) return 0;
    final limit = presentationMoveLimit ?? state.moveLimit;
    return (limit - state.turnsUsed).clamp(0, limit);
  }

  bool get isResolving => phase == GameScreenPhase.resolving;
  bool get acceptsInput =>
      phase == GameScreenPhase.playing && canonicalState != null;

  int get score => canonicalState?.score ?? 0;
  int get movesRemaining {
    final state = canonicalState;
    if (state == null) return 0;
    return (state.moveLimit - state.turnsUsed).clamp(0, state.moveLimit);
  }

  bool get isEnded =>
      phase == GameScreenPhase.ended ||
      canonicalState?.status == GameStatus.ended;
}

/// In-memory playable session. Engine is the only gameplay authority.
final class GameSession extends ChangeNotifier {
  GameSession({ChallengeFactory? factory})
    : _factory = factory ?? const ChallengeFactory();

  final ChallengeFactory _factory;

  int _generation = 0;
  int _resolutionSeq = 0;
  int _activeResolutionId = 0;
  GameScreenPhase _phase = GameScreenPhase.menu;
  DifficultyProfile? _profile;
  int? _seed;
  GameState? _canonical;
  int? _selectedOffer;
  AnimationScript? _script;
  MoveFeedbackKind _feedbackKind = MoveFeedbackKind.none;
  String? _feedbackCode;
  ChallengeGenerationError? _generationFailure;
  String _generatorVersionId = GeneratorVersion.gen001V1.id;
  String? _balanceLabel;
  PracticeAdaptiveVariant? _adaptiveVariant;
  PracticeDynamicFunSupply? _dynamicFunSupply;
  CelestialPracticeState? _celestialPractice;
  CelestialRankedPublicBoard? _rankedCelestialBoard;
  WomboCelestialState? _womboCelestial;
  WomboPlayState? _womboPlay;
  final List<Move> _womboMoves = [];

  bool get isWombo => _womboPlay != null;
  WomboPlayState? get womboPlay => _womboPlay;
  List<Move> get womboMoves => List<Move>.unmodifiable(_womboMoves);

  /// True while this session is bound to a ranked/tournament celestial board.
  bool get isRankedCelestial => _rankedCelestialBoard != null;
  int _visibleFlowSteps = 0;
  int? _tutorialOfferIndex;
  Coordinate? _tutorialTap;
  PendingRankedPlacement? _pendingRankedPlacement;
  int _flightHosts = 0;
  int _scoreEpoch = 0;
  int _scorePulse = 0;
  int _presentationScore = 0;
  bool _presentationOpen = false;
  List<ScoreFlightLaunch> _plannedFlights = const [];
  List<ScoreFlightLaunch> _scoreFlights = const [];
  final Set<String> _releasedFlightIds = {};
  int _receivedFlights = 0;
  int? _presentationMoveLimit;
  int _bonusMovePulse = 0;
  int _bonusMoveDelta = 0;
  int _bonusMoveTotal = 0;
  final Map<int, int> _bonusByWave = {};

  /// Optional hook for tests: count of applyMove invocations.
  @visibleForTesting
  int applyMoveCallCount = 0;

  /// Injectable applyMove for tests.
  @visibleForTesting
  MoveResult Function(GameState state, Move move)? applyMoveOverride;

  /// When set, a tap is sent to the server instead of the local engine.
  /// The callback must adopt the returned authoritative state. A different
  /// tap is ignored while a command outcome is still unknown.
  Future<void> Function(int offerIndex, Coordinate tap)? onAuthoritativeTap;

  /// Staging prediction pipeline (PZD-57). When true with [onPredictedMove],
  /// a valid tap predicts + arms [AnimationScript] immediately, then notifies
  /// the controller to enqueue HTTP. Practice never enables this.
  bool predictionEnabled = false;

  /// Current unconfirmed command depth (including in-flight).
  int Function()? predictionQueueDepth;

  /// Max unconfirmed commands; defaults to 3 when unset.
  int Function()? predictionQueueCapacity;

  /// Called after a successful local prediction arms presentation.
  Future<void> Function({
    required int offerIndex,
    required Coordinate tap,
    required GameState preState,
    required MoveApplied applied,
    required String? moveTraceId,
    required Stopwatch? moveClock,
  })?
  onPredictedMove;

  /// Privacy-safe prediction latency phases (controller wires `_movePhase`).
  void Function(
    String phase, {
    required String? traceId,
    required Stopwatch? clock,
  })?
  onPredictionPhase;

  /// Active prediction trace for animation first-frame / finish correlation.
  String? predictionTraceId;
  Stopwatch? predictionClock;

  bool _authoritativeBusy = false;
  bool authoritativeOutcomeUnknown = false;

  /// Active round generator identity (`gen-001.v1` or Practice combo variant).
  String get generatorVersionId => _generatorVersionId;

  /// Practice balance label when using combo-friendly generation; otherwise null.
  String? get balanceLabel => _balanceLabel;

  /// Adaptive replenishment variant when the round uses adaptive supply.
  PracticeAdaptiveVariant? get adaptiveVariant => _adaptiveVariant;

  /// Dynamic Fun supply inventory when the round uses candidate E.
  PracticeDynamicFunSupply? get dynamicFunSupply => _dynamicFunSupply;

  bool get _usesAdaptiveSupply =>
      _generatorVersionId == kPracticeAdaptiveGeneratorV1 ||
      _generatorVersionId == kPracticeAdaptiveDenseGeneratorV1;

  bool get _usesDynamicFunSupply =>
      _generatorVersionId == kPracticeDynamicFunGeneratorV1;

  MoveResult Function(GameState state, Move move) get _effectiveApplyMove {
    if (applyMoveOverride != null) return applyMoveOverride!;
    if (_usesDynamicFunSupply) {
      return (state, move) {
        final supply = _dynamicFunSupply;
        if (supply == null) return applyMove(state, move);
        final outcome = applyPracticeDynamicFunMove(
          state,
          move,
          supply: supply,
        );
        if (outcome.result is MoveApplied) {
          _dynamicFunSupply = outcome.supply;
        }
        return outcome.result;
      };
    }
    if (_usesAdaptiveSupply) {
      final seed = _seed ?? 0;
      final variant = _adaptiveVariant ?? PracticeAdaptiveVariant.standard;
      return (state, move) => applyPracticeAdaptiveMove(
        state,
        move,
        sessionSeed: seed,
        variant: variant,
      );
    }
    return applyMove;
  }

  GameSessionView get view => GameSessionView(
    phase: _phase,
    generation: _generation,
    activeResolutionId: _activeResolutionId,
    supportedProfiles: DifficultyProfile.values,
    profile: _profile,
    seed: _seed,
    canonicalState: _canonical,
    selectedOfferIndex: _selectedOffer,
    activeScript: _script,
    feedbackKind: _feedbackKind,
    feedbackCode: _feedbackCode,
    generationFailure: _generationFailure,
    generatorVersionId: _generatorVersionId,
    balanceLabel: _balanceLabel,
    celestialQueue: _visibleCelestialQueue,
    pendingRankedPlacement:
        _phase == GameScreenPhase.resolving && _script == null
        ? _pendingRankedPlacement
        : null,
    presentationScore: _presentationOpen
        ? _presentationScore
        : (_canonical?.score ?? 0),
    scorePulse: _scorePulse,
    scoreEpoch: _scoreEpoch,
    scoreFlights: _scoreFlights,
    presentationMoveLimit: _presentationOpen ? _presentationMoveLimit : null,
    bonusMovePulse: _bonusMovePulse,
    bonusMoveDelta: _bonusMoveDelta,
    bonusMoveTotal: _bonusMoveTotal,
  );

  /// The play HUD mounts one flight layer. Without it, score stays canonical.
  void attachScoreFlightHost() {
    _flightHosts += 1;
  }

  void detachScoreFlightHost() {
    if (_flightHosts == 0) return;
    _flightHosts -= 1;
    if (_flightHosts == 0 && _presentationOpen) {
      _closeScorePresentation();
      notifyListeners();
    }
  }

  /// Background, skip, disposal and the next move catch the HUD up exactly once.
  void reconcileScorePresentation() {
    if (!_presentationOpen && _scoreFlights.isEmpty) return;
    _closeScorePresentation();
    notifyListeners();
  }

  void Function(int wave) get releaseScoreWave => _releaseScoreWave;

  void releaseAllScoreFlights({required bool reducedMotion}) {
    if (!_presentationOpen) return;
    final fresh = <ScoreFlightLaunch>[];
    var delay = 0;
    for (final launch in _plannedFlights) {
      if (!_releasedFlightIds.add(launch.id)) continue;
      fresh.add(
        reducedMotion
            ? ScoreFlightLaunch(
                id: launch.id,
                epoch: launch.epoch,
                points: launch.points,
                multiplier: launch.multiplier,
                cells: launch.cells,
                boardSize: launch.boardSize,
                spawnDelayMs: delay,
              )
            : launch,
      );
      if (reducedMotion) delay += CelestialMotion.reducedScoreStaggerMs;
    }
    if (fresh.isEmpty) return;
    _scoreFlights = List<ScoreFlightLaunch>.unmodifiable([
      ..._scoreFlights,
      ...fresh,
    ]);
    notifyListeners();
  }

  void creditScoreFlight(String id, int epoch) {
    if (epoch != _scoreEpoch || !_presentationOpen) return;
    ScoreFlightLaunch? launch;
    for (final item in _plannedFlights) {
      if (item.id == id) {
        launch = item;
        break;
      }
    }
    if (launch == null || !_releasedFlightIds.contains(id)) return;
    if (!_creditedFlightIds.add(id)) return;
    _presentationScore += launch.points;
    _scorePulse += 1;
    _receivedFlights += 1;
    final wave = launch.multiplier;
    if (_plannedFlights.every((item) =>
        item.multiplier != wave || _creditedFlightIds.contains(item.id))) {
      final bonus = _bonusByWave.remove(wave) ?? 0;
      if (bonus > 0 && _presentationMoveLimit != null) {
        _presentationMoveLimit = _presentationMoveLimit! + bonus;
        _bonusMoveDelta = bonus;
        _bonusMoveTotal += bonus;
        _bonusMovePulse += 1;
      }
    }
    if (_receivedFlights >= _plannedFlights.length) {
      _presentationScore = _canonical?.score ?? _presentationScore;
      _presentationOpen = false;
    }
    notifyListeners();
  }

  final Set<String> _creditedFlightIds = {};

  void _releaseScoreWave(int wave) {
    if (!_presentationOpen) return;
    final fresh = <ScoreFlightLaunch>[
      for (final launch in _plannedFlights)
        if (launch.multiplier == wave && _releasedFlightIds.add(launch.id))
          launch,
    ];
    if (fresh.isEmpty) return;
    _scoreFlights = List<ScoreFlightLaunch>.unmodifiable([
      ..._scoreFlights,
      ...fresh,
    ]);
    notifyListeners();
  }

  void _closeScorePresentation() {
    _scoreEpoch += 1;
    _presentationOpen = false;
    _plannedFlights = const [];
    _scoreFlights = const [];
    _releasedFlightIds.clear();
    _creditedFlightIds.clear();
    _receivedFlights = 0;
    _presentationMoveLimit = null;
    _bonusByWave.clear();
    _bonusMoveDelta = 0;
    _bonusMoveTotal = 0;
  }

  void _armScorePresentation(AnimationScript script) {
    _closeScorePresentation();
    if (_flightHosts == 0 || script.applied.scoreDelta <= 0) return;
    _plannedFlights = [
      for (final launch in buildScoreFlights(script: script))
        launch.copyWithEpoch(_scoreEpoch),
    ];
    if (_plannedFlights.isEmpty) return;
    final plannedPoints = _plannedFlights.fold<int>(
      0,
      (sum, launch) => sum + launch.points,
    );
    if (plannedPoints != script.applied.scoreDelta) return;
    _presentationScore = script.preState.score;
    final wombo = script.womboMove;
    if (wombo != null && wombo.bonusMovesAwarded > 0) {
      final config = wombo.play.board.config;
      var granted = 0;
      for (final wave in script.waves) {
        final total = WomboPlayableCandidate.bonusMovesForWaves(wave.wave, config);
        final delta = total - granted;
        if (delta > 0) _bonusByWave[wave.wave] = delta;
        granted = total;
      }
      // Never let the UI invent or lose a canonical bonus.
      if (granted == wombo.bonusMovesAwarded &&
          _bonusByWave.keys.every((wave) =>
              _plannedFlights.any((flight) => flight.multiplier == wave))) {
        _presentationMoveLimit = script.preState.moveLimit;
      } else {
        _bonusByWave.clear();
      }
    }
    _presentationOpen = true;
  }

  List<List<Piece?>>? get _visibleCelestialQueue {
    final flow = _script?.celestialFlow;
    if (flow != null) {
      if (_visibleFlowSteps == 0) return _script?.preFlowQueue;
      return List<List<Piece?>>.unmodifiable([
        for (final row in flow.flowSteps[_visibleFlowSteps - 1].after.queue)
          List<Piece?>.unmodifiable(row.map((cell) => cell.piece)),
      ]);
    }
    return _womboCelestial?.queue ??
        _rankedCelestialBoard?.preview ?? _celestialPractice?.queue;
  }

  /// Presentation-only queue progress; the full engine state is already committed.
  void showCelestialFlowProgress({
    required int generation,
    required int resolutionId,
    required int completed,
  }) {
    final script = _script;
    final flow = script?.celestialFlow;
    if (script == null ||
        flow == null ||
        generation != _generation ||
        resolutionId != _activeResolutionId ||
        _phase != GameScreenPhase.resolving ||
        completed <= _visibleFlowSteps ||
        completed > flow.flowSteps.length) {
      return;
    }
    _visibleFlowSteps = completed;
    notifyListeners();
  }

  void returnToMenu() {
    _clearWomboPresentation();
    _invalidateResolutions();
    _generation += 1;
    _phase = GameScreenPhase.menu;
    _profile = null;
    _seed = null;
    _canonical = null;
    _selectedOffer = null;
    _clearFeedback();
    _generationFailure = null;
    _generatorVersionId = GeneratorVersion.gen001V1.id;
    _balanceLabel = null;
    _adaptiveVariant = null;
    _dynamicFunSupply = null;
    _celestialPractice = null;
    _rankedCelestialBoard = null;
    notifyListeners();
  }

  /// Drop account-owned ranked board and active animation without touching Practice.
  void clearRankedCelestialPresentation() {
    if (_rankedCelestialBoard != null) {
      returnToMenu();
    }
  }

  /// Shows a server-owned board. This does not apply a local move.
  void showAuthoritative(
    GameState state, {
    CelestialRankedPublicBoard? celestial,
  }) {
    _clearWomboPresentation();
    if (celestial != null && state != celestial.board) {
      throw ArgumentError('ranked public board mismatch');
    }
    _invalidateResolutions();
    _celestialPractice = null;
    _rankedCelestialBoard = celestial;
    _authoritativeBusy = false;
    _generation += 1;
    _canonical = state;
    _selectedOffer = null;
    _clearFeedback();
    _generationFailure = null;
    _phase = state.status == GameStatus.ended
        ? GameScreenPhase.ended
        : GameScreenPhase.playing;
    notifyListeners();
  }

  /// Authoritative ranked Celestial presentation. Never calls local move/RNG.
  /// The caller must fence account/series/revision and transport receipt.
  MoveApplied? applyRankedCelestialPresentation(
    CelestialRankedPresentation presentation,
  ) {
    final pre = _rankedCelestialBoard;
    if (pre == null ||
        pre.stateHash != presentation.beforeHash ||
        _canonical != pre.board ||
        pre.planDigest != presentation.snapshot.planDigest) {
      return null;
    }
    final result = presentation.applied;
    final placedPiece = presentation.placedPiece;
    final pending = _pendingRankedPlacement;
    _pendingRankedPlacement = null;
    final matchingPending =
        pending != null &&
            pending.generation == _generation &&
            pending.beforeHash == pre.stateHash &&
            pending.landing == result.landing &&
            pending.piece == placedPiece
        ? pending
        : null;
    _authoritativeBusy = false;
    authoritativeOutcomeUnknown = false;
    _selectedOffer = null;
    _clearFeedback();
    _generationFailure = null;
    _resolutionSeq += 1;
    _activeResolutionId = _resolutionSeq;
    _visibleFlowSteps = 0;
    _canonical = presentation.snapshot.board;
    _rankedCelestialBoard = presentation.snapshot;
    _script = AnimationScript(
      generation: _generation,
      resolutionId: _activeResolutionId,
      preState: pre.board,
      applied: result,
      placedPiece: placedPiece,
      celestialFlow: presentation,
      preFlowQueue: pre.preview,
      pendingRankedPlacement: matchingPending,
    );
    _armScorePresentation(_script!);
    _phase = GameScreenPhase.resolving;
    notifyListeners();
    return result;
  }

  void markAuthoritativeUnknown() {
    _authoritativeBusy = false;
    authoritativeOutcomeUnknown = true;
    if (_canonical != null) {
      _phase = GameScreenPhase.playing;
    }
    _feedbackKind = MoveFeedbackKind.rejected;
    _feedbackCode = 'outcome_unknown';
    notifyListeners();
  }

  void clearAuthoritativeUnknown() {
    authoritativeOutcomeUnknown = false;
    _clearFeedback();
    notifyListeners();
  }

  /// Records a server rejection without applying a local move or score.
  void showServerRejection(String code) {
    _authoritativeBusy = false;
    authoritativeOutcomeUnknown = false;
    _invalidateResolutions();
    _feedbackKind = MoveFeedbackKind.rejected;
    _feedbackCode = code;
    if (_canonical != null && _canonical!.status != GameStatus.ended) {
      _phase = GameScreenPhase.playing;
    }
    notifyListeners();
  }

  /// Adopts a server-accepted move using the same [AnimationScript] path as
  /// local Practice, only when a local resolve matches [authoritative].
  ///
  /// Ranked scores always come from [authoritative]. On mismatch or local
  /// reject, settles to [authoritative] with no fabricated success animation.
  /// Returns the presentation [MoveApplied] when an animation script was armed.
  MoveApplied? applyAuthoritativeResolution({
    required GameState preState,
    required int offerIndex,
    required Coordinate tap,
    required GameState authoritative,
    MoveResult Function(GameState state, Move move)? resolve,
  }) {
    // Ranked Celestial must use a validated server receipt, never CORE-001
    // resolution with structural placeholder offers.
    if (_rankedCelestialBoard != null || isWombo) return null;
    _authoritativeBusy = false;
    authoritativeOutcomeUnknown = false;
    _selectedOffer = null;
    _clearFeedback();
    _generationFailure = null;

    final placedPiece = preState.offers[offerIndex].pieceOrNull;
    if (placedPiece == null) {
      showAuthoritative(authoritative);
      return null;
    }

    final move = Move(offerIndex: offerIndex, tap: tap);
    applyMoveCallCount += 1;
    final apply = applyMoveOverride ?? resolve ?? applyMove;
    final result = apply(preState, move);
    if (result is! MoveApplied || result.finalState != authoritative) {
      // Do not animate a locally invented path that disagrees with the server.
      showAuthoritative(authoritative);
      return null;
    }

    _resolutionSeq += 1;
    _activeResolutionId = _resolutionSeq;
    // Canonical board is always the server snapshot.
    _canonical = authoritative;
    _script = AnimationScript(
      generation: _generation,
      resolutionId: _activeResolutionId,
      preState: preState,
      applied: result,
      placedPiece: placedPiece,
    );
    _armScorePresentation(_script!);
    _phase = GameScreenPhase.resolving;
    notifyListeners();
    return result;
  }

  /// Starts a new in-memory round from the accepted generator.
  ///
  /// When [practiceComboFriendly] is true, uses Practice-only Phase 1B supply.
  /// Prefer [practiceDynamicFun] (candidate E) when enabled; otherwise adaptive
  /// candidate C/D via [practiceAdaptiveVariant]. The chosen identity is pinned
  /// for the round (records / replay). Tournament must never pass true.
  bool startRound({
    required DifficultyProfile profile,
    int seed = kUatChallengeSeed,
    bool practiceComboFriendly = false,
    bool practiceDynamicFun = false,
    bool practiceCelestialFlow = false,
    PracticeAdaptiveVariant practiceAdaptiveVariant =
        PracticeAdaptiveVariant.standard,
    DynamicFunAblation practiceDynamicFunAblation = DynamicFunAblation.full,
  }) => _startRound(
    profile: profile,
    seed: seed,
    practiceComboFriendly: practiceComboFriendly,
    practiceDynamicFun: practiceDynamicFun,
    practiceCelestialFlow: practiceCelestialFlow,
    practiceAdaptiveVariant: practiceAdaptiveVariant,
    practiceDynamicFunAblation: practiceDynamicFunAblation,
    sharedPattern: false,
  );

  /// New offline Practice rounds always use the common geometry and FIFO.
  /// Historical callers remain pinned to their own generator/replay identity.
  bool startSharedPatternPracticeRound({
    required DifficultyProfile profile,
    required int seed,
  }) {
    if (onAuthoritativeTap != null || predictionEnabled) {
      throw StateError('shared Practice must remain offline');
    }
    return _startRound(
      profile: profile,
      seed: seed,
      practiceComboFriendly: true,
      practiceDynamicFun: true,
      practiceCelestialFlow: true,
      practiceAdaptiveVariant: PracticeAdaptiveVariant.standard,
      practiceDynamicFunAblation: DynamicFunAblation.full,
      sharedPattern: true,
    );
  }

  /// Only entry for new Practice rounds; legacy helpers remain for replay tests.
  bool startFinalPatternPracticeRound({
    required DifficultyProfile profile,
    required int seed,
  }) {
    if (onAuthoritativeTap != null || predictionEnabled) {
      throw StateError('final Practice must remain offline');
    }
    return _startRound(
      profile: profile,
      seed: seed,
      practiceComboFriendly: true,
      practiceDynamicFun: true,
      practiceCelestialFlow: true,
      practiceAdaptiveVariant: PracticeAdaptiveVariant.standard,
      practiceDynamicFunAblation: DynamicFunAblation.full,
      sharedPattern: true,
      finalPattern: true,
    );
  }

  bool _startRound({
    required DifficultyProfile profile,
    required int seed,
    required bool practiceComboFriendly,
    required bool practiceDynamicFun,
    required bool practiceCelestialFlow,
    required PracticeAdaptiveVariant practiceAdaptiveVariant,
    required DynamicFunAblation practiceDynamicFunAblation,
    required bool sharedPattern,
    bool finalPattern = false,
  }) {
    _clearWomboPresentation();
    InteractionPerf.mark('session.startRound.begin');
    _invalidateResolutions();
    _generation += 1;
    _profile = profile;
    _seed = seed;
    _selectedOffer = null;
    _clearFeedback();
    _dynamicFunSupply = null;
    _celestialPractice = null;
    _rankedCelestialBoard = null;
    _adaptiveVariant = null;
    _tutorialOfferIndex = null;
    _tutorialTap = null;

    if (practiceComboFriendly && practiceDynamicFun) {
      final dynamicFun = InteractionPerf.spanSync(
        'session.generatePracticeDynamicFun',
        () {
          if (finalPattern) {
            return _factory.generateFinalPatternPractice(
              profile: profile,
              seed: seed,
            );
          }
          return sharedPattern
              ? _factory.generateSharedPatternPractice(
                  profile: profile,
                  seed: seed,
                )
              : _factory.generatePracticeDynamicFun(
                  profile: profile,
                  seed: seed,
                  ablation: practiceDynamicFunAblation,
                );
        },
      );
      switch (dynamicFun) {
        case final PracticeDynamicFunChallenge challenge:
          final state = challenge.state;
          final supply = challenge.supply;
          final generatorVersion = challenge.generatorVersion;
          final balanceLabel = challenge.balanceLabel;
          _canonical = state;
          _generationFailure = null;
          _generatorVersionId = generatorVersion;
          _balanceLabel = balanceLabel;
          _dynamicFunSupply = supply;
          if (practiceCelestialFlow &&
              onAuthoritativeTap == null &&
              !predictionEnabled) {
            _celestialPractice = finalPattern
                ? startFinalPatternCelestialPractice(challenge)
                : sharedPattern
                ? startSharedPatternCelestialPractice(challenge)
                : startCelestialPractice(challenge);
            _canonical = _celestialPractice!.board;
            _generatorVersionId = finalPattern
                ? kFinalPatternCelestialPracticeGenerator
                : sharedPattern
                ? kSharedPatternCelestialPracticeGenerator
                : kCelestialPracticeGenerator;
            _balanceLabel = _celestialPractice!.rulesId;
          }
          _phase = state.status == GameStatus.ended
              ? GameScreenPhase.ended
              : GameScreenPhase.playing;
          notifyListeners();
          InteractionPerf.mark('session.startRound.ready');
          return true;
        case PracticeDynamicFunGenerationFailure(:final code):
          _canonical = null;
          _generationFailure = code;
          _generatorVersionId = GeneratorVersion.gen001V1.id;
          _balanceLabel = null;
          _dynamicFunSupply = null;
          _celestialPractice = null;
          _phase = GameScreenPhase.menu;
          notifyListeners();
          return false;
      }
    }

    if (practiceComboFriendly) {
      final adaptive = InteractionPerf.spanSync(
        'session.generatePracticeAdaptive',
        () {
          return _factory.generatePracticeAdaptive(
            profile: profile,
            seed: seed,
            variant: practiceAdaptiveVariant,
          );
        },
      );
      switch (adaptive) {
        case PracticeAdaptiveChallenge(
          :final state,
          :final generatorVersion,
          :final balanceLabel,
          :final variant,
        ):
          _canonical = state;
          _generationFailure = null;
          _generatorVersionId = generatorVersion;
          _balanceLabel = balanceLabel;
          _adaptiveVariant = variant;
          _phase = state.status == GameStatus.ended
              ? GameScreenPhase.ended
              : GameScreenPhase.playing;
          notifyListeners();
          InteractionPerf.mark('session.startRound.ready');
          return true;
        case PracticeAdaptiveGenerationFailure(:final code):
          _canonical = null;
          _generationFailure = code;
          _generatorVersionId = GeneratorVersion.gen001V1.id;
          _balanceLabel = null;
          _adaptiveVariant = null;
          _phase = GameScreenPhase.menu;
          notifyListeners();
          return false;
      }
    }

    final result = InteractionPerf.spanSync('session.generateChallenge', () {
      return _factory.generate(profile: profile, seed: seed);
    });
    switch (result) {
      case GeneratedChallenge(:final state, :final generatorVersion):
        _canonical = state;
        _generationFailure = null;
        _generatorVersionId = generatorVersion.id;
        _balanceLabel = null;
        _adaptiveVariant = null;
        _phase = state.status == GameStatus.ended
            ? GameScreenPhase.ended
            : GameScreenPhase.playing;
        notifyListeners();
        InteractionPerf.mark('session.startRound.ready');
        return true;
      case ChallengeGenerationFailure(:final code):
        _canonical = null;
        _generationFailure = code;
        _generatorVersionId = GeneratorVersion.gen001V1.id;
        _balanceLabel = null;
        _adaptiveVariant = null;
        _phase = GameScreenPhase.menu;
        notifyListeners();
        return false;
    }
  }

  /// Pins a deterministic tutorial board onto the existing celestial Practice
  /// envelope. Does not generate a Practice E challenge or write records.
  bool startPinnedTutorialRound({
    required GameState board,
    required int queueSeed,
    required int guidedOfferIndex,
    required Coordinate guidedTap,
  }) {
    _clearWomboPresentation();
    InteractionPerf.mark('session.startPinnedTutorialRound.begin');
    _invalidateResolutions();
    _generation += 1;
    _profile = DifficultyProfile.easy;
    _seed = queueSeed;
    _selectedOffer = null;
    _clearFeedback();
    _dynamicFunSupply = null;
    _celestialPractice = null;
    _rankedCelestialBoard = null;
    _adaptiveVariant = null;
    _tutorialOfferIndex = guidedOfferIndex;
    _tutorialTap = guidedTap;
    try {
      final supply = PracticeDynamicFunSupply(
        sessionSeed: queueSeed,
        cycleIndex: 0,
        remainingPool: buildDynamicFunPermutationPool(
          sessionSeed: queueSeed,
          cycleIndex: 0,
        ),
        recentShapes: const [],
        generatedCount: 0,
      );
      _celestialPractice = startFinalPatternPinnedCelestialPractice(
        board: board,
        supply: supply,
        queueSeed: queueSeed,
      );
      _canonical = _celestialPractice!.board;
      _dynamicFunSupply = supply;
      _generationFailure = null;
      _generatorVersionId = kFinalPatternCelestialPracticeGenerator;
      _balanceLabel = kFinalPatternCelestialPracticeRules;
      _phase = GameScreenPhase.playing;
      notifyListeners();
      InteractionPerf.mark('session.startPinnedTutorialRound.ready');
      return true;
    } on ArgumentError {
      _canonical = null;
      _celestialPractice = null;
      _tutorialOfferIndex = null;
      _tutorialTap = null;
      _phase = GameScreenPhase.menu;
      notifyListeners();
      return false;
    }
  }

  /// Updates the guided offer/tap without resetting board, score, or flow.
  void setTutorialGuide({
    required int guidedOfferIndex,
    required Coordinate guidedTap,
  }) {
    _tutorialOfferIndex = guidedOfferIndex;
    _tutorialTap = guidedTap;
    notifyListeners();
  }

  /// Binds the authoritative Wombo state to the shared presentation only.
  /// No legacy generator or CORE-001 match resolver is invoked on this path.
  void startWomboPresentation(WomboCelestialState celestial) {
    final play = celestial.play;
    _invalidateResolutions();
    _clearWomboPresentation();
    _generation += 1;
    _profile = null;
    _seed = play.seed;
    _womboCelestial = celestial;
    _womboPlay = play;
    _canonical = womboPresentationBoard(play.board);
    _selectedOffer = null;
    _clearFeedback();
    _generationFailure = null;
    _generatorVersionId = play.board.config.generatorId;
    _balanceLabel = null;
    _adaptiveVariant = null;
    _dynamicFunSupply = null;
    _celestialPractice = null;
    _rankedCelestialBoard = null;
    _tutorialOfferIndex = null;
    _tutorialTap = null;
    _authoritativeBusy = false;
    authoritativeOutcomeUnknown = false;
    _phase = play.board.status == GameStatus.ended
        ? GameScreenPhase.ended
        : GameScreenPhase.playing;
    notifyListeners();
  }

  void _clearWomboPresentation() {
    _womboCelestial = null;
    _womboPlay = null;
    _womboMoves.clear();
  }

  bool _submitWomboTap(Coordinate tap) {
    final play = _womboPlay!;
    final selected = _selectedOffer;
    if (selected == null) {
      _feedbackKind = MoveFeedbackKind.rejected;
      _feedbackCode = 'select_offer_first';
      notifyListeners();
      return false;
    }
    final placedPiece = play.board.offers[selected].pieceOrNull;
    if (placedPiece == null) {
      _feedbackKind = MoveFeedbackKind.unsafe;
      _feedbackCode = MoveSafety.offerUnavailable.wire;
      notifyListeners();
      return false;
    }
    final preState = _canonical!;
    final move = Move(offerIndex: selected, tap: tap);
    final previous = _womboCelestial!;
    final celestial = applyWomboCelestialMove(previous, move);
    final outcome = celestial.result;
    switch (outcome) {
      case WomboPlayMoveRejected(:final core):
        _feedbackKind = MoveFeedbackKind.rejected;
        _feedbackCode = core.code.wire;
        notifyListeners();
        return true;
      case WomboPlayMoveUnsafe(:final core):
        _feedbackKind = MoveFeedbackKind.unsafe;
        _feedbackCode = core.reason.name;
        notifyListeners();
        return true;
      case WomboPlayMoveApplied():
        final projected = womboPresentationMove(outcome);
        _womboCelestial = celestial.state;
        _womboPlay = outcome.play;
        _womboMoves.add(move);
        _canonical = projected.finalState;
        _selectedOffer = null;
        _clearFeedback();
        _resolutionSeq += 1;
        _activeResolutionId = _resolutionSeq;
        _script = AnimationScript(
          generation: _generation,
          resolutionId: _activeResolutionId,
          preState: preState,
          applied: projected,
          placedPiece: placedPiece,
          womboMove: outcome,
          celestialFlow: celestial,
          preFlowQueue: previous.queue,
        );
        _visibleFlowSteps = 0;
        _armScorePresentation(_script!);
        _phase = GameScreenPhase.resolving;
        notifyListeners();
        return true;
    }
  }

  void clearTutorialGuide() {
    _tutorialOfferIndex = null;
    _tutorialTap = null;
  }

  void selectOffer(int index) {
    if (!view.acceptsInput) return;
    if (index < 0 || index > 2) return;
    if (_tutorialOfferIndex != null && index != _tutorialOfferIndex) return;
    final offers = _canonical!.offers;
    // OfferEmpty (v2 null) and OfferSpent (v3) are not selectable.
    if (!offers[index].isSelectable) return;
    _selectedOffer = index;
    _clearFeedback();
    notifyListeners();
    InteractionPerf.mark('session.selectOffer');
  }

  /// Single serialized move path. Returns false when the tap is ignored.
  bool submitTap(Coordinate tap) {
    if (!view.acceptsInput) return false;
    if (_womboPlay != null) return _submitWomboTap(tap);
    if (_tutorialTap != null && tap != _tutorialTap) return false;
    if (_rankedCelestialBoard != null && onAuthoritativeTap == null) {
      return false;
    }
    if (_rankedCelestialBoard == null &&
        predictionEnabled &&
        onPredictedMove != null) {
      return _submitPredictedTap(tap);
    }
    if (onAuthoritativeTap != null) {
      if (_authoritativeBusy || authoritativeOutcomeUnknown) return false;
      final selected = _selectedOffer;
      if (selected == null) {
        _feedbackKind = MoveFeedbackKind.rejected;
        _feedbackCode = 'select_offer_first';
        notifyListeners();
        return false;
      }
      final ranked = _rankedCelestialBoard;
      if (ranked != null) {
        _pendingRankedPlacement = null;
        final piece = ranked.board.offers[selected].pieceOrNull;
        if (piece != null &&
            ranked.board.status == GameStatus.inProgress &&
            ranked.board.turnsUsed < ranked.board.moveLimit &&
            canPlaceAt(
              boardSize: ranked.board.boardSize,
              cells: ranked.board.cells,
              blocked: ranked.board.blocked,
              piece: piece,
              tap: tap,
            )) {
          _pendingRankedPlacement = PendingRankedPlacement(
            generation: _generation,
            beforeHash: ranked.stateHash,
            landing: landingCoordinate(
              state: ranked.board,
              piece: piece,
              tap: tap,
            ),
            piece: piece,
          );
        }
      }
      final generation = _generation;
      final pending = _pendingRankedPlacement;
      _authoritativeBusy = true;
      _phase = GameScreenPhase.resolving;
      notifyListeners();
      onAuthoritativeTap!(selected, tap).whenComplete(() {
        if (generation != _generation) return;
        if (ranked != null && !identical(pending, _pendingRankedPlacement)) {
          return;
        }
        _authoritativeBusy = false;
        // A preflight abort can return without an accepted/rejected receipt.
        // Unknown outcomes retain the token for same-command retry but hide it.
        if (ranked != null &&
            _phase == GameScreenPhase.resolving &&
            _script == null) {
          _pendingRankedPlacement = null;
          _phase = GameScreenPhase.playing;
          notifyListeners();
        }
      });
      return true;
    }
    final selected = _selectedOffer;
    if (selected == null) {
      _feedbackKind = MoveFeedbackKind.rejected;
      _feedbackCode = 'select_offer_first';
      notifyListeners();
      return false;
    }
    if (_canonical!.status == GameStatus.ended) return false;

    final preState = _canonical!;
    final placedPiece = preState.offers[selected].pieceOrNull;
    if (placedPiece == null) {
      _feedbackKind = MoveFeedbackKind.unsafe;
      _feedbackCode = MoveSafety.offerUnavailable.wire;
      notifyListeners();
      return false;
    }

    final move = Move(offerIndex: selected, tap: tap);
    applyMoveCallCount += 1;
    final apply = _effectiveApplyMove;
    final celestialBefore = _celestialPractice;
    CelestialPracticeMove? celestialMove;
    InteractionPerf.mark('session.submitTap.applyMove.begin');
    final result = InteractionPerf.spanSync('session.applyMove', () {
      if (celestialBefore != null && applyMoveOverride == null) {
        final candidate = applyCelestialPracticeMove(celestialBefore, move);
        celestialMove = candidate;
        return candidate.result;
      }
      return apply(preState, move);
    });
    InteractionPerf.mark('session.submitTap.applyMove.end');

    switch (result) {
      case MoveApplied():
        _resolutionSeq += 1;
        _activeResolutionId = _resolutionSeq;
        _canonical = result.finalState;
        if (celestialMove != null) {
          _celestialPractice = celestialMove!.state;
          _dynamicFunSupply = celestialMove!.state.supply;
        }
        _visibleFlowSteps = 0;
        _selectedOffer = null;
        _clearFeedback();
        _script = AnimationScript(
          generation: _generation,
          resolutionId: _activeResolutionId,
          preState: preState,
          applied: result,
          placedPiece: placedPiece,
          celestialFlow: celestialMove,
          preFlowQueue: celestialBefore?.queue,
        );
        _armScorePresentation(_script!);
        _phase = GameScreenPhase.resolving;
        notifyListeners();
        InteractionPerf.mark('session.submitTap.resolving');
        return true;
      case MoveRejected(:final code):
        _feedbackKind = MoveFeedbackKind.rejected;
        _feedbackCode = code.wire;
        notifyListeners();
        return true;
      case MoveUnsafe(:final reason):
        _feedbackKind = MoveFeedbackKind.unsafe;
        _feedbackCode = reason.wire;
        notifyListeners();
        return true;
    }
  }

  /// Prediction path: validate + apply locally, arm animation, enqueue via hook.
  /// Input remains gated by [acceptsInput] (not resolving) and queue capacity.
  bool _submitPredictedTap(Coordinate tap) {
    if (authoritativeOutcomeUnknown) return false;
    final depth = predictionQueueDepth?.call() ?? 0;
    final capacity = predictionQueueCapacity?.call() ?? 3;
    if (depth >= capacity) return false;

    final selected = _selectedOffer;
    if (selected == null) {
      _feedbackKind = MoveFeedbackKind.rejected;
      _feedbackCode = 'select_offer_first';
      notifyListeners();
      return false;
    }
    if (_canonical == null || _canonical!.status == GameStatus.ended) {
      return false;
    }

    // Monotonic trace starts BEFORE engine prediction (latency contract).
    final tracing = onPredictionPhase != null;
    final moveTraceId = tracing ? _newPredictionTraceId() : null;
    final moveClock = tracing ? (Stopwatch()..start()) : null;
    predictionTraceId = moveTraceId;
    predictionClock = moveClock;
    onPredictionPhase?.call(
      'move_tap_accepted',
      traceId: moveTraceId,
      clock: moveClock,
    );

    final preState = _canonical!;
    final placedPiece = preState.offers[selected].pieceOrNull;
    if (placedPiece == null) {
      _feedbackKind = MoveFeedbackKind.unsafe;
      _feedbackCode = MoveSafety.offerUnavailable.wire;
      notifyListeners();
      return false;
    }

    final move = Move(offerIndex: selected, tap: tap);
    applyMoveCallCount += 1;
    final apply = applyMoveOverride ?? applyMove;
    final result = apply(preState, move);
    switch (result) {
      case MoveApplied():
        onPredictionPhase?.call(
          'move_prediction_completed',
          traceId: moveTraceId,
          clock: moveClock,
        );
        _resolutionSeq += 1;
        _activeResolutionId = _resolutionSeq;
        // Presentation state only — confirmed authority lives on the controller.
        _canonical = result.finalState;
        _selectedOffer = null;
        _clearFeedback();
        _script = AnimationScript(
          generation: _generation,
          resolutionId: _activeResolutionId,
          preState: preState,
          applied: result,
          placedPiece: placedPiece,
        );
        _armScorePresentation(_script!);
        _phase = GameScreenPhase.resolving;
        notifyListeners();
        onPredictionPhase?.call(
          'move_animation_arming',
          traceId: moveTraceId,
          clock: moveClock,
        );
        InteractionPerf.mark('session.predictedTap.resolving');
        final hook = onPredictedMove;
        if (hook != null) {
          unawaited(
            hook(
              offerIndex: selected,
              tap: tap,
              preState: preState,
              applied: result,
              moveTraceId: moveTraceId,
              moveClock: moveClock,
            ),
          );
        }
        return true;
      case MoveRejected(:final code):
        _feedbackKind = MoveFeedbackKind.rejected;
        _feedbackCode = code.wire;
        notifyListeners();
        return true;
      case MoveUnsafe(:final reason):
        _feedbackKind = MoveFeedbackKind.unsafe;
        _feedbackCode = reason.wire;
        notifyListeners();
        return true;
    }
  }

  static String _newPredictionTraceId() {
    final random = Random.secure();
    return List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  /// ACK of a matched prediction: never overwrite presentation with an earlier
  /// confirmed snapshot while later predictions / animations remain active.
  void acknowledgePredictedMatch() {
    authoritativeOutcomeUnknown = false;
    _authoritativeBusy = false;
    notifyListeners();
  }

  /// Emits first visible animation frame phase (wired from AccessibleBoard).
  void notePredictionAnimationFirstFrame() {
    if (!predictionEnabled) return;
    onPredictionPhase?.call(
      'move_animation_first_frame',
      traceId: predictionTraceId,
      clock: predictionClock,
    );
  }

  /// Completes presentation for a specific move resolution.
  ///
  /// Requires both [generation] and [resolutionId] to match the active script.
  /// Duplicate or stale callbacks are no-ops and never unlock a newer move.
  void completeResolution({
    required int generation,
    required int resolutionId,
  }) {
    if (generation != _generation) return;
    if (resolutionId != _activeResolutionId) return;
    if (_phase != GameScreenPhase.resolving) return;
    releaseAllScoreFlights(reducedMotion: false);
    if (_script == null) return;
    if (_script!.resolutionId != resolutionId) return;

    _script = null;
    _activeResolutionId = 0;
    _phase = _canonical?.status == GameStatus.ended
        ? GameScreenPhase.ended
        : GameScreenPhase.playing;
    if (predictionEnabled) {
      onPredictionPhase?.call(
        'move_animation_finished',
        traceId: predictionTraceId,
        clock: predictionClock,
      );
      if (_phase == GameScreenPhase.playing) {
        onPredictionPhase?.call(
          'move_input_unlocked',
          traceId: predictionTraceId,
          clock: predictionClock,
        );
      }
    }
    notifyListeners();
  }

  /// Skips remaining animation for the active resolution only.
  void skipResolution({required int generation, required int resolutionId}) {
    _closeScorePresentation();
    completeResolution(generation: generation, resolutionId: resolutionId);
  }

  void playAgain() {
    final profile = _profile;
    final seed = _seed ?? kUatChallengeSeed;
    if (profile == null) {
      returnToMenu();
      return;
    }
    if (_celestialPractice?.usesFinalPatterns == true) {
      startFinalPatternPracticeRound(profile: profile, seed: seed);
    } else if (_celestialPractice?.usesSharedPatterns == true) {
      startSharedPatternPracticeRound(profile: profile, seed: seed);
    } else {
      startRound(profile: profile, seed: seed);
    }
  }

  void _invalidateResolutions() {
    if (_pendingRankedPlacement != null) _authoritativeBusy = false;
    _pendingRankedPlacement = null;
    _visibleFlowSteps = 0;
    _script = null;
    _activeResolutionId = 0;
    _closeScorePresentation();
  }

  void _clearFeedback() {
    _feedbackKind = MoveFeedbackKind.none;
    _feedbackCode = null;
  }
}
