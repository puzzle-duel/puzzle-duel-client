import 'package:puzzle_duel_mobile/diagnostics/diagnostic_policy.dart';

/// Staging-only activation for Phase 1B combo-friendly Practice generation.
///
/// Independent of [PracticeCelestialFeedbackConfig]. Does **not** enable
/// specials, bonus moves, Tournament, or `PZD_GAMEPLAY2_ENABLED`.
///
/// When enabled with `PracticeDynamicFunConfig`, staging Practice uses
/// candidate E (Dynamic Fun Director). With Dynamic Fun disabled, Practice
/// rolls back to adaptive candidate C.
///
/// Enable on staging UAT builds:
/// `--dart-define=PZD_PRACTICE_COMBO_FRIENDLY_ENABLED=true` (default true)
/// **and** a staging diagnostic environment.
///
/// Immediate rollback to legacy Practice:
/// `--dart-define=PZD_PRACTICE_COMBO_FRIENDLY_ENABLED=false`.
/// Production remains OFF even if the define is accidentally true.
final class PracticeComboFriendlyConfig {
  const PracticeComboFriendlyConfig._();

  static const bool _compileTimeEnabled = bool.fromEnvironment(
    'PZD_PRACTICE_COMBO_FRIENDLY_ENABLED',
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
