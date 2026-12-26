import 'package:flutter/foundation.dart';

/// Approved combo-friendly Practice generation; not a build-time option.
final class PracticeComboFriendlyConfig {
  const PracticeComboFriendlyConfig._();

  @visibleForTesting
  static bool? debugOverride;

  static bool get enabled => debugOverride ?? true;
}
