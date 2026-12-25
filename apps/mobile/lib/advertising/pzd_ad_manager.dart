import 'dart:async';
import 'dart:io';

import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../diagnostics/diagnostic_runtime.dart';
import '../diagnostics/firebase_crashlytics_adapter.dart';
import '../diagnostics/puzzle_duel_logger.dart';
import '../tournament/app_state_directory.dart';
import '../tournament/local_kv_store.dart';
import 'pzd_ad_completion_recovery.dart';
import 'pzd_ad_configuration.dart';
import 'pzd_ad_frequency_controller.dart';
import 'pzd_ad_sdk.dart';

/// One installation-level manager. Widget tests inject fake SDK + memory store;
/// real SDK construction is limited to the native entrypoint.
final class PzdAdManager extends ChangeNotifier with WidgetsBindingObserver {
  PzdAdManager({
    required this.configuration,
    required this.sdk,
    required Future<PzdAdFrequencyController> Function() frequency,
    this.adFree = false,
    this.useRemoteConfig = false,
  }) : _frequencyFactory = frequency,
       _remoteReady = !useRemoteConfig;

  static PzdAdManager? fromBuild() {
    final configuration = PzdAdConfiguration.resolve(
      platform: Platform.isIOS
          ? PzdAdPlatform.ios
          : Platform.isAndroid
          ? PzdAdPlatform.android
          : PzdAdPlatform.unsupported,
      runtimeEnvironment: const String.fromEnvironment('PZD_ENV'),
      diagnosticEnvironment: const String.fromEnvironment('PZD_DIAGNOSTIC_ENV'),
      stagingBaseUrl: const String.fromEnvironment('PZD_STAGING_BASE_URL'),
      isDebug: kDebugMode,
      isAutomatedTest: Platform.environment.containsKey('FLUTTER_TEST'),
      testAdsEnabled: const bool.fromEnvironment(
        'PZD_TEST_ADS',
        defaultValue: true,
      ),
      appEnvironment: const String.fromEnvironment('PZD_APP_ENV'),
    );
    if (configuration.environment == PzdAdEnvironment.disabled) return null;
    // The optional UAT seed is only available in a demonstrably staging
    // build; it never shares the normal installation counter or game stats.
    const seed = int.fromEnvironment('PZD_AD_UAT_SEED_COMPLETED_GAMES');
    final staging =
        const String.fromEnvironment('PZD_STAGING_BASE_URL')
            .trim()
            .isNotEmpty &&
        const String.fromEnvironment('PZD_DIAGNOSTIC_ENV') == 'staging';
    final seedEnabled = staging && seed == 9;
    final bootTime = DateTime.now().toUtc();
    return PzdAdManager(
      configuration: configuration,
      sdk: GooglePzdAdSdk(),
      frequency: () async {
        final root = await AppStateDirectory.resolve();
        final store = DirectoryKvStore(
          seedEnabled ? Directory('${root.path}/advertising-uat-seed9') : root,
        );
        final ledger = PzdAdFrequencyController(store);
        if (seedEnabled) {
          for (var i = 1; i <= 9; i++) {
            await ledger.recordCompletion(
              adCompletionDigest('uat-seed9', '$i'),
            );
          }
        } else {
          await PzdAdPracticeRecovery.reconcile(
            adStore: store,
            practiceStores: [
              DirectoryKvStore(root),
              DirectoryKvStore(
                Directory('${root.path}/staging-guests/player-a'),
              ),
              DirectoryKvStore(
                Directory('${root.path}/staging-guests/player-b'),
              ),
            ],
            ledger: ledger,
            bootTime: bootTime,
          );
        }
        return ledger;
      },
      useRemoteConfig: FirebaseDiagnostics.enabled,
    );
  }

