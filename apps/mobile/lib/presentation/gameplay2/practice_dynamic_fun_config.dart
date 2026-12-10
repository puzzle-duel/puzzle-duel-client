import 'package:puzzle_duel_mobile/diagnostics/diagnostic_policy.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_combo_friendly_config.dart';

/// Staging-only activation for Phase 1B Dynamic Fun Director (candidate E).
///
/// Requires [PracticeComboFriendlyConfig.enabled]. When this flag is false but
/// combo-friendly Practice remains enabled, staging rolls back to candidate C
/// (`gen-001.practice-combo.adaptive.v1`).
///
/// Enable on staging UAT builds (default true):
/// `--dart-define=PZD_PRACTICE_DYNAMIC_FUN_ENABLED=true`
///
/// Rollback to candidate C:
/// `--dart-define=PZD_PRACTICE_DYNAMIC_FUN_ENABLED=false`
///
/// Rollback to legacy Practice:
/// `--dart-define=PZD_PRACTICE_COMBO_FRIENDLY_ENABLED=false`
///
/// Production remains OFF even if defines are accidentally true.
final class PracticeDynamicFunConfig {
  const PracticeDynamicFunConfig._();

  static const bool _compileTimeEnabled = bool.fromEnvironment(
    'PZD_PRACTICE_DYNAMIC_FUN_ENABLED',
    defaultValue: true,
  );

  /// Test-only override. Production code must leave this null.
  static bool? debugOverride;

  /// Effective flag: compile-time define ∧ staging ∧ combo-friendly parent.
  static bool get enabled {
    if (debugOverride != null) {
      return debugOverride! && PracticeComboFriendlyConfig.enabled;
    }
    if (!_compileTimeEnabled) return false;
    if (DiagnosticPolicy.fromBuild() != DiagnosticEnvironment.staging) {
      return false;
    }
    return PracticeComboFriendlyConfig.enabled;
  }
}
