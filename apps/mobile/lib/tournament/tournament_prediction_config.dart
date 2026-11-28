/// Staging-only opt-in for Tournament client prediction + command queue (PZD-57).
///
/// Default **OFF** — preserves the authoritative wait-for-POST animation path.
/// Enable on staging builds only:
/// `--dart-define=PZD_TOURNAMENT_PREDICTION=true`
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

  /// Effective flag (compile-time define, or test override).
  static bool get enabled => debugOverride ?? _compileTimeEnabled;

  /// Max unconfirmed commands including the in-flight HTTP command.
  static const int maxQueuedCommands = 3;
}
