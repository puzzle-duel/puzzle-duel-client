import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ChangeNotifier;
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_escalation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';

/// Ephemeral Gameplay 2.0 Studio session. Never syncs records, XP, badges, or ranked state.
final class Gameplay2StudioMetrics {
  const Gameplay2StudioMetrics({
    required this.ruleset,
    required this.generator,
    required this.balanceLabel,
    required this.seed,
    required this.initialOccupied,
    required this.occupied,
    required this.targetOccupied,
    required this.score,
    required this.turnsUsed,
    required this.turnsRemaining,
    required this.specialsPlanned,
    required this.specialsPlayed,
    required this.specialsCleared,
    required this.combo2,
    required this.combo3,
    required this.combo4,
    required this.combo5plus,
    required this.bonusGranted,
    required this.stateHashV4,
    required this.genLatencyMs,
    required this.lastWaveCount,
    required this.lastSpecialActivations,
    required this.lastBonusThisMove,
  });

  final String ruleset;
  final String generator;
  final String balanceLabel;
  final int seed;
  final int initialOccupied;
  final int occupied;
  final int targetOccupied;
  final int score;
  final int turnsUsed;
  final int turnsRemaining;
  final int specialsPlanned;
  final int specialsPlayed;
  final int specialsCleared;
  final int combo2;
  final int combo3;
  final int combo4;
  final int combo5plus;
  final int bonusGranted;
  final String stateHashV4;
  final int genLatencyMs;
  final int lastWaveCount;
  final int lastSpecialActivations;
  final int lastBonusThisMove;

  static const empty = Gameplay2StudioMetrics(
    ruleset: kCore001V4,
    generator: kGen001V2,
    balanceLabel: kGameplay2UatBalanceLabel,
    seed: 0,
    initialOccupied: 0,
    occupied: 0,
    targetOccupied: 0,
    score: 0,
    turnsUsed: 0,
    turnsRemaining: 0,
    specialsPlanned: 0,
    specialsPlayed: 0,
    specialsCleared: 0,
    combo2: 0,
    combo3: 0,
    combo4: 0,
    combo5plus: 0,
    bonusGranted: 0,
    stateHashV4: '',
    genLatencyMs: 0,
    lastWaveCount: 0,
    lastSpecialActivations: 0,
    lastBonusThisMove: 0,
  );
}

/// Active combo/bonus presentation cue (timeline-derived).
final class Gameplay2ComboCue {
  const Gameplay2ComboCue({
    required this.wave,
    required this.bonusPoints,
    required this.generation,
    this.resolutionId = 0,
    this.previewIdentity = 0,
  });

  final int wave;
  final int bonusPoints;
  final int generation;
  final int resolutionId;

  /// Non-zero while a Studio preview owns the headline. Authoritative cues use 0.
  final int previewIdentity;
}

/// Cells flashing on clear impact (row, col, shape color key).
final class Gameplay2ExplosionFlash {
  const Gameplay2ExplosionFlash({
    required this.cells,
    required this.generation,
    required this.identity,
    this.wave = 1,
  });

  final List<({int row, int col, V4Shape? shape})> cells;
  final int generation;
  final String identity;
  final int wave;
}

/// Survivor shift animation descriptors for one wave.
final class Gameplay2ShiftCue {
  const Gameplay2ShiftCue({
    required this.moved,
    required this.generation,
    required this.identity,
  });

  final List<V4MovedPiece> moved;
  final int generation;
  final String identity;
}

final class _GenRequest {
  const _GenRequest({
    required this.difficulty,
    required this.seed,
    required this.occupied,
  });
  final V4Difficulty difficulty;
  final int seed;
  final int occupied;
}

final class _GenResponse {
  const _GenResponse({
    required this.ok,
    this.state,
    this.specialIndices,
    this.error,
    required this.latencyMs,
  });
  final bool ok;
  final V4GameState? state;
  final List<int>? specialIndices;
  final String? error;
  final int latencyMs;
}

_GenResponse _generateOnBackground(_GenRequest req) {
  final sw = Stopwatch()..start();
  final result = generateChallengeV2WithOpportunity(
    profile: req.difficulty,
    seed: req.seed,
    maxCandidates: 6,
    nodeBudget: 600,
    occupiedOverride: req.occupied,
  );
  sw.stop();
  return _GenResponse(
    ok: result.ok,
    state: result.state,
    specialIndices: result.specialIndices,
    error: result.error,
    latencyMs: sw.elapsedMilliseconds,
  );
}

