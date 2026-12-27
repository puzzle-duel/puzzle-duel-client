import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:puzzle_duel_mobile/application/animation_script.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_audio.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_combo_escalation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_cues.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_haptics.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_timeline.dart';
import 'package:puzzle_duel_rules/core001_v4.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Presentation-only adapter that maps authoritative Practice [AnimationScript]
/// steps onto the shared Celestial Impact V2 audio / haptic / overlay pipeline.
///
/// Does not recompute matches, score, legal moves, or cascade counts. Does not
/// import [Gameplay2StudioSession]. Specials and bonus grants are never emitted.
final class Gameplay2PracticeFeedbackController extends ChangeNotifier {
  Gameplay2PracticeFeedbackController({
    Gameplay2Audio? audio,
    Gameplay2HapticDirector? haptics,
    bool hapticsEnabled = true,
  }) : _audio = audio ?? AssetGameplay2Audio(),
       _haptics =
           haptics ??
           Gameplay2HapticDirector(
             transport: NativeGameplay2HapticTransport(),
             intensity: 1,
           ) {
    _haptics.globalEnabled = hapticsEnabled;
    _haptics.style = Gameplay2HapticStyle.progressive;
    _haptics.prepare();
    unawaited(_audio.prepare());
  }

  /// Production Practice composition used by [PracticeFlow].
  ///
  /// Always wires [NativeGameplay2HapticTransport] (same as Studio). Recording
  /// transports stay test-only via the [haptics] constructor argument.
  /// [hapticChannel] / [now] are test hooks only.
  factory Gameplay2PracticeFeedbackController.forProductionPractice({
    required bool hapticsEnabled,
    Gameplay2Audio? audio,
    MethodChannel? hapticChannel,
    DateTime Function()? now,
  }) {
    return Gameplay2PracticeFeedbackController(
      audio: audio,
      haptics: Gameplay2HapticDirector(
        transport: NativeGameplay2HapticTransport(channel: hapticChannel),
        intensity: 1,
        now: now,
      ),
      hapticsEnabled: hapticsEnabled,
    );
  }

  final Gameplay2Audio _audio;
  final Gameplay2HapticDirector _haptics;

  Gameplay2ComboCue? comboCue;
  Gameplay2ExplosionFlash? explosionFlash;

  /// Latest accepted 4×+ atmosphere. Null until that cascade wave is realized.
  AtmosphereCue? atmosphereCue;
  AtmosphereLedger _atmosphereLedger = AtmosphereLedger.empty;

  var _alive = true;
  var _generation = 0;
  var _resolutionId = 0;
  var _waveCount = 0;
  var _peakRewardCombo = 0;
  List<int> _cumulativeComboByWave = const [];
  var _visualReducedMotion = false;
  var _finaleArmedIdentity = '';
  PendingRankedPlacement? _lastPendingPlacement;
  bool _skipConfirmedPlacementCue = false;
  Timer? _comboClearTimer;
  Timer? _scoreFlameTimer;
  String? _scoreFlameResolution;
  int _scoreFlameSerial = 0;
  int _scoreHeatTier = 0;
  int _scoreHeatResolutionTier = 0;

  /// Realized 4/5/6+ reward tiers, distinct from predicted wave counts.
  static const scoreFlameDuration = Duration(seconds: 4);
  int get scoreFlameSerial => _scoreFlameSerial;
  int get scoreHeatTier => _scoreHeatTier;
  bool get scoreFlameActive => _scoreHeatTier >= 6;
  final Set<String> _playedAudioKeys = {};
  final Set<String> _playedHapticKeys = {};

  Gameplay2Audio get audio => _audio;
  Gameplay2HapticDirector get haptics => _haptics;

  void syncAudioMuted(bool muted) {
    _audio.muted = muted;
  }

