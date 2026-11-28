import 'package:puzzle_duel_mobile/diagnostics/diagnostic_policy.dart';

/// Staging-only opt-in for Tournament client prediction + command queue (PZD-57).
///
/// Default **OFF** — preserves the authoritative wait-for-POST animation path.
/// Enable on staging builds only:
/// `--dart-define=PZD_TOURNAMENT_PREDICTION=true`
/// **and** a staging diagnostic environment (`PZD_STAGING_BASE_URL` or
/// `PZD_DIAGNOSTIC_ENV=staging`). Production remains OFF even if the prediction
/// define is accidentally supplied.
///
/// Practice mode never reads this flag.
final class TournamentPredictionConfig {
  const TournamentPredictionConfig._();

  static const bool _compileTimeEnabled = bool.fromEnvironment(
    'PZD_TOURNAMENT_PREDICTION',
    defaultValue: false,
  );

  /// Test-only override. Production code must leave this null.
  static bool? debugOverride;

  /// Effective flag: compile-time define ∧ staging environment (or test override).
  static bool get enabled {
    if (debugOverride != null) return debugOverride!;
    if (!_compileTimeEnabled) return false;
    return DiagnosticPolicy.fromBuild() == DiagnosticEnvironment.staging;
  }

  /// Max unconfirmed commands including the in-flight HTTP command.
  static const int maxQueuedCommands = 3;
}
