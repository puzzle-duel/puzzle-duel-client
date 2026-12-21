/// PZD-71 league activation. Default OFF until owner-approved staging gate.
bool adaptiveLeagueFeatureEnabled({bool? override}) {
  return override ??
      const bool.fromEnvironment(
        'PZD_ADAPTIVE_LEAGUE_ENABLED',
        defaultValue: false,
      );
}