  /// Crystal Awakening when a user selection index actually changes.
  ///
  /// A repeat tap, a cleared selection, a rebuild, and a disposed controller
  /// stay silent. This does not play placement audio and does not haptic.
  void noteOfferSelection({required int? before, required int? after}) {
    if (!_alive) return;
    if (!gameplay2OfferSelectionAudible(before: before, after: after)) return;
    _audio.play(Gameplay2SfxId.selection);
  }

  void setHapticsEnabled(bool enabled) {
    _haptics.setGlobalEnabled(enabled);
  }

  void enterBackground() {
    _audio.background();
    _haptics.cancel();
    final wasBurning = _scoreHeatTier > 0;
    _clearScoreFlame();
    if (_alive && wasBurning) notifyListeners();
  }

  void leaveBackground() {
    _audio.resume();
  }

  /// Cancels in-flight presentation without disposing the controller.
  void cancelActive({bool bumpGeneration = true}) {
    _comboClearTimer?.cancel();
    _comboClearTimer = null;
    _clearScoreFlame();
    _scoreFlameResolution = null;
    _scoreHeatResolutionTier = 0;
    _audio.invalidate();
    _haptics.cancel();
    comboCue = null;
    explosionFlash = null;
    _resetAtmosphere();
    _playedAudioKeys.clear();
    _playedHapticKeys.clear();
    _waveCount = 0;
    _peakRewardCombo = 0;
    _cumulativeComboByWave = const [];
    _finaleArmedIdentity = '';
    _lastPendingPlacement = null;
    _skipConfirmedPlacementCue = false;
    if (bumpGeneration) _generation++;
    if (_alive) notifyListeners();
  }

  /// Immediate feedback for the public landing only; no combo/score reward.
  void notePendingRankedPlacement(PendingRankedPlacement pending) {
    if (!_alive || identical(_lastPendingPlacement, pending)) return;
    _lastPendingPlacement = pending;
    _audio.beginResolution();
    _haptics.cancel();
    _haptics.handle(
      const Gameplay2Event(kind: Gameplay2EventKind.placementAccepted, atMs: 0),
    );
    _audio.play(Gameplay2SfxId.place);
  }

  /// Starts a new Practice resolution. Call before the Flame script steps.
  void beginResolution(
    AnimationScript script, {
    required bool reducedMotion,
    int? waveCountOverride,
  }) {
    _comboClearTimer?.cancel();
    _haptics.cancel();
    comboCue = null;
    explosionFlash = null;
    _resetAtmosphere();
    _visualReducedMotion = reducedMotion;
    if (_generation != script.generation) {
      _clearScoreFlame();
      _scoreFlameResolution = null;
      _scoreHeatResolutionTier = 0;
    }
    _resolutionId = script.resolutionId;
    _generation = script.generation;
    _waveCount = waveCountOverride ?? script.waves.length;
    _cumulativeComboByWave = script.presentationComboByWave;
    _peakRewardCombo = _cumulativeComboByWave.isEmpty
        ? 0
        : _cumulativeComboByWave.last;
    _playedAudioKeys.clear();
    _playedHapticKeys.clear();
    _finaleArmedIdentity = '';
    _skipConfirmedPlacementCue =
        script.pendingRankedPlacement != null &&
        identical(_lastPendingPlacement, script.pendingRankedPlacement);
    if (!_skipConfirmedPlacementCue) _audio.beginResolution();
    if (reducedMotion) {
      _emitReducedMotion(script);
    }
    notifyListeners();
  }