final class Gameplay2StudioSession extends ChangeNotifier {
  Gameplay2StudioSession({
    Gameplay2Audio? audio,
    Gameplay2HapticDirector? haptics,
    this._hapticsEnabled = true,
    this._backgroundGeneration = true,
  }) : _audio = audio ?? RecordingGameplay2Audio(),
       _haptics = haptics ?? Gameplay2HapticDirector() {
    _haptics.globalEnabled = _hapticsEnabled;
    // Production Studio screen should pass AssetGameplay2Audio() and the
    // native haptic director. Tests use the recording defaults.
    // ignore: discarded_futures
    _audio.prepare();
    _haptics.prepare();
    loadScenario();
  }

  final bool _backgroundGeneration;

  V4Difficulty difficulty = V4Difficulty.easy;
  int seed = 42;
  Gameplay2UatScenarioId scenario = Gameplay2UatScenarioId.generated;

  V4GameState? state;

  /// Board shown during resolution (intermediate frames). Falls back to [state].
  List<List<V4Piece?>>? presentationCells;
  String? presentationIdentity;
  String? loadError;
  int? selectedOfferIndex;
  bool generating = false;

  bool inputLocked = false;
  Gameplay2Timeline? activeTimeline;
  Gameplay2ComboCue? comboCue;
  Gameplay2ExplosionFlash? explosionFlash;
  Gameplay2ShiftCue? shiftCue;

  Gameplay2StudioMetrics metrics = Gameplay2StudioMetrics.empty;
  List<int> specialIndices = const [];

  final Gameplay2Audio _audio;
  final Gameplay2HapticDirector _haptics;
  var _generation = 0;
  var _resolutionId = 0;
  Timer? _timelineTimer;
  var _timelineCursor = 0;
  V4MoveApplied? _pendingApplied;
  int? _pendingOfferIndex;
  var _initialOccupied = 0;
  var _specialsPlayed = 0;
  var _specialsCleared = 0;
  var _combo2 = 0;
  var _combo3 = 0;
  var _combo4 = 0;
  var _combo5plus = 0;
  bool _hapticsEnabled;
  int _loadToken = 0;
  final Set<String> _playedAudioKeys = {};
  final Set<String> _playedHapticKeys = {};
  var _alive = true;
  var celestialImpact = true;
  var _visualReducedMotion = false;
  Timer? _comboClearTimer;
  Timer? _impactPreviewTimer;
  Timer? _previewClearTimer;
  var _impactPreviewEpoch = 0;

  Gameplay2Audio get audio => _audio;

  Gameplay2HapticDirector get haptics => _haptics;

  bool get hapticsEnabled => _hapticsEnabled;

  Gameplay2HapticStyle get hapticStyle => _haptics.style;

  double get hapticIntensity => _haptics.intensity;

  set hapticsEnabled(bool value) {
    _hapticsEnabled = value;
    _haptics.setGlobalEnabled(value);
  }

  void setHapticStyle(Gameplay2HapticStyle style) {
    _haptics.applyStyle(style);
    notifyListeners();
  }

  void setHapticIntensity(double value) {
    _haptics.intensity = value.clamp(0.5, 1.0);
    notifyListeners();
  }

  /// Studio preview of a progressive wave pattern. Does not touch the board.
  void previewHaptic(int wave) {
    _haptics.previewWave(wave);
  }

  void setCelestialImpact(bool value) {
    if (celestialImpact == value) return;
    celestialImpact = value;
    notifyListeners();
  }

  bool get _gameplayPresentationActive => inputLocked || activeTimeline != null;

  /// Presentation-only tier preview. Does not apply a move or write records.
  ///
  /// A running resolution keeps its own headline. Each call gets a new preview
  /// identity, so repeating a tier or choosing a lower tier starts cleanly.
  void previewEscalation(int wave, {bool sound = true}) {
    if (_gameplayPresentationActive) return;
    _impactPreviewEpoch++;
    _impactPreviewTimer?.cancel();
    _presentEscalationPreview(
      wave,
      sound: sound,
      previewIdentity: _impactPreviewEpoch,
    );
    _schedulePreviewCleanup(_impactPreviewEpoch, wave);
  }

