import 'package:flutter/foundation.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_combo_friendly_config.dart';

/// Approved Dynamic Fun Director; the dependency remains for legacy tests.
final class PracticeDynamicFunConfig {
  const PracticeDynamicFunConfig._();

  @visibleForTesting
  static bool? debugOverride;

  static bool get enabled =>
      (debugOverride ?? true) && PracticeComboFriendlyConfig.enabled;
}