  /// One authoritative Practice animation step. Clear impacts are the sync
  /// anchor for explosion WAV, haptic, crystal burst, and combo typography.
  void handleStep(
    AnimationStep step, {
    List<({int row, int col, Shape? shape})> clearCells = const [],
  }) {
    if (!_alive) return;
    switch (step.kind) {
      case AnimationStepKind.place:
        if (_skipConfirmedPlacementCue) return;
        _dispatch(
          const Gameplay2Event(
            kind: Gameplay2EventKind.placementAccepted,
            atMs: 0,
          ),
        );
        _playAudio(Gameplay2SfxId.place, suffix: 'place');
      case AnimationStepKind.clearWave:
        final physicalWave = step.wave ?? 1;
        final rewardCombo = _rewardComboForPhysicalWave(physicalWave);
        _dispatchClearImpact(
          physicalWave: physicalWave,
          rewardCombo: rewardCombo,
        );
        _playClearWave(physicalWave: physicalWave, rewardCombo: rewardCombo);
        explosionFlash = Gameplay2ExplosionFlash(
          cells: [
            for (final cell in clearCells)
              (row: cell.row, col: cell.col, shape: _v4Shape(cell.shape)),
          ],
          generation: _generation,
          identity: 'practice-r$_resolutionId-clear-$physicalWave',
          wave: rewardCombo.clamp(1, 6),
        );
        if (rewardCombo >= 2) {
          _raiseCombo(rewardCombo);
        }
        _noteAtmosphere(physicalWave: physicalWave, rewardCombo: rewardCombo);
        if (rewardCombo >= 4) _raiseScoreHeat(rewardCombo);
        if (_visualReducedMotion) {
          // Keep readable typography; drop traveling FX.
          explosionFlash = null;
        }
        notifyListeners();
      case AnimationStepKind.shiftWave:
        break;
      case AnimationStepKind.settle:
        if (_visualReducedMotion || comboCue == null) {
          explosionFlash = null;
        }
        _scheduleComboDecay();
        notifyListeners();
    }
  }

  /// Rejected Practice placement. Deduped by the shared audio director.
  void handleRejected() {
    if (!_alive) return;
    _playAudio(Gameplay2SfxId.reject, suffix: 'reject');
  }

  /// Authoritative Practice game completion. Finale plays once per identity.
  void handleGameEnded({required String identity}) {
    if (!_alive) return;
    if (_finaleArmedIdentity == identity) return;
    _finaleArmedIdentity = identity;
    _audio.noteTerminalPresentation(
      terminal: true,
      waveCount: _peakRewardCombo > 0 ? _peakRewardCombo : _waveCount,
      identity: identity,
    );
  }

  @override
  void dispose() {
    _alive = false;
    _comboClearTimer?.cancel();
    cancelActive(bumpGeneration: false);
    _audio.dispose();
    _haptics.dispose();
    super.dispose();
  }

  void _emitReducedMotion(AnimationScript script) {
    handleStep(AnimationStep.place(script.landing, script.placedPiece));
    final board = [
      for (final row in script.preState.cells) [for (final cell in row) cell],
    ];
    board[script.landing.row][script.landing.column] = script.placedPiece;
    for (final wave in script.waves) {
      final cells = <({int row, int col, Shape? shape})>[
        for (final c in wave.cleared)
          (row: c.row, col: c.column, shape: board[c.row][c.column]?.shape),
      ];
      handleStep(
        AnimationStep.clear(wave.wave, wave.cleared),
        clearCells: cells,
      );
      for (final c in wave.cleared) {
        board[c.row][c.column] = null;
      }
      for (final m in wave.moved) {
        board[m.from.row][m.from.column] = null;
      }
      for (final m in wave.moved) {
        board[m.to.row][m.to.column] = Piece(
          shape: m.shape,
          direction: m.direction,
        );
      }
    }
    handleStep(const AnimationStep.settle());
  }

  void _dispatch(Gameplay2Event event) {
    final key = 'h|$_resolutionId|${event.dedupeKey}';
    if (!_playedHapticKeys.add(key)) return;
    _haptics.handle(event);
  }

  /// Physical wave identity for dedupe; reward tier selects the haptic pattern.
  void _dispatchClearImpact({
    required int physicalWave,
    required int rewardCombo,
  }) {
    final key = 'h|$_resolutionId|clearImpact|$physicalWave';
    if (!_playedHapticKeys.add(key)) return;
    _haptics.emit(gameplay2WavePattern(rewardCombo.clamp(1, 6)));
  }

