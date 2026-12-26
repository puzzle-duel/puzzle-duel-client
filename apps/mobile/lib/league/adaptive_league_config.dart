import 'package:flutter/foundation.dart';

/// Owner-approved league is part of the 0.0.10 product, not a build option.
@visibleForTesting
bool? debugAdaptiveLeagueEnabledOverride;

bool adaptiveLeagueFeatureEnabled({bool? override}) {
  return override ?? debugAdaptiveLeagueEnabledOverride ?? true;
}