  final PzdAdConfiguration configuration;
  final PzdAdSdk sdk;
  final Future<PzdAdFrequencyController> Function() _frequencyFactory;
  final bool useRemoteConfig;
  final bool adFree;
  Future<PzdAdFrequencyController>? _frequency;
  Future<PzdAdFrequencyController> get _ledger =>
      _frequency ??= _frequencyFactory();
  bool _disposed = false;
  bool _started = false;
  bool _foreground = true;
  bool _consent = false;
  bool _initialized = false;
  bool _initializing = false;
  bool _privacyRequired = false;
  bool _master = true;
  bool _remoteReady;
  final Map<PzdAdPlacement, bool> _flags = {
    for (final placement in PzdAdPlacement.values) placement: true,
  };
  int _generation = 0;
  int get generation => _generation;
  bool get privacyRequired => _privacyRequired;
  bool get enabled =>
      !_disposed && _foreground && _remoteReady && _master && !adFree;
  bool _loading = false;
  bool _presenting = false;
  bool _navigationBusy = false;
  int _lastEvaluatedBoundary = 0;
  PzdInterstitialHandle? _ready;
  DateTime? _loadedAt;
  DateTime? _lastLoad;
  DateTime? _lastInit;
  StreamSubscription<RemoteConfigUpdate>? _remoteSubscription;
  PzdAdCadence _cadence = const PzdAdCadence();

  void start() {
    if (_started || _disposed) return;
    _started = true;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    // Begin installation ledger recovery independently of consent and UI.
    unawaited(
      _ledger.then<void>(
        (_) {},
        onError: (Object _) {
          log('ads_ledger_unavailable', failed: true);
        },
      ),
    );
    if (useRemoteConfig) unawaited(_configureRemote());
  }