  /// W1 through W5 on the real overlay, explosion layer and haptic director.
  ///
  /// The sequence shares one preview identity so each higher tier retargets.
  void previewEscalationSequence({bool sound = true}) {
    if (_gameplayPresentationActive) return;
    _impactPreviewEpoch++;
    final epoch = _impactPreviewEpoch;
    _impactPreviewTimer?.cancel();
    var wave = 1;
    void step() {
      if (!_alive || epoch != _impactPreviewEpoch) return;
      if (_gameplayPresentationActive) return;
      _presentEscalationPreview(wave, sound: sound, previewIdentity: epoch);
      _schedulePreviewCleanup(epoch, wave);
      if (wave >= 5) return;
      wave += 1;
      _impactPreviewTimer = Timer(const Duration(milliseconds: 420), step);
    }

    step();
  }

  /// Sync mute with the shared sound preference. Studio mix stays local.
  void syncAudioMuted(bool muted) {
    _audio.muted = muted;
  }

  Gameplay2AudioMix get audioMix => _audio.mix;

  void setAudioMix(Gameplay2AudioMix mix) {
    _audio.applyMix(mix);
    notifyListeners();
  }

  void onAppBackground() {
    _audio.background();
    _haptics.cancel();
    _cancelImpactPreview();
    _comboClearTimer?.cancel();
    comboCue = null;
    explosionFlash = null;
    shiftCue = null;
    notifyListeners();
  }

  void onAppResume() {
    _audio.resume();
  }

  void setDifficulty(V4Difficulty value) {
    if (difficulty == value) return;
    difficulty = value;
    loadScenario();
  }

  void setSeed(int value) {
    seed = value;
    if (scenario.isGenerated) {
      loadScenario();
    }
  }

  void setScenario(Gameplay2UatScenarioId value) {
    scenario = value;
    loadScenario();
  }

  void regenerate() => loadScenario();

  void restartSameSeed() => loadScenario();

  void loadScenario() {
    _audio.invalidate();
    _haptics.cancel();
    _cancelImpactPreview();
    _comboClearTimer?.cancel();
    _cancelTimeline();
    selectedOfferIndex = null;
    comboCue = null;
    explosionFlash = null;
    shiftCue = null;
    activeTimeline = null;
    presentationCells = null;
    presentationIdentity = null;
    inputLocked = false;
    loadError = null;
    specialIndices = const [];
    _specialsPlayed = 0;
    _specialsCleared = 0;
    _combo2 = 0;
    _combo3 = 0;
    _combo4 = 0;
    _combo5plus = 0;

    if (scenario.isGenerated) {
      if (_backgroundGeneration) {
        generating = true;
        final token = ++_loadToken;
        notifyListeners();
        // ignore: discarded_futures
        _loadGenerated(token);
        return;
      }
      final response = _generateOnBackground(
        _GenRequest(
          difficulty: difficulty,
          seed: seed,
          occupied: difficulty.uatOccupied,
        ),
      );
      if (!response.ok || response.state == null) {
        state = null;
        loadError = response.error ?? 'generation_failed';
        metrics = Gameplay2StudioMetrics.empty;
        _generation++;
        notifyListeners();
        return;
      }
      state = response.state;
      specialIndices = response.specialIndices ?? const [];
      _initialOccupied = _occupiedOnBoard(state!);
      _refreshMetrics(genLatencyMs: response.latencyMs);
      _generation++;
      notifyListeners();
      return;
    }

    generating = false;
    final built = buildGameplay2UatScenario(scenario);
    if (built == null) {
      state = null;
      loadError = 'scenario_missing';
      metrics = Gameplay2StudioMetrics.empty;
      notifyListeners();
      return;
    }
    state = built;
    _initialOccupied = _occupiedOnBoard(state!);
    _refreshMetrics(genLatencyMs: 0);
    _generation++;
    notifyListeners();
  }

  Future<void> _loadGenerated(int token) async {
    final req = _GenRequest(
      difficulty: difficulty,
      seed: seed,
      occupied: difficulty.uatOccupied,
    );
    // Yield so the Studio frame paints before COE work; keep generation
    // deterministic and identical to sync path (no isolate copy drift).
    await Future<void>.delayed(Duration.zero);
    if (token != _loadToken) return;
    final response = _generateOnBackground(req);
    if (token != _loadToken) return;
    generating = false;
    if (!response.ok || response.state == null) {
      state = null;
      loadError = response.error ?? 'generation_failed';
      metrics = Gameplay2StudioMetrics.empty;
      notifyListeners();
      return;
    }
    state = response.state;
    specialIndices = response.specialIndices ?? const [];
    _initialOccupied = _occupiedOnBoard(state!);
    _refreshMetrics(genLatencyMs: response.latencyMs);
    _generation++;
    notifyListeners();
  }