  void _playAudio(Gameplay2SfxId id, {required String suffix}) {
    final key = 'a|$_resolutionId|${id.name}|$suffix';
    if (!_playedAudioKeys.add(key)) return;
    _audio.play(id);
  }

  void _playClearWave({required int physicalWave, required int rewardCombo}) {
    final key = 'a|$_resolutionId|clear|$physicalWave';
    if (!_playedAudioKeys.add(key)) return;
    _audio.playClearWave(
      wave: rewardCombo.clamp(1, 6),
      totalWaves: _peakRewardCombo > 0 ? _peakRewardCombo : _waveCount,
      isFinal: _waveCount > 0 && physicalWave == _waveCount,
    );
  }

  int _rewardComboForPhysicalWave(int physicalWave) {
    final index = physicalWave - 1;
    if (index < 0 || index >= _cumulativeComboByWave.length) {
      return physicalWave;
    }
    return _cumulativeComboByWave[index];
  }

  void _resetAtmosphere() {
    _atmosphereLedger = AtmosphereLedger.empty;
    atmosphereCue = null;
  }

  /// One physical clear is one event. Headline retargets do not call this.
  void _noteAtmosphere({required int physicalWave, required int rewardCombo}) {
    final decision = decideAtmosphereEvent(
      ledger: _atmosphereLedger,
      eventKey: '$_generation|$_resolutionId|$physicalWave',
      combo: rewardCombo,
      reducedMotion: _visualReducedMotion,
    );
    if (decision == null) return;
    _atmosphereLedger = decision.ledger;
    if (decision.cue != null) atmosphereCue = decision.cue;
  }

  void _clearScoreFlame() {
    _scoreFlameTimer?.cancel();
    _scoreFlameTimer = null;
    _scoreHeatTier = 0;
  }

  void _raiseScoreHeat(int rewardCombo) {
    final identity = '$_generation|$_resolutionId';
    final tier = rewardCombo.clamp(4, 6);
    if (_scoreFlameResolution != identity) {
      _scoreFlameResolution = identity;
      _scoreHeatResolutionTier = 0;
    }
    if (tier <= _scoreHeatResolutionTier) return;
    _scoreHeatResolutionTier = tier;
    // A new lower combo must not cut short the preceding higher-tier effect.
    if (tier < _scoreHeatTier) return;
    _scoreFlameTimer?.cancel();
    _scoreHeatTier = tier;
    final serial = ++_scoreFlameSerial;
    _scoreFlameTimer = Timer(scoreFlameDuration, () {
      if (!_alive || _scoreFlameSerial != serial) return;
      _clearScoreFlame();
      notifyListeners();
    });
  }

  void _raiseCombo(int rewardCombo) {
    final current = comboCue;
    if (current != null &&
        current.generation == _generation &&
        current.resolutionId == _resolutionId &&
        rewardCombo <= current.wave) {
      return;
    }
    comboCue = Gameplay2ComboCue(
      wave: rewardCombo,
      bonusPoints: 0,
      generation: _generation,
      resolutionId: _resolutionId,
    );
  }

  void _scheduleComboDecay() {
    final heldWave = comboCue?.wave ?? 0;
    final clearGeneration = _generation;
    _comboClearTimer?.cancel();
    if (comboCue == null) return;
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
}

/// True only for a new selected offer index. Deselect and repeat taps are false.
bool gameplay2OfferSelectionAudible({
  required int? before,
  required int? after,
}) {
  return after != null && before != after;
}

/// User tray tap. Plays selection audio only after [select] changes the index.
void applyTraySelection({
  required void Function(int index) select,
  required int? Function() readSelection,
  required Gameplay2PracticeFeedbackController? feedback,
  required int index,
}) {
  final before = readSelection();
  select(index);
  feedback?.noteOfferSelection(before: before, after: readSelection());
}

V4Shape? _v4Shape(Shape? shape) => switch (shape) {
  Shape.circle => V4Shape.circle,
  Shape.diamond => V4Shape.diamond,
  Shape.triangle => V4Shape.triangle,
  null => null,
};
