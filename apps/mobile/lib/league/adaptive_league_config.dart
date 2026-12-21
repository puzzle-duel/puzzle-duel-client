import 'package:flutter/foundation.dart';

/// PZD-71 league activation. Default OFF until owner-approved staging gate.
@visibleForTesting
bool? debugAdaptiveLeagueEnabledOverride;

bool adaptiveLeagueFeatureEnabled({bool? override}) {
  return override ??
      debugAdaptiveLeagueEnabledOverride ??
      const bool.fromEnvironment(
        'PZD_ADAPTIVE_LEAGUE_ENABLED',
        defaultValue: false,
      );
}
