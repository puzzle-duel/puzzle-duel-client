part of '../../puzzle_duel_rules.dart';

/// Ruleset selector. Tournament and Practice keep [applyMove].
enum GameplayEngine { core001, womboCoreV1 }

sealed class GameplayDispatchResult {
  const GameplayDispatchResult();
}

final class Core001Dispatch extends GameplayDispatchResult {
  const Core001Dispatch(this.result);
  final MoveResult result;
}

final class WomboCoreDispatch extends GameplayDispatchResult {
  const WomboCoreDispatch(this.result);
  final WomboMoveResult result;
}

/// Wombo-only dispatch. [GameplayEngine.core001] always calls [applyMove].
GameplayDispatchResult dispatchGameplayMove({
  required GameplayEngine engine,
  GameState? coreState,
  WomboCoreState? womboState,
  required Move move,
}) {
  switch (engine) {
    case GameplayEngine.core001:
      if (coreState == null) {
        throw ArgumentError('CORE-001 dispatch requires a GameState');
      }
      return Core001Dispatch(applyMove(coreState, move));
    case GameplayEngine.womboCoreV1:
      if (womboState == null) {
        throw ArgumentError('Wombo dispatch requires a WomboCoreState');
      }
      if (womboState.config.rulesetId != kWomboRulesetId) {
        throw ArgumentError('Wombo dispatch requires $kWomboRulesetId');
      }
      return WomboCoreDispatch(applyWomboCoreMove(womboState, move));
  }
}
