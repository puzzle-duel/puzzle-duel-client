import 'package:puzzle_duel_mobile/diagnostics/diagnostic_policy.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_dynamic_fun_config.dart';

/// Explicit opt-in for the experimental Practice engine. Never ranked.
abstract final class PracticeCelestialFlowConfig {
  static const _requested = bool.fromEnvironment(
    'PZD_PRACTICE_CELESTIAL_FLOW_ENABLED',
    defaultValue: false,
  );

  static bool get enabled =>
      _requested &&
      DiagnosticPolicy.fromBuild() == DiagnosticEnvironment.staging &&
      PracticeDynamicFunConfig.enabled;
}
