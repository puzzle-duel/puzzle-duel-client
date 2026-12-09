import 'dart:async';

import 'package:flutter/foundation.dart';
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
  });

  final int wave;
  final int bonusPoints;
  final int generation;
}

/// Cells flashing on clear impact (row, col, shape color key).
final class Gameplay2ExplosionFlash {
  const Gameplay2ExplosionFlash({
    required this.cells,
    required this.generation,
  });

  final List<({int row, int col, V4Shape? shape})> cells;
  final int generation;
}

final class Gameplay2StudioSession extends ChangeNotifier {
  Gameplay2StudioSession() {
    loadScenario();
  }

  V4Difficulty difficulty = V4Difficulty.easy;
  int seed = 42;
  Gameplay2UatScenarioId scenario = Gameplay2UatScenarioId.generated;

  V4GameState? state;
  String? loadError;
  int? selectedOfferIndex;

  bool inputLocked = false;
  Gameplay2Timeline? activeTimeline;
  Gameplay2ComboCue? comboCue;
  Gameplay2ExplosionFlash? explosionFlash;

  Gameplay2StudioMetrics metrics = Gameplay2StudioMetrics.empty;
  List<int> specialIndices = const [];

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
  var _hapticsEnabled = true;

  set hapticsEnabled(bool value) => _hapticsEnabled = value;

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
    _cancelTimeline();
    selectedOfferIndex = null;
    comboCue = null;
    explosionFlash = null;
    activeTimeline = null;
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
      final sw = Stopwatch()..start();
      final result = generateChallengeV2WithOpportunity(
        profile: difficulty,
        seed: seed,
        maxCandidates: 6,
        nodeBudget: 600,
        occupiedOverride: difficulty.uatOccupied,
      );
      sw.stop();
      if (!result.ok || result.state == null) {
        state = null;
        loadError = result.error ?? 'generation_failed';
        metrics = Gameplay2StudioMetrics.empty;
        notifyListeners();
        return;
      }
      state = result.state;
      specialIndices = result.specialIndices ?? const [];
      _initialOccupied = _occupiedOnBoard(state!);
      _refreshMetrics(genLatencyMs: sw.elapsedMilliseconds);
    } else {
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
    }
    _generation++;
    notifyListeners();
  }

  void selectOffer(int index) {
    if (inputLocked || state == null) return;
    final offers = state!.offers;
    if (index < 0 || index >= offers.length || !offers[index].isSelectable) {
      return;
    }
    selectedOfferIndex = index;
    notifyListeners();
  }

  void tapCell(int row, int col) {
    final current = state;
    final offerIndex = selectedOfferIndex;
    if (inputLocked || current == null || offerIndex == null) return;

    final result = applyMoveV4(
      current,
      V4Move(offerIndex: offerIndex, row: row, col: col),
    );
    switch (result) {
      case V4MoveApplied applied:
        _beginResolution(applied, offerIndex: offerIndex);
      case V4MoveRejected():
        break;
      case V4MoveUnsafe():
        break;
    }
  }

  void applySuggestedTap() {
    final tap = suggestedTapFor(scenario);
    if (tap == null || selectedOfferIndex == null) return;
    tapCell(tap.row, tap.col);
  }

  void _beginResolution(V4MoveApplied applied, {required int offerIndex}) {
    _cancelTimeline();
    inputLocked = true;
    _pendingApplied = applied;
    _pendingOfferIndex = offerIndex;
    _resolutionId++;
    activeTimeline = buildGameplay2Timeline(
      generation: _generation,
      resolutionId: _resolutionId,
      applied: applied,
      reducedMotion: false,
    );
    _timelineCursor = 0;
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
      _handleTimelineEvent(event, applied);
      _timelineCursor++;
      _scheduleNextTimelineEvent();
    });
  }

  void _handleTimelineEvent(Gameplay2Event event, V4MoveApplied applied) {
    // ignore: discarded_futures
    playHapticForEvent(event, enabled: _hapticsEnabled);
    switch (event.kind) {
      case Gameplay2EventKind.comboAnnounce:
        final wave = event.comboTier ?? event.wave ?? 0;
        if (wave >= 2) {
          comboCue = Gameplay2ComboCue(
            wave: wave,
            bonusPoints: 0,
            generation: _generation,
          );
        }
      case Gameplay2EventKind.bonusGrant:
        comboCue = Gameplay2ComboCue(
          wave: event.comboTier ?? applied.waves.length,
          bonusPoints: event.bonusGranted ?? applied.bonusGrantedThisMove,
          generation: _generation,
        );
      case Gameplay2EventKind.clearImpact:
        final waveIndex = (event.wave ?? 1) - 1;
        if (waveIndex >= 0 && waveIndex < applied.waves.length) {
          final wave = applied.waves[waveIndex];
          final cells = <({int row, int col, V4Shape? shape})>[];
          for (final c in wave.cleared) {
            V4Shape? shape;
            if (c.row >= 0 &&
                c.row < applied.before.cells.length &&
                c.column >= 0 &&
                c.column < applied.before.cells[c.row].length) {
              final p = applied.before.cells[c.row][c.column];
              shape = p?.shape;
            }
            cells.add((row: c.row, col: c.column, shape: shape));
          }
          explosionFlash = Gameplay2ExplosionFlash(
            cells: cells,
            generation: _generation,
          );
        }
      default:
        break;
    }
    notifyListeners();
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
    selectedOfferIndex = null;
    inputLocked = false;
    activeTimeline = null;
    _pendingApplied = null;
    explosionFlash = null;
    _refreshMetrics(
      genLatencyMs: metrics.genLatencyMs,
      lastWaveCount: waves,
      lastSpecialActivations: activations,
      lastBonusThisMove: applied.bonusGrantedThisMove,
    );
    _generation++;
    notifyListeners();
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (comboCue?.generation == _generation - 1) {
        comboCue = null;
        notifyListeners();
      }
    });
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
      targetOccupied:
          scenario.isGenerated ? difficulty.uatOccupied : difficulty.occupied,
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

  @override
  void dispose() {
    _cancelTimeline();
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