  void selectOffer(int index) {
    if (inputLocked || state == null || generating) return;
    final offers = state!.offers;
    if (index < 0 || index >= offers.length || !offers[index].isSelectable) {
      return;
    }
    selectedOfferIndex = index;
    notifyListeners();
  }

  void tapCell(int row, int col, {bool reducedMotion = false}) {
    final current = state;
    final offerIndex = selectedOfferIndex;
    if (inputLocked || current == null || offerIndex == null || generating) {
      return;
    }

    final result = applyMoveV4(
      current,
      V4Move(offerIndex: offerIndex, row: row, col: col),
    );
    switch (result) {
      case V4MoveApplied applied:
        _beginResolution(
          applied,
          offerIndex: offerIndex,
          reducedMotion: reducedMotion,
        );
      case V4MoveRejected():
        _audio.play(Gameplay2SfxId.reject);
      case V4MoveUnsafe():
        break;
    }
  }

  /// True when a fixture scenario still matches its verified initial state.
  bool fixtureBoardIsClean() {
    if (scenario.isGenerated) return false;
    final fresh = buildGameplay2UatScenario(scenario);
    final current = state;
    if (fresh == null || current == null) return false;
    return stateHashV4(current) == stateHashV4(fresh);
  }

  /// Executes the verified demo only from the untouched fixture board.
  /// A modified board is refused so it cannot be presented as that demo.
  bool applySuggestedTap({bool reducedMotion = false}) {
    final tap = suggestedTapFor(scenario);
    if (tap == null || generating) return false;
    if (!scenario.isGenerated && !fixtureBoardIsClean()) return false;
    if (inputLocked || state == null) return false;
    selectOffer(0);
    if (selectedOfferIndex != 0) return false;
    final current = state;
    if (current == null) return false;
    final result = applyMoveV4(
      current,
      V4Move(offerIndex: 0, row: tap.row, col: tap.col),
    );
    if (result is! V4MoveApplied) return false;
    _beginResolution(result, offerIndex: 0, reducedMotion: reducedMotion);
    return true;
  }

  /// Reloads the verified fixture, then plays its demo move.
  bool restartAndPlayDemo({bool reducedMotion = false}) {
    if (suggestedTapFor(scenario) == null ||
        generating ||
        scenario.isGenerated) {
      return false;
    }
    loadScenario();
    return applySuggestedTap(reducedMotion: reducedMotion);
  }

  /// Genuine one-move board. The engine, not the caller, marks it terminal.
  bool applyQuietTerminal({bool reducedMotion = false}) {
    if (generating || inputLocked) return false;
    _audio.invalidate();
    _haptics.cancel();
    _cancelTimeline();
    inputLocked = false;
    state = gameplay2QuietTerminalBoard();
    selectedOfferIndex = 0;
    final result = applyMoveV4(state!, V4Move(offerIndex: 0, row: 0, col: 0));
    if (result is! V4MoveApplied) return false;
    _beginResolution(result, offerIndex: 0, reducedMotion: reducedMotion);
    return true;
  }

  /// Same verified cascade geometry, with bonus already at cap and one move left.
  /// The engine decides the terminal reason. This is not the Cascade 5 oracle.
  bool applyCascadeTerminal({bool reducedMotion = false}) {
    final tap = suggestedTapFor(scenario);
    final fresh = buildGameplay2UatScenario(scenario);
    if (tap == null || fresh == null || generating || inputLocked) return false;
    _audio.invalidate();
    _haptics.cancel();
    _cancelTimeline();
    inputLocked = false;
    state = gameplay2LastMoveBoard(fresh);
    final result = applyMoveV4(
      state!,
      V4Move(offerIndex: 0, row: tap.row, col: tap.col),
    );
    if (result is! V4MoveApplied) return false;
    _beginResolution(result, offerIndex: 0, reducedMotion: reducedMotion);
    return true;
  }

