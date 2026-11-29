/// Advertising policy boundary for PZD-32/33/44. No SDK calls live here.
/// Production is deliberately locked until a separately reviewed activation.
enum PzdAdPlacement {
  homeBanner,
  practiceSelection,
  leaderboardBanner,
  tournamentResultsBanner,
  gameInterstitial,
}

enum PzdAdPlatform { ios, android, unsupported }

enum PzdAdEnvironment { disabled, testOnly }

final class PzdAdConfiguration {
  const PzdAdConfiguration._(this.environment, this.platform);

  final PzdAdEnvironment environment;
  final PzdAdPlatform platform;

  /// Staging indicators have priority over any claimed production environment.
  /// An explicit opt-in is required even in debug. Unknown release builds and
  /// automated tests never resolve any network-capable advertisement ID.
  static PzdAdConfiguration resolve({
    required PzdAdPlatform platform,
    required String runtimeEnvironment,
    required String diagnosticEnvironment,
    required String stagingBaseUrl,
    required bool isDebug,
    required bool isAutomatedTest,
    required bool testAdsEnabled,
  }) {
    final staging =
        stagingBaseUrl.trim().isNotEmpty ||
        diagnosticEnvironment == 'staging' ||
        runtimeEnvironment == 'staging';
    final local = isDebug &&
        (runtimeEnvironment.isEmpty ||
            runtimeEnvironment == 'development' ||
            runtimeEnvironment == 'local');
    return PzdAdConfiguration._(
      !isAutomatedTest &&
              testAdsEnabled &&
              platform != PzdAdPlatform.unsupported &&
              (staging || local)
          ? PzdAdEnvironment.testOnly
          : PzdAdEnvironment.disabled,
      platform,
    );
  }

  // Google demo units, verified 2026-11-29. Fixed-size banner is used for MREC.
  // https://developers.google.com/admob/android/test-ads
  // https://developers.google.com/admob/ios/test-ads
  static const _publisher = 'ca-app-pub-3940256099942544';

  String? unitId(PzdAdPlacement placement) {
    if (environment != PzdAdEnvironment.testOnly) return null;
    final suffix = switch ((platform, placement)) {
      (PzdAdPlatform.ios, PzdAdPlacement.homeBanner) ||
      (PzdAdPlatform.ios, PzdAdPlacement.leaderboardBanner) ||
      (PzdAdPlatform.ios, PzdAdPlacement.tournamentResultsBanner) => '2435281174',
      (PzdAdPlatform.ios, PzdAdPlacement.practiceSelection) => '2934735716',
      (PzdAdPlatform.ios, PzdAdPlacement.gameInterstitial) => '4411468910',
      (PzdAdPlatform.android, PzdAdPlacement.homeBanner) ||
      (PzdAdPlatform.android, PzdAdPlacement.leaderboardBanner) ||
      (PzdAdPlatform.android, PzdAdPlacement.tournamentResultsBanner) => '9214589741',
      (PzdAdPlatform.android, PzdAdPlacement.practiceSelection) => '6300978111',
      (PzdAdPlatform.android, PzdAdPlacement.gameInterstitial) => '1033173712',
      (PzdAdPlatform.unsupported, _) => null,
    };
    return suffix == null ? null : '$_publisher/$suffix';
  }

  /// Remote flags can only narrow the locally resolved environment.
  String? permittedUnitId(
    PzdAdPlacement placement, {
    required bool masterEnabled,
    required bool placementEnabled,
    required bool consentAllowsRequests,
    required bool hasAdFreeEntitlement,
    required bool foreground,
  }) {
    if (!masterEnabled ||
        !placementEnabled ||
        !consentAllowsRequests ||
        hasAdFreeEntitlement ||
        !foreground) {
      return null;
    }
    return unitId(placement);
  }
}
