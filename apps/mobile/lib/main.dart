import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/app/app_environment.dart';
import 'package:puzzle_duel_mobile/diagnostics/crash_reporter.dart';
import 'package:puzzle_duel_mobile/diagnostics/firebase_crashlytics_adapter.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/app/portrait_lock.dart';
import 'package:puzzle_duel_mobile/tournament/auth_coordinator.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';
import 'package:puzzle_duel_mobile/tournament/guest_auth.dart';
import 'package:puzzle_duel_mobile/tournament/guest_secure_store.dart';
import 'package:puzzle_duel_mobile/tournament/guest_session_recovery.dart';
import 'package:puzzle_duel_mobile/tournament/platform_provider_sign_in.dart';
import 'package:puzzle_duel_mobile/tournament/provider_auth.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_cloud_flow.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_fusion_splash.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';

Future<void> _holdSplashThenCloseClouds() async {
  await CelestialFusionSplashGate.instance.finishForHandoff();
  final reduceMotion = WidgetsBinding
      .instance
      .platformDispatcher
      .accessibilityFeatures
      .reduceMotion;
  await CelestialStartupController.instance.closeClouds(
    reduceMotion: reduceMotion,
  );
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Render a native Flutter frame immediately, before Firebase/network auth.
  // A cold launch must never sit on a black screen while HTTPS times out.
  runApp(const StagingStartupLoadingScreen());
  final CrashReporter crashReporter;
  try {
    crashReporter = await FirebaseDiagnostics.initialize();
  } on Exception {
    // Never strand the device on a loading screen if native Firebase fails.
    await _holdSplashThenCloseClouds();
    CelestialStartupController.instance.showError(
      const StagingStartupErrorScreen('FIREBASE_STARTUP_UNAVAILABLE'),
    );
    return;
  }
  final crashHandler = DiagnosticCrashHandler(
    logger: DiagnosticRuntime.logger,
    reporter: crashReporter,
  );
  final previousFlutterHandler = FlutterError.onError;
  FlutterError.onError = (details) {
    previousFlutterHandler?.call(details);
    unawaited(
      crashHandler.capture(
        details.exception,
        details.stack ?? StackTrace.empty,
        fatal: true,
      ),
    );
  };
  final previousPlatformHandler = PlatformDispatcher.instance.onError;
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(crashHandler.capture(error, stack, fatal: true));
    return previousPlatformHandler?.call(error, stack) ?? false;
  };
  unawaited(
    DiagnosticRuntime.logger.log(
      LogEvent(
        level: LogLevel.info,
        code: LogCode.applicationStarted,
        operation: 'app_bootstrap',
      ),
    ),
  );
  await lockPortraitOrientation();
  // Staging release entrypoint: the tournament shell is the only application.
  // Never route to the legacy offline difficulty menu, even with missing flags.
  final isolationError = AppEnvironmentGuard.validateStartupFromBuild();
  if (isolationError != null) {
    await _holdSplashThenCloseClouds();
    CelestialStartupController.instance.showError(
      StagingStartupErrorScreen(isolationError),
    );
    return;
  }
  const staging = String.fromEnvironment('PZD_STAGING_BASE_URL');
  if (staging.isEmpty) {
    await _holdSplashThenCloseClouds();
    CelestialStartupController.instance.showError(
      const StagingStartupErrorScreen('STAGING_BASE_URL_MISSING'),
    );
    return;
  }
  if (staging.isNotEmpty) {
    try {
      // Explicit UAT selection, independent of Git worktree and iOS bundle ID.
      // Legacy remains the default so existing Player B tokens are not moved.
      const guestSlot = String.fromEnvironment(
        'PZD_STAGING_GUEST_SLOT',
        defaultValue: 'legacy',
      );
      final slot = StagingGuestSlot.parse(guestSlot);
      final auth = GuestAuthClient(
        origin: staging,
        credentials: SecureGuestCredentialStore(slot: slot),
      );
      final providers = ProviderAuthClient(origin: staging);
      final coordinator = AuthCoordinator(
        session: auth,
        providers: providers,
        signIn: PlatformProviderSignIn(),
      );
      Future<String> liveAccessToken() async =>
          (await auth.authenticate(allowGuestCreate: false)).accessToken;
      try {
        // Auth stays in flight while splash holds 1500 ms and clouds close.
        final accessFuture = auth.authenticate();
        await _holdSplashThenCloseClouds();
        final access = await accessFuture;
        await runTournamentUatApp(
          UatConfig(
            baseUrl: staging,
            bearer: access.accessToken,
            playerLabel: access.isVerified ? 'Verified' : 'Guest',
            stagingSessionBinding: access.sessionVaultBinding,
          ),
          api: UatApi(
            baseUrl: UatApi.apiOrigin(staging),
            bearer: access.accessToken,
            accessTokenProvider: () async =>
                (await auth.authenticate()).accessToken,
          ),
          stagingGuestSlot: guestSlot,
          sessionAuth: auth,
          authCoordinator: coordinator,
          crashReporter: crashReporter,
          cloudHandoff: true,
        );
      } on GuestAuthException catch (error) {
        if (!CelestialStartupController.instance.covered) {
          await _holdSplashThenCloseClouds();
        }
        if (!GuestSessionRecovery.isRecoverableStartup(error.code)) {
          CelestialStartupController.instance.mountHome(
            StagingStartupErrorScreen(error.code),
          );
          await CelestialStartupController.instance.openClouds();
          return;
        }
        // Keep vault credentials. Practice stays available; ranked stays gated.
        // accessTokenProvider stays live so successful recovery can refresh.
        final recovery = await auth.captureSessionRecovery(error.code);
        unawaited(
          DiagnosticRuntime.logger.log(
            LogEvent(
              level: LogLevel.warning,
              code: LogCode.sessionRestoreFailed,
              operation: 'guest_session_recovery_boot',
              requestId: recovery.lastRequestId,
              errorCode: recovery.code,
            ),
          ),
        );
        final bindingHint = recovery.expectedPlayerId == null
            ? null
            : 'staging-guest:${recovery.expectedPlayerId}';
        await runTournamentUatApp(
          UatConfig(
            baseUrl: staging,
            bearer: '',
            playerLabel: 'Session recovery',
            stagingSessionBinding: bindingHint,
          ),
          api: UatApi(
            baseUrl: UatApi.apiOrigin(staging),
            bearer: '',
            accessTokenProvider: liveAccessToken,
          ),
          stagingGuestSlot: guestSlot,
          sessionAuth: auth,
          authCoordinator: coordinator,
          sessionRecovery: recovery,
          crashReporter: crashReporter,
          cloudHandoff: true,
        );
      }
    } on GuestAuthException catch (error) {
      // A guest identity must never be replaced by an offline session.
      if (!CelestialStartupController.instance.covered) {
        await _holdSplashThenCloseClouds();
      }
      CelestialStartupController.instance.mountHome(
        StagingStartupErrorScreen(error.code),
      );
      await CelestialStartupController.instance.openClouds();
    } on Exception {
      // Never show raw exceptions, URLs, tokens, or response bodies.
      if (!CelestialStartupController.instance.covered) {
        await _holdSplashThenCloseClouds();
      }
      CelestialStartupController.instance.mountHome(
        const StagingStartupErrorScreen('STAGING_CONFIGURATION_UNAVAILABLE'),
      );
      await CelestialStartupController.instance.openClouds();
    }
    return;
  }
  await _holdSplashThenCloseClouds();
  CelestialStartupController.instance.showError(
    const StagingStartupErrorScreen('STAGING_CONFIGURATION_UNAVAILABLE'),
  );
}

@visibleForTesting
final class StagingStartupLoadingScreen extends StatelessWidget {
  const StagingStartupLoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const CelestialStartupHost();
  }
}

/// This is shown ONLY for true staging configuration failures (not session recovery).
@visibleForTesting
final class StagingStartupErrorScreen extends StatelessWidget {
  const StagingStartupErrorScreen(this.errorCode, {super.key});

  final String errorCode;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Puzzle Duel Staging',
      home: Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Tournament staging unavailable'),
              const SizedBox(height: 12),
              Text(errorCode, key: const Key('staging-startup-error')),
              const SizedBox(height: 12),
              const Text(
                'Restart the app after checking the staging build flags.',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