  /// Terminal state that did not just accept a placement in this session.
  void presentSettledTerminal(V4GameState ended) {
    if (ended.status != V4GameStatus.ended || ended.terminalReason == null) {
      return;
    }
    _audio.invalidate();
    _haptics.cancel();
    _cancelTimeline();
    inputLocked = false;
    state = ended;
    presentationCells = copyCells(ended.cells);
    presentationIdentity = 'settled-${stateHashV4(ended)}';
    _audio.noteTerminalPresentation(
      terminal: true,
      waveCount: 0,
      identity: presentationIdentity!,
    );
    notifyListeners();
  }

  /// Four genuine rejected placements on the first occupied cell.
  void probeRapidReject() {
    final current = state;
    if (current == null || inputLocked || generating) return;
    selectOffer(0);
    if (selectedOfferIndex == null) return;
    for (var row = 0; row < current.boardSize; row++) {
      for (var col = 0; col < current.boardSize; col++) {
        if (current.cells[row][col] == null) continue;
        tapCell(row, col);
        tapCell(row, col);
        tapCell(row, col);
        tapCell(row, col);
        return;
      }
    }
  }

  /// Labeled preview. Does not verify the engine and does not arm Finale.
  void previewAudio(Gameplay2SfxId id) {
    _audio.preview(id);
  }

  void _beginResolution(
    V4MoveApplied applied, {
    required int offerIndex,
    bool reducedMotion = false,
  }) {
    _cancelTimeline();
    _cancelImpactPreview();
    _haptics.cancel();
    _comboClearTimer?.cancel();
    comboCue = null;
    explosionFlash = null;
    _visualReducedMotion = reducedMotion;
    inputLocked = true;
    _pendingApplied = applied;
    _pendingOfferIndex = offerIndex;
    _resolutionId++;
    activeTimeline = buildGameplay2Timeline(
      generation: _generation,
      resolutionId: _resolutionId,
      applied: applied,
      offerIndex: offerIndex,
      reducedMotion: reducedMotion,
    );
    presentationCells = copyCells(applied.before.cells);
    presentationIdentity = 'r$_resolutionId-pre';
    _playedAudioKeys.clear();
    _playedHapticKeys.clear();
    _audio.beginResolution();
    _timelineCursor = 0;
    if (reducedMotion) {
      // Instant authoritative frame walk — still visits every wave snapshot.
      final timeline = activeTimeline!;
      for (final event in timeline.events) {
        _handleTimelineEvent(event, applied, timeline);
      }
      _finishResolution(applied);
      return;
    }
    _scheduleNextTimelineEvent();
    notifyListeners();
  }

  void _scheduleNextTimelineEvent() {
    final timeline = activeTimeline;
    final applied = _pendingApplied;
    if (timeline == null || applied == null) return;
    if (_timelineCursor >= timeline.events.length) {
      _finishResolution(applied);
      return;
    }
    final event = timeline.events[_timelineCursor];
    final delay = _timelineCursor == 0
        ? Duration.zero
        : Duration(
            milliseconds:
                event.atMs - timeline.events[_timelineCursor - 1].atMs,
          );
    _timelineTimer = Timer(delay, () {
      _handleTimelineEvent(event, applied, timeline);
      _timelineCursor++;
      _scheduleNextTimelineEvent();
    });
  }

