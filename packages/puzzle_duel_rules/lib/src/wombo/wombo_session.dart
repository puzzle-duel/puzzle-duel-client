part of '../../puzzle_duel_rules.dart';

final class WomboPlayState {
  WomboPlayState({
    required this.seed,
    required this.profile,
    required this.board,
    required this.bonusMovesGranted,
    required this.bestWaveCount,
  });

  final int seed;
  final WomboGeneratorProfile profile;
  final WomboCoreState board;
  final int bonusMovesGranted;
  final int bestWaveCount;

  int get movesRemaining {
    final limit = board.moveLimit;
    if (limit == null) return 0;
    final left = limit - board.turnsUsed;
    return left < 0 ? 0 : left;
  }
}

sealed class WomboPlayMoveResult {
  const WomboPlayMoveResult();
}

final class WomboPlayMoveApplied extends WomboPlayMoveResult {
  const WomboPlayMoveApplied({
    required this.play,
    required this.core,
    required this.bonusMovesAwarded,
    required this.comboLevel,
  });

  final WomboPlayState play;
  final WomboMoveApplied core;
  final int bonusMovesAwarded;
  final String comboLevel;
}

final class WomboPlayMoveRejected extends WomboPlayMoveResult {
  const WomboPlayMoveRejected(this.core);
  final WomboMoveRejected core;
}

final class WomboPlayMoveUnsafe extends WomboPlayMoveResult {
  const WomboPlayMoveUnsafe(this.core);
  final WomboMoveUnsafe core;
}

WomboPlayState startWomboPlay(
  int seed, {
  WomboGeneratorProfile profile = WomboPlayableCandidate.defaultProfile,
}) {
  final generated = generateWomboChallenge(seed, profile: profile);
  switch (generated) {
    case WomboGenerated(:final challenge):
      return WomboPlayState(
        seed: seed,
        profile: profile,
        board: challenge.state,
        bonusMovesGranted: 0,
        bestWaveCount: 0,
      );
    case WomboGenerationFailed(:final reason):
      throw StateError('Wombo generation failed: $reason');
  }
}

/// Applies one player move through the Phase 1 resolver, then awards bonus moves.
WomboPlayMoveResult applyWomboPlayMove(WomboPlayState play, Move move) {
  final result = applyWomboCoreMove(play.board, move);
  switch (result) {
    case WomboMoveRejected():
      return WomboPlayMoveRejected(result);
    case WomboMoveUnsafe():
      return WomboPlayMoveUnsafe(result);
    case final WomboMoveApplied applied:
      final bonus = WomboPlayableCandidate.bonusMovesForWaves(
        applied.waveCount,
        play.board.config,
      );
      final previousLimit =
          play.board.moveLimit ?? applied.finalState.turnsUsed;
      final nextLimit = previousLimit + bonus;
      final endedByBudget = applied.finalState.turnsUsed >= nextLimit;
      final reopened = WomboCoreState(
        cells: applied.finalState.cells,
        blocked: applied.finalState.blocked,
        offers: applied.finalState.offers,
        futurePieces: applied.finalState.futurePieces,
        turnsUsed: applied.finalState.turnsUsed,
        score: applied.finalState.score,
        status: GameStatus.inProgress,
        moveLimit: nextLimit,
        config: applied.finalState.config,
      );
      final noLegal = !_womboHasLegalPlacement(reopened);
      final ended = endedByBudget || noLegal;
      final board = WomboCoreState(
        cells: reopened.cells,
        blocked: reopened.blocked,
        offers: reopened.offers,
        futurePieces: reopened.futurePieces,
        turnsUsed: reopened.turnsUsed,
        score: reopened.score,
        status: ended ? GameStatus.ended : GameStatus.inProgress,
        moveLimit: nextLimit,
        config: reopened.config,
      );
      final best = applied.waveCount > play.bestWaveCount
          ? applied.waveCount
          : play.bestWaveCount;
      return WomboPlayMoveApplied(
        play: WomboPlayState(
          seed: play.seed,
          profile: play.profile,
          board: board,
          bonusMovesGranted: play.bonusMovesGranted + bonus,
          bestWaveCount: best,
        ),
        core: applied,
        bonusMovesAwarded: bonus,
        comboLevel: WomboPlayableCandidate.comboLevel(applied.waveCount),
      );
  }
}

final class WomboReplayResult {
  const WomboReplayResult({
    required this.ok,
    required this.play,
    required this.reason,
  });

  final bool ok;
  final WomboPlayState play;
  final String? reason;
}

WomboReplayResult replayWomboMoves(
  int seed,
  List<Move> moves, {
  WomboGeneratorProfile profile = WomboPlayableCandidate.defaultProfile,
}) {
  var play = startWomboPlay(seed, profile: profile);
  for (final move in moves) {
    if (play.board.status == GameStatus.ended) {
      return WomboReplayResult(ok: false, play: play, reason: 'game_ended');
    }
    final applied = applyWomboPlayMove(play, move);
    switch (applied) {
      case WomboPlayMoveApplied(play: final next):
        play = next;
      case WomboPlayMoveRejected(:final core):
        return WomboReplayResult(ok: false, play: play, reason: core.code.wire);
      case WomboPlayMoveUnsafe(:final core):
        return WomboReplayResult(
          ok: false,
          play: play,
          reason: core.reason.name,
        );
    }
  }
  return WomboReplayResult(ok: true, play: play, reason: null);
}


/// Structural carrier for shared mobile presentation only. Never serialize as
/// a ranked/Practice state or run applyMove on this carrier. Wombo may contain
/// legal three-runs and uses its own ruleset, score and move budget.
GameState womboPresentationBoard(WomboCoreState board) => GameState._(
  rulesVersion: RulesVersion.core001V3,
  boardSize: board.boardSize,
  moveLimit: board.moveLimit!,
  blocked: board.blocked,
  cells: board.cells,
  offers: board.offers,
  futurePieces: const [],
  turnsUsed: board.turnsUsed,
  score: board.score,
  status: board.status,
);

/// Projects the actual Wombo event trace to the common animation contract.
MoveApplied womboPresentationMove(WomboPlayMoveApplied outcome) => MoveApplied(
  landing: outcome.core.landing,
  turnsUsed: outcome.core.turnsUsed,
  scoreDelta: outcome.core.scoreDelta,
  waves: [
    for (final wave in outcome.core.waves)
      WaveResult(
        wave: wave.waveIndex,
        cleared: wave.clearedCells,
        scoreDelta: wave.scoreDelta,
        moved: wave.movedPieces,
        matchGroupCount: wave.matchedGroups.length,
      ),
  ],
  finalState: womboPresentationBoard(outcome.play.board),
);
