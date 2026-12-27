import 'package:flutter/foundation.dart';

/// Approved gameplay feedback is part of the product in every build.
final class PracticeCelestialFeedbackConfig {
  const PracticeCelestialFeedbackConfig._();

  @visibleForTesting
  static bool? debugOverride;

  static bool get enabled => debugOverride ?? true;
}