  void _handleTimelineEvent(
    Gameplay2Event event,
    V4MoveApplied applied,
    Gameplay2Timeline timeline,
  ) {
    final hapticKey = 'h|${event.dedupeKey}';
    if (_playedHapticKeys.add(hapticKey)) {
      _haptics.handle(event);
    }
    _playAudioForEvent(event);

    switch (event.kind) {
      case Gameplay2EventKind.survivorShift:
        // Keep after-clear board; lift movers off grid for flight overlay.
        _applyFrameIdentity(event.frameIdentity, timeline);
        final waveIndex = (event.wave ?? 1) - 1;
        if (waveIndex >= 0 && waveIndex < applied.waves.length) {
          final moved = applied.waves[waveIndex].moved;
          final board = presentationCells;
          if (board != null) {
            for (final m in moved) {
              board[m.from.row][m.from.column] = null;
            }
            presentationCells = copyCells(board);
          }
          final waveNo = event.wave ?? 0;
          shiftCue = Gameplay2ShiftCue(
            moved: moved,
            generation: _generation,
            identity: 'r$_resolutionId-shift-$waveNo',
          );
        }
      case Gameplay2EventKind.boardStabilize:
        _applyFrameIdentity(event.frameIdentity, timeline);
        shiftCue = null;
        if (_visualReducedMotion || !celestialImpact) {
          explosionFlash = null;
        }
      case Gameplay2EventKind.comboAnnounce:
        final wave = event.comboTier ?? event.wave ?? 0;
        if (wave >= 2) {
          _raiseCombo(wave, bonusPoints: comboCue?.bonusPoints ?? 0);
        }
        _applyFrameIdentity(event.frameIdentity, timeline);
      case Gameplay2EventKind.bonusGrant:
        _raiseCombo(
          comboCue?.wave ?? event.comboTier ?? applied.waves.length,
          bonusPoints: event.bonusGranted ?? applied.bonusGrantedThisMove,
        );
        _applyFrameIdentity(event.frameIdentity, timeline);
      case Gameplay2EventKind.clearImpact:
        _applyFrameIdentity(event.frameIdentity, timeline);
        final waveNumber = event.wave ?? 1;
        final descriptors = clearedDescriptorsForWave(
          applied: applied,
          waveNumber: waveNumber,
          frames: timeline.frames,
        );
        explosionFlash = Gameplay2ExplosionFlash(
          cells: [
            for (final d in descriptors)
              (row: d.row, col: d.col, shape: d.shape),
          ],
          generation: _generation,
          identity: event.frameIdentity ?? 'clear-$waveNumber',
          wave: waveNumber,
        );
        if (waveNumber >= 2) {
          _raiseCombo(waveNumber, bonusPoints: comboCue?.bonusPoints ?? 0);
        }
      case Gameplay2EventKind.finalStatePresented:
        _applyFrameIdentity(event.frameIdentity, timeline);
        shiftCue = null;
        if (_visualReducedMotion || !celestialImpact) explosionFlash = null;
      default:
        _applyFrameIdentity(event.frameIdentity, timeline);
        break;
    }
    notifyListeners();
  }

  void _applyFrameIdentity(String? identity, Gameplay2Timeline timeline) {
    if (identity == null) return;
    for (final frame in timeline.frames) {
      if (frame.identity == identity) {
        presentationCells = copyCells(frame.cells);
        presentationIdentity = frame.identity;
        return;
      }
    }
  }

  void _playAudioForEvent(Gameplay2Event event) {
    void once(Gameplay2SfxId id, String suffix) {
      final key = 'a|$_resolutionId|${event.dedupeKey}|$suffix';
      if (!_playedAudioKeys.add(key)) return;
      _audio.play(id);
    }

    switch (event.kind) {
      case Gameplay2EventKind.placementAccepted:
        once(Gameplay2SfxId.place, 'place');
      case Gameplay2EventKind.clearImpact:
        final key = 'a|$_resolutionId|${event.dedupeKey}|boom';
        if (!_playedAudioKeys.add(key)) return;
        final waves = _pendingApplied?.waves ?? const [];
        final last = waves.isEmpty ? null : waves.last.wave;
        _audio.playClearWave(
          wave: event.wave ?? 1,
          totalWaves: waves.length,
          isFinal: last != null && event.wave == last,
        );
      case Gameplay2EventKind.specialActivation:
        final special = switch (event.activationKind) {
          V4PieceKind.wild => Gameplay2SfxId.wild,
          V4PieceKind.bomb => Gameplay2SfxId.bomb,
          V4PieceKind.lightning => Gameplay2SfxId.lightning,
          V4PieceKind.multiplier => Gameplay2SfxId.multiplier,
          _ => null,
        };
        if (special != null) once(special, 'special');
      case Gameplay2EventKind.comboAnnounce:
        break;
      case Gameplay2EventKind.bonusGrant:
        once(Gameplay2SfxId.bonus, 'bonus');
      default:
        break;
    }
  }

