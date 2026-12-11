import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_policy.dart';

/// Ranked rules this client can render, sent as `x-pzd-ranked-rules`.
///
/// A capability declaration only: the server pins the ruleset per UTC day and
/// answers `426 CLIENT_UPGRADE_REQUIRED` when the day's ruleset is not listed.
/// It never selects or alters a ruleset.
const String kClientRankedRulesHeader =
    'core-001.v3,$kTournamentDynamicFunRulesV1';

/// Default-off staging capability. A header never enables server authority.
final class TournamentCelestialConfig {
  const TournamentCelestialConfig._();

  static const _compileTimeEnabled = bool.fromEnvironment(
    'PZD_TOURNAMENT_CELESTIAL_FLOW_ENABLED',
    defaultValue: false,
  );
  static bool? debugOverride;
  static bool get enabled => debugOverride ??
      (_compileTimeEnabled &&
          DiagnosticPolicy.fromBuild() == DiagnosticEnvironment.staging);
}

String get clientRankedRulesHeader => TournamentCelestialConfig.enabled
    ? '$kClientRankedRulesHeader,$kCelestialRankedRules'
    : kClientRankedRulesHeader;

/// Authoritative board snapshot: CORE-001.v3 board plus, for the ranked
/// Dynamic Fun contract, the full adaptive-supply envelope.
final class RankedBoardSnapshot {
  const RankedBoardSnapshot(this.board, this.dynamicFun, {this.celestial});

  final GameState board;
  final TournamentDynamicFunState? dynamicFun;
  final CelestialRankedPublicBoard? celestial;

  bool get isDynamicFun => dynamicFun != null;
}

/// Parses a server `state` payload. Unknown contracts and forged envelopes
/// throw (fail closed); a legacy board parses exactly as before.
RankedBoardSnapshot parseRankedBoardState(Object? raw, {bool allowCelestial = false}) {
  if (raw is! Map) throw const FormatException('ranked_state_not_object');
  if (raw.containsKey('contract')) {
    if (raw['contract'] == kCelestialRankedRules) {
      if (!allowCelestial) throw const FormatException('celestial_capability_disabled');
      final snapshot = parseCelestialRankedPublicBoard(raw);
      return RankedBoardSnapshot(snapshot.board, null, celestial: snapshot);
    }
    if (raw['contract'] != kTournamentDynamicFunRulesV1) {
      throw const FormatException('unsupported_ranked_contract');
    }
    final envelope = parseTournamentDynamicFunState(raw);
    return RankedBoardSnapshot(envelope.board, envelope);
  }
  return RankedBoardSnapshot(parseGameState(raw), null);
}

/// Presentation resolver for an accepted ranked move.
///
/// Dynamic Fun: replays the move on the authoritative pre-move envelope so the
/// [AnimationScript] (waves, cumulative combo) is the same trace the server
/// adjudicated. Any disagreement with the authoritative post-move envelope
/// yields a non-applied result, so the caller settles to the server board
/// without cues. Legacy boards keep the CORE-001.v3 path.
MoveResult Function(GameState, Move) rankedPresentationResolver({
  required TournamentDynamicFunState? preEnvelope,
  required TournamentDynamicFunState? authoritativeEnvelope,
}) {
  if (preEnvelope == null && authoritativeEnvelope == null) return applyMove;
  return (GameState pre, Move move) {
    MoveResult mismatch() =>
        MoveUnsafe(reason: MoveSafety.invalidFinalState, state: pre);
    if (preEnvelope == null ||
        authoritativeEnvelope == null ||
        preEnvelope.board != pre) {
      return mismatch();
    }
    final outcome = applyTournamentDynamicFunMove(preEnvelope, move);
    if (outcome.result is! MoveApplied ||
        outcome.state != authoritativeEnvelope) {
      return mismatch();
    }
    return outcome.result;
  };
}