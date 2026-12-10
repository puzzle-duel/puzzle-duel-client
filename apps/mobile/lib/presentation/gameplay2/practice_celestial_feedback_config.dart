import 'package:puzzle_duel_mobile/diagnostics/diagnostic_policy.dart';

/// Staging-only activation for Celestial Impact V2 inside production Practice.
///
/// Presentation-only. Does **not** enable `core-001.v4`, `gen-001.v2`, or
/// `PZD_GAMEPLAY2_ENABLED`. Legacy Tournament series keep the legacy feedback
/// pipeline; ranked Dynamic Fun series reuse this one under the same flag.
///
/// Enable on staging builds:
/// `--dart-define=PZD_PRACTICE_CELESTIAL_FEEDBACK=true` (default)
/// **and** a staging diagnostic environment (`PZD_STAGING_BASE_URL` or
/// `PZD_DIAGNOSTIC_ENV=staging`).
///
/// Immediate rollback: `--dart-define=PZD_PRACTICE_CELESTIAL_FEEDBACK=false`.
/// Production remains OFF even if the define is accidentally supplied true.
final class PracticeCelestialFeedbackConfig {
  const PracticeCelestialFeedbackConfig._();

  static const bool _compileTimeEnabled = bool.fromEnvironment(
    'PZD_PRACTICE_CELESTIAL_FEEDBACK',
    defaultValue: true,
  );

  /// Test-only override. Production code must leave this null.
  static bool? debugOverride;

  /// Effective flag: compile-time define ∧ staging environment (or test override).
  static bool get enabled {
    if (debugOverride != null) return debugOverride!;
    if (!_compileTimeEnabled) return false;
    return DiagnosticPolicy.fromBuild() == DiagnosticEnvironment.staging;
  }
}