  void _finishResolution(V4MoveApplied applied) {
    final offerIndex = _pendingOfferIndex;
    if (offerIndex != null &&
        offerIndex >= 0 &&
        offerIndex < applied.before.offers.length) {
      final placed = applied.before.offers[offerIndex].pieceOrNull;
      if (placed != null && placed.kind != V4PieceKind.normal) {
        _specialsPlayed += 1;
      }
    }
    final activations = applied.waves.fold<int>(
      0,
      (sum, w) => sum + w.activations.length,
    );
    _specialsCleared += activations;
    final waves = applied.waves.length;
    if (waves == 2) {
      _combo2 += 1;
    } else if (waves == 3) {
      _combo3 += 1;
    } else if (waves == 4) {
      _combo4 += 1;
    } else if (waves >= 5) {
      _combo5plus += 1;
    }

    state = applied.finalState;
    presentationCells = copyCells(applied.finalState.cells);
    presentationIdentity = 'r$_resolutionId-final';
    selectedOfferIndex = null;
    inputLocked = false;
    activeTimeline = null;
    _pendingApplied = null;
    if (_visualReducedMotion || !celestialImpact || comboCue == null) {
      explosionFlash = null;
    }
    shiftCue = null;
    _refreshMetrics(
      genLatencyMs: metrics.genLatencyMs,
      lastWaveCount: waves,
      lastSpecialActivations: activations,
      lastBonusThisMove: applied.bonusGrantedThisMove,
    );
    final ended =
        applied.finalState.status == V4GameStatus.ended &&
        applied.finalState.terminalReason != null;
    _audio.noteTerminalPresentation(
      terminal: ended,
      waveCount: waves,
      identity: presentationIdentity ?? 'r$_resolutionId-final',
    );
    _generation++;
    notifyListeners();
    final clearGeneration = _generation - 1;
    final heldWave = comboCue?.wave ?? 0;
    _comboClearTimer?.cancel();
    if (comboCue?.generation != clearGeneration) return;
    _comboClearTimer = Timer(
      Duration(milliseconds: comboHeadlineHoldMs(heldWave)),
      () {
        if (!_alive) return;
        if (comboCue?.generation == clearGeneration) {
          comboCue = null;
          explosionFlash = null;
          notifyListeners();
        }
      },
    );
  }

  void _refreshMetrics({
    required int genLatencyMs,
    int? lastWaveCount,
    int? lastSpecialActivations,
    int? lastBonusThisMove,
  }) {
    final s = state;
    if (s == null) {
      metrics = Gameplay2StudioMetrics.empty;
      return;
    }
    final planned = scenario.isGenerated
        ? specialIndices.length
        : _countSpecialsInOffersAndFuture(s);
    metrics = Gameplay2StudioMetrics(
      ruleset: kCore001V4,
      generator: kGen001V2,
      balanceLabel: scenario.isGenerated
          ? kGameplay2UatBalanceLabel
          : 'gameplay2.uat.scenario.${scenario.wire}',
      seed: seed,
      initialOccupied: _initialOccupied,
      occupied: _occupiedOnBoard(s),
      targetOccupied: scenario.isGenerated
          ? difficulty.uatOccupied
          : difficulty.occupied,
      score: s.score,
      turnsUsed: s.turnsUsed,
      turnsRemaining: s.effectiveMoveLimit - s.turnsUsed,
      specialsPlanned: planned,
      specialsPlayed: _specialsPlayed,
      specialsCleared: _specialsCleared,
      combo2: _combo2,
      combo3: _combo3,
      combo4: _combo4,
      combo5plus: _combo5plus,
      bonusGranted: s.bonusGranted,
      stateHashV4: stateHashV4(s),
      genLatencyMs: genLatencyMs,
      lastWaveCount: lastWaveCount ?? metrics.lastWaveCount,
      lastSpecialActivations:
          lastSpecialActivations ?? metrics.lastSpecialActivations,
      lastBonusThisMove: lastBonusThisMove ?? metrics.lastBonusThisMove,
    );
  }

  void _cancelTimeline() {
    _timelineTimer?.cancel();
    _timelineTimer = null;
    _timelineCursor = 0;
    _pendingApplied = null;
    _pendingOfferIndex = null;
  }

  void _cancelImpactPreview() {
    _impactPreviewEpoch++;
    _impactPreviewTimer?.cancel();
    _previewClearTimer?.cancel();
    _impactPreviewTimer = null;
    _previewClearTimer = null;
  }

  void _schedulePreviewCleanup(int previewIdentity, int wave) {
    _previewClearTimer?.cancel();
    final tier = ComboEscalationProfile.of(wave);
    final ms = math.max(tier.effectMs, tier.typographyMs);
    _previewClearTimer = Timer(Duration(milliseconds: ms <= 0 ? 360 : ms), () {
      if (!_alive || previewIdentity != _impactPreviewEpoch) return;
      if (_gameplayPresentationActive) return;
      if (comboCue?.previewIdentity == previewIdentity) comboCue = null;
      final flash = explosionFlash;
      if (flash != null &&
          flash.identity.startsWith('preview-$previewIdentity-')) {
        explosionFlash = null;
      }
      notifyListeners();
    });
  }

