/// Advertising policy boundary for PZD-32/33/44. No SDK calls live here.
/// Production is deliberately locked until a separately reviewed activation.
enum PzdAdPlacement {
  homeBanner,
  homeNative,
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
  /// iOS `PZD_APP_ENV=staging` is test-only in debug, profile and release.
  /// Production IDs are preserved below and never returned while production
  /// serving remains locked. Remote Config cannot grant a production unit ID.
  static PzdAdConfiguration resolve({
    required PzdAdPlatform platform,
    required String runtimeEnvironment,
    required String diagnosticEnvironment,
    required String stagingBaseUrl,
    required bool isDebug,
    required bool isAutomatedTest,
    required bool testAdsEnabled,
    String appEnvironment = '',
  }) {
    final iosStagingFlavor =
        platform == PzdAdPlatform.ios && appEnvironment == 'staging';
    final staging =
        iosStagingFlavor ||
        stagingBaseUrl.trim().isNotEmpty ||
        diagnosticEnvironment == 'staging' ||
        runtimeEnvironment == 'staging';
    final local =
        isDebug &&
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
  static const testPublisher = 'ca-app-pub-3940256099942544';
  static const productionPublisher = 'ca-app-pub-2182941611607413';
  static const stagingIosAppId = 'ca-app-pub-3940256099942544~1458002511';
  static const productionIosAppId = 'ca-app-pub-2182941611607413~3570781475';
  static const productionAndroidAppId =
      'ca-app-pub-2182941611607413~9118621627';
  static const stagingAndroidAppId = 'ca-app-pub-3940256099942544~3347511713';
  static const _publisher = testPublisher;

  /// Owner-provided production units. Runtime serving stays locked; these
  /// values are preserved so a missing staging config cannot fall back to them.
  static const productionIosUnits = <PzdAdPlacement, String>{
    PzdAdPlacement.homeBanner: 'ca-app-pub-2182941611607413/4444879449',
    PzdAdPlacement.homeNative: 'ca-app-pub-2182941611607413/2790609310',
    PzdAdPlacement.practiceSelection: 'ca-app-pub-2182941611607413/9038730574',
    PzdAdPlacement.leaderboardBanner: 'ca-app-pub-2182941611607413/6120602396',
    PzdAdPlacement.tournamentResultsBanner:
        'ca-app-pub-2182941611607413/2488092101',
    PzdAdPlacement.gameInterstitial: 'ca-app-pub-2182941611607413/8555194046',
  };

  /// Owner-provided Android production units. Runtime serving stays locked.
  static const productionAndroidUnits = <PzdAdPlacement, String>{
    PzdAdPlacement.homeBanner: 'ca-app-pub-2182941611607413/8655587193',
    PzdAdPlacement.homeNative: 'ca-app-pub-2182941611607413/8771216817',
    PzdAdPlacement.practiceSelection: 'ca-app-pub-2182941611607413/9552193904',
    PzdAdPlacement.leaderboardBanner: 'ca-app-pub-2182941611607413/6029423853',
    PzdAdPlacement.tournamentResultsBanner:
        'ca-app-pub-2182941611607413/9469654619',
    PzdAdPlacement.gameInterstitial: 'ca-app-pub-2182941611607413/2149567799',
  };

  String? unitId(PzdAdPlacement placement) {
    if (environment != PzdAdEnvironment.testOnly) return null;
    final suffix = switch ((platform, placement)) {
      (PzdAdPlatform.ios, PzdAdPlacement.homeBanner) ||
      (PzdAdPlatform.ios, PzdAdPlacement.leaderboardBanner) ||
      (
        PzdAdPlatform.ios,
        PzdAdPlacement.tournamentResultsBanner,
      ) => '2435281174',
      (PzdAdPlatform.ios, PzdAdPlacement.homeNative) => '3986624511',
      (PzdAdPlatform.ios, PzdAdPlacement.practiceSelection) => '2934735716',
      (PzdAdPlatform.ios, PzdAdPlacement.gameInterstitial) => '4411468910',
      (PzdAdPlatform.android, PzdAdPlacement.homeBanner) ||
      (PzdAdPlatform.android, PzdAdPlacement.leaderboardBanner) ||
      (
        PzdAdPlatform.android,
        PzdAdPlacement.tournamentResultsBanner,
      ) => '9214589741',
      (PzdAdPlatform.android, PzdAdPlacement.homeNative) => '2247696110',
      (PzdAdPlatform.android, PzdAdPlacement.practiceSelection) => '6300978111',
      (PzdAdPlatform.android, PzdAdPlacement.gameInterstitial) => '1033173712',
      (PzdAdPlatform.unsupported, _) => null,
    };
    if (suffix == null) return null;
    final unitId = '$_publisher/$suffix';
    // Fail closed: test-only traffic must never emit a production publisher ID.
    if (unitId.startsWith('$productionPublisher/')) return null;
    return unitId;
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