  // Keep the existing backend diagnostic contract intact. Existing typed event
  // code + fixed operation names carry ad lifecycle breadcrumbs; no SDK error
  // messages, ad IDs, completion keys, account or consent strings are logged.
  static void log(String operation, {bool failed = false}) {
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: failed ? LogLevel.warning : LogLevel.info,
          code: LogCode.adLifecycle,
          operation: operation,
          errorCode: failed ? 'AD_OPERATION_UNAVAILABLE' : null,
        ),
      ),
    );
  }

  static const _masterKey = 'pzd_ads_enabled';
  static const _keys = {
    PzdAdPlacement.homeBanner: 'pzd_ads_home_banner_enabled',
    PzdAdPlacement.homeNative: 'pzd_ads_home_native_enabled',
    PzdAdPlacement.practiceSelection: 'pzd_ads_practice_mrec_enabled',
    PzdAdPlacement.leaderboardBanner: 'pzd_ads_leaderboard_banner_enabled',
    PzdAdPlacement.tournamentResultsBanner:
        'pzd_ads_tournament_results_banner_enabled',
    PzdAdPlacement.gameInterstitial: 'pzd_ads_interstitial_enabled',
  };

  Future<void> _configureRemote() async {
    try {
      final rc = FirebaseRemoteConfig.instance;
      await rc.setDefaults({
        _masterKey: true,
        for (final key in _keys.values) key: true,
        'pzd_ads_interstitial_first_game': 10,
        'pzd_ads_interstitial_second_gap': 8,
        'pzd_ads_interstitial_recurring_gap': 6,
      });
      if (_disposed) return;
      void apply() {
        if (_disposed) return;
        bool flag(String key) {
          final value = rc.getString(key).toLowerCase().trim();
          return value == 'true' || value == '1';
        }

        final master = flag(_masterKey);
        final flags = {
          for (final entry in _keys.entries) entry.key: flag(entry.value),
        };
        updatePolicy(
          masterEnabled: master,
          flags: flags,
          cadence: PzdAdCadence.clamped(
            first: rc.getInt('pzd_ads_interstitial_first_game'),
            second: rc.getInt('pzd_ads_interstitial_second_gap'),
            recurring: rc.getInt('pzd_ads_interstitial_recurring_gap'),
          ),
        );
      }

      apply();
      _remoteSubscription = rc.onConfigUpdated.listen((_) async {
        try {
          await rc.activate();
          apply();
        } catch (_) {
          log('ads_remote_activate_failed', failed: true);
        }
      }, onError: (Object _) => log('ads_remote_stream_failed', failed: true));
      await rc.fetchAndActivate();
      apply();
    } catch (_) {
      log('ads_remote_config_failed', failed: true);
    }
  }

  /// Called by Remote Config (and injected policy tests). The local resolver
  /// is still authoritative; flags can never grant production traffic.
  void updatePolicy({
    required bool masterEnabled,
    required Map<PzdAdPlacement, bool> flags,
    required PzdAdCadence cadence,
  }) {
    if (_disposed) return;
    final changed =
        !_remoteReady || _master != masterEnabled || !mapEquals(_flags, flags);
    _remoteReady = true;
    _master = masterEnabled;
    _flags
      ..clear()
      ..addAll(flags);
    _cadence = cadence;
    if (changed) {
      _invalidate();
      _lastLoad = null;
      if (enabled) unawaited(preload());
    }
  }

  String? unitId(PzdAdPlacement placement) => !_initialized || !enabled
      ? null
      : configuration.permittedUnitId(
          placement,
          masterEnabled: _master,
          placementEnabled: _flags[placement] ?? false,
          consentAllowsRequests: _consent,
          hasAdFreeEntitlement: adFree,
          foreground: _foreground,
        );

  Future<void> initializeIfSafe(bool Function() safe) async {
    if (!enabled || _initialized || _initializing || !safe()) return;
    final last = _lastInit;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 30)) {
      return;
    }
    _lastInit = DateTime.now();
    _initializing = true;
    log('ads_consent_requested');
    try {
      _consent = await sdk.gatherConsent(() => enabled && safe());
      if (_disposed) return;
      _privacyRequired = await sdk.privacyOptionsRequired();
      if (!_consent || _disposed || !_master || !_remoteReady) return;
      log('ads_initialize_called');
      await sdk.initialize();
      if (_disposed) return;
      _initialized = true;
      log('ads_initialize_completed');
      _invalidate();
      unawaited(preload());
    } catch (_) {
      log('ads_initialize_failed', failed: true);
    } finally {
      _initializing = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> showPrivacyOptions() async {
    if (_disposed ||
        !_privacyRequired ||
        !_foreground ||
        _initializing ||
        _presenting) {
      return;
    }
    _initializing = true;
    _consent = false;
    _invalidate();
    try {
      _consent = await sdk.showPrivacyOptions();
      if (_disposed) return;
      _privacyRequired = await sdk.privacyOptionsRequired();
      if (_consent && !_initialized && enabled) {
        await sdk.initialize();
        _initialized = true;
      }
    } catch (_) {
      _consent = false;
      log('ads_privacy_failed', failed: true);
    } finally {
      _initializing = false;
      if (!_disposed) {
        _invalidate();
        unawaited(preload());
      }
    }
  }

  void _invalidate() {
    _generation++;
    _ready?.dispose();
    _ready = null;
    _loadedAt = null;
    if (!_disposed) notifyListeners();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    if (_foreground == foreground) return;
    _foreground = foreground;
    // SDK full-screen presentation itself may temporarily make the app
    // inactive. The consumed ad is never in the cache.
    _invalidate();
    if (foreground) unawaited(preload());
  }

  Future<PzdBannerHandle?> loadBanner(
    PzdAdPlacement placement,
    int width, {
    bool Function()? stillActive,
  }) async {
    final id = unitId(placement);
    if (id == null ||
        placement == PzdAdPlacement.gameInterstitial ||
        placement == PzdAdPlacement.homeNative ||
        stillActive?.call() == false) {
      return null;
    }
    final generation = _generation;
    log('ads_${placement.name}_load_called');
    try {
      final ad = await sdk.loadBanner(
        unitId: id,
        width: width,
        rectangle: placement == PzdAdPlacement.practiceSelection,
        canLoad: () =>
            !_disposed &&
            generation == _generation &&
            unitId(placement) == id &&
            stillActive?.call() != false,
        onImpression: () {
          if (!_disposed && generation == _generation) {
            log('ads_${placement.name}_impression');
          }
        },
      );
      if (_disposed ||
          generation != _generation ||
          unitId(placement) != id ||
          stillActive?.call() == false) {
        ad?.dispose();
        return null;
      }
      log(
        'ads_${placement.name}_${ad == null ? 'unavailable' : 'loaded'}',
        failed: ad == null,
      );
      return ad;
    } catch (_) {
      log('ads_${placement.name}_load_failed', failed: true);
      return null;
    }
  }

  Future<PzdNativeHandle?> loadNative({
    required String attributionLabel,
    bool Function()? stillActive,
  }) async {
    const placement = PzdAdPlacement.homeNative;
    final id = unitId(placement);
    if (id == null || stillActive?.call() == false) return null;
    final generation = _generation;
    log('ads_${placement.name}_load_called');
    try {
      final ad = await sdk.loadNative(
        unitId: id,
        attributionLabel: attributionLabel,
        canLoad: () =>
            !_disposed &&
            generation == _generation &&
            unitId(placement) == id &&
            stillActive?.call() != false,
        onImpression: () {
          if (!_disposed && generation == _generation) {
            log('ads_${placement.name}_impression');
          }
        },
      );
      if (_disposed ||
          generation != _generation ||
          unitId(placement) != id ||
          stillActive?.call() == false) {
        ad?.dispose();
        return null;
      }
      log(
        'ads_${placement.name}_${ad == null ? 'unavailable' : 'loaded'}',
        failed: ad == null,
      );
      return ad;
    } catch (_) {
      log('ads_${placement.name}_load_failed', failed: true);
      return null;
    }
  }

  /// The identifier is hashed locally and is never emitted to diagnostics.
  Future<int?> recordCompletion(String domain, String identity) async {
    if (_disposed || identity.isEmpty) return null;
    try {
      final digest = adCompletionDigest(domain, identity);
      final ledger = await _ledger;
      final result = await ledger.recordCompletion(digest);
      log(
        result == null ? 'ads_completion_ignored' : 'ads_completion_recorded',
      );
      if (result != null) {
        final state = await ledger.snapshot(cadence: _cadence);
        if (state != null) {
          log(
            'ads_games_${state.completedGames}_stage_${state.stage}_next_${state.nextEligible}',
          );
        }
      }
      unawaited(preload());
      return result;
    } catch (_) {
      log('ads_completion_failed', failed: true);
      return null;
    }
  }

  Future<int?> recordWomboCompletion(String identity) async {
    if (_disposed || identity.isEmpty) return null;
    try {
      final digest = adCompletionDigest('wombo', identity);
      final ledger = await _ledger;
      final result = await ledger.recordWomboCompletion(digest);
      log(
        result == null
            ? 'ads_wombo_completion_ignored'
            : 'ads_wombo_completion_recorded',
      );
      unawaited(preload());
      return result;
    } catch (_) {
      log('ads_wombo_completion_failed', failed: true);
      return null;
    }
  }

  Future<void> preload() async {
    final id = unitId(PzdAdPlacement.gameInterstitial);
    if (id == null || _loading || _presenting) return;
    final now = DateTime.now();
    if (_ready != null &&
        _loadedAt != null &&
        now.difference(_loadedAt!) < const Duration(minutes: 45)) {
      return;
    }
    _ready?.dispose();
    _ready = null;
    if (_lastLoad != null &&
        now.difference(_lastLoad!) < const Duration(seconds: 30)) {
      return;
    }
    _lastLoad = now;
    _loading = true;
    final generation = _generation;
    try {
      final ledger = await _ledger;
      final snapshot = await ledger.snapshot(cadence: _cadence);
      if (snapshot == null ||
          snapshot.completedGames + 2 < snapshot.nextEligible ||
          generation != _generation ||
          unitId(PzdAdPlacement.gameInterstitial) != id) {
        // Being too early is not an SDK load attempt.
        _lastLoad = null;
        return;
      }
      log('ads_interstitial_preload_called');
      final ad = await sdk.loadInterstitial(id);
      if (_disposed ||
          generation != _generation ||
          unitId(PzdAdPlacement.gameInterstitial) != id) {
        ad?.dispose();
        return;
      }
      _ready = ad;
      _loadedAt = ad == null ? null : DateTime.now();
      log(
        ad == null ? 'ads_interstitial_unavailable' : 'ads_interstitial_ready',
        failed: ad == null,
      );
    } catch (_) {
      log('ads_interstitial_preload_failed', failed: true);
    } finally {
      _loading = false;
    }
  }

  /// Only called from the actual result screen's user-initiated action.
  /// No-fill returns immediately. Once an ad is reserved, repeat taps are
  /// ignored until the SDK dismisses/fails and the original action runs.
  Future<void> continueAfterResult({
    required int? boundary,
    required bool Function() stillCurrent,
    bool Function()? safeToPresent,
    required FutureOr<void> Function() action,
  }) async {
    if (_navigationBusy || _disposed || !stillCurrent()) return;
    _navigationBusy = true;
    // Evaluate each new game boundary at most once even on no-fill or when
    // returning from a pushed Practice route to the same Tournament results.
    // Persisted eligibility remains pending for a later unique completion.
    final candidate = boundary != null && boundary > _lastEvaluatedBoundary
        ? boundary
        : null;
    if (candidate != null) _lastEvaluatedBoundary = candidate;
    var actionStarted = false;
    Future<void> continueOnce() async {
      if (actionStarted || !stillCurrent()) return;
      actionStarted = true;
      await action();
    }

    try {
      final id = unitId(PzdAdPlacement.gameInterstitial);
      final ad = _ready;
      if (candidate == null ||
          id == null ||
          ad == null ||
          safeToPresent?.call() == false ||
          _loadedAt == null ||
          DateTime.now().difference(_loadedAt!) >=
              const Duration(minutes: 45)) {
        log('ads_interstitial_skipped');
        await continueOnce();
        unawaited(preload());
        return;
      }
      final generation = _generation;
      final ledger = await _ledger;
      final reserved = await ledger.reservePresentation(
        candidate,
        cadence: _cadence,
      );
      if (!reserved) {
        await continueOnce();
        return;
      }
      if (!stillCurrent() ||
          safeToPresent?.call() == false ||
          generation != _generation ||
          unitId(PzdAdPlacement.gameInterstitial) != id ||
          !identical(_ready, ad)) {
        await ledger.failPresentation(candidate);
        await continueOnce();
        return;
      }
      _ready = null;
      _presenting = true;
      Future<bool>? confirmed;
      try {
        log('ads_interstitial_show_called');
        await ad.show(
          onShown: () {
            confirmed ??= ledger.confirmPresentation(candidate);
            log('ads_interstitial_shown');
          },
        );
      } catch (_) {
        log('ads_interstitial_show_failed', failed: true);
      } finally {
        ad.dispose();
        _presenting = false;
        if (confirmed != null) {
          await confirmed;
          log('ads_interstitial_dismissed');
        } else {
          await ledger.failPresentation(candidate);
          log('ads_interstitial_show_failed', failed: true);
        }
      }
      await continueOnce();
      unawaited(preload());
    } catch (_) {
      // Storage/SDK failure must fail open. If the original action itself
      // failed, do not invoke it a second time.
      log('ads_result_continuation_failed', failed: true);
      if (!actionStarted) {
        try {
          await continueOnce();
        } catch (_) {
          log('ads_navigation_failed', failed: true);
        }
      }
    } finally {
      _navigationBusy = false;
    }
  }

  Future<void> continueAfterWomboResult({
    required int? boundary,
    required bool Function() stillCurrent,
    required FutureOr<void> Function() action,
  }) async {
    if (_navigationBusy || _disposed || !stillCurrent()) return;
    _navigationBusy = true;
    var actionStarted = false;
    Future<void> continueOnce() async {
      if (actionStarted || !stillCurrent()) return;
      actionStarted = true;
      await action();
    }

    try {
      final id = unitId(PzdAdPlacement.gameInterstitial);
      final ad = _ready;
      final ledger = await _ledger;
      final snap = await ledger.womboSnapshot();
      if (boundary == null ||
          snap == null ||
          !snap.eligible ||
          id == null ||
          ad == null ||
          _loadedAt == null ||
          DateTime.now().difference(_loadedAt!) >=
              const Duration(minutes: 45)) {
        log('ads_wombo_interstitial_skipped');
        await continueOnce();
        unawaited(preload());
        return;
      }
      final reserved = await ledger.reserveWomboPresentation(boundary);
      if (!reserved) {
        await continueOnce();
        return;
      }
      _ready = null;
      _presenting = true;
      Future<bool>? confirmed;
      try {
        await ad.show(
          onShown: () {
            confirmed ??= ledger.confirmWomboPresentation(boundary);
          },
        );
      } catch (_) {
        log('ads_wombo_interstitial_show_failed', failed: true);
      } finally {
        ad.dispose();
        _presenting = false;
        if (confirmed != null) {
          await confirmed;
        } else {
          await ledger.failWomboPresentation(boundary);
        }
      }
      await continueOnce();
      unawaited(preload());
    } catch (_) {
      log('ads_wombo_result_continuation_failed', failed: true);
      if (!actionStarted) {
        try {
          await continueOnce();
        } catch (_) {}
      }
    } finally {
      _navigationBusy = false;
    }
  }

  @override
  void dispose() {
    _disposed = true;
    if (_started) WidgetsBinding.instance.removeObserver(this);
    unawaited(_remoteSubscription?.cancel());
    _invalidate();
    super.dispose();
  }
}

final class PzdAdScope extends InheritedNotifier<PzdAdManager> {
  const PzdAdScope({
    super.key,
    required PzdAdManager? manager,
    required super.child,
  }) : super(notifier: manager);

  static PzdAdManager? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PzdAdScope>()?.notifier;
}