  void _raiseCombo(int wave, {required int bonusPoints}) {
    final current = comboCue;
    final sameResolution =
        current != null &&
        current.previewIdentity == 0 &&
        current.generation == _generation &&
        current.resolutionId == _resolutionId;
    final nextWave = sameResolution && current.wave > wave
        ? current.wave
        : wave;
    comboCue = Gameplay2ComboCue(
      wave: nextWave,
      bonusPoints: bonusPoints,
      generation: _generation,
      resolutionId: _resolutionId,
    );
  }

  void _presentEscalationPreview(
    int wave, {
    required bool sound,
    required int previewIdentity,
  }) {
    final tier = wave.clamp(1, 5);
    explosionFlash = Gameplay2ExplosionFlash(
      cells: _previewFlashCells(),
      generation: _generation,
      identity: 'preview-$previewIdentity-$tier',
      wave: tier,
    );
    if (tier >= 2) {
      comboCue = Gameplay2ComboCue(
        wave: tier,
        bonusPoints: 0,
        generation: _generation,
        resolutionId: _resolutionId,
        previewIdentity: previewIdentity,
      );
    } else {
      comboCue = null;
    }
    _haptics.previewWave(tier);
    if (sound) _audio.preview(explosionForWave(tier));
    notifyListeners();
  }

  List<({int row, int col, V4Shape? shape})> _previewFlashCells() {
    final board = presentationCells ?? state?.cells;
    final cells = <({int row, int col, V4Shape? shape})>[];
    if (board != null) {
      for (var r = 0; r < board.length; r++) {
        for (var c = 0; c < board[r].length; c++) {
          final piece = board[r][c];
          if (piece == null) continue;
          cells.add((row: r, col: c, shape: piece.shape));
          if (cells.length == 4) return cells;
        }
      }
    }
    final size = state?.boardSize ?? 7;
    final mid = size ~/ 2;
    return [
      (row: mid, col: mid, shape: V4Shape.circle),
      (row: mid, col: (mid + 1).clamp(0, size - 1), shape: V4Shape.diamond),
    ];
  }

  @override
  void dispose() {
    _alive = false;
    _comboClearTimer?.cancel();
    _cancelImpactPreview();
    _cancelTimeline();
    _haptics.dispose();
    _audio.dispose();
    super.dispose();
  }

  static int _occupiedOnBoard(V4GameState s) => occupiedCount(s.cells);

  static int _countSpecialsInOffersAndFuture(V4GameState s) {
    var n = 0;
    for (final slot in s.offers) {
      final p = slot.pieceOrNull;
      if (p != null && p.kind != V4PieceKind.normal) n++;
    }
    for (final p in s.futurePieces) {
      if (p.kind != V4PieceKind.normal) n++;
    }
    return n;
  }
}

/// One legal placement on an empty board with a single move remaining.
V4GameState gameplay2QuietTerminalBoard() {
  const size = 5;
  return V4GameState(
    boardSize: size,
    baseMoveLimit: 1,
    bonusCap: 3,
    bonusGranted: 0,
    blocked: const [],
    cells: List<List<V4Piece?>>.generate(
      size,
      (_) => List<V4Piece?>.filled(size, null),
    ),
    offers: [
      V4OfferLive(
        V4Piece.normal(shape: V4Shape.circle, direction: V4Direction.down),
      ),
      const V4OfferSpent(),
      const V4OfferSpent(),
    ],
    futurePieces: const [],
    turnsUsed: 0,
    score: 0,
    status: V4GameStatus.inProgress,
  );
}

/// Keeps the board and offers. Bonus is already capped, so this move can end.
V4GameState gameplay2LastMoveBoard(V4GameState state) {
  return V4GameState(
    boardSize: state.boardSize,
    baseMoveLimit: state.baseMoveLimit,
    bonusCap: state.bonusCap,
    bonusGranted: state.bonusCap,
    blocked: state.blocked,
    cells: copyCells(state.cells),
    offers: state.offers,
    futurePieces: state.futurePieces,
    turnsUsed: state.baseMoveLimit + state.bonusCap - 1,
    score: state.score,
    status: V4GameStatus.inProgress,
  );
}
