import 'dart:async';
import 'dart:io';

import '../advertising/pzd_ad_configuration.dart';
import '../advertising/pzd_ad_manager.dart';
import '../advertising/pzd_ad_slot.dart';
import '../advertising/pzd_home_native_ad.dart';

import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_card_data.dart';
import 'package:puzzle_duel_mobile/challenge_share/share_preview.dart';
import 'package:puzzle_duel_mobile/diagnostics/crash_reporter.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/diagnostics/screen_breadcrumb_observer.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx_scope.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_top_banner.dart';
import 'package:flutter/services.dart';
import 'package:puzzle_duel_mobile/presentation/game/board/game_board_level_frame.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_combo_atmosphere_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/celestial_motion.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/score_flight_overlay.dart';
import 'package:puzzle_duel_mobile/presentation/game/offer_tray.dart';
import 'package:puzzle_duel_mobile/presentation/startup/celestial_cloud_flow.dart';
import 'package:puzzle_duel_mobile/presentation/startup/home_presentation_gate.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/arcade_backdrop.dart';
import 'package:puzzle_duel_mobile/presentation/widgets/pzd_loading_button.dart';
import 'package:puzzle_duel_mobile/theme/app_theme.dart';
import 'package:puzzle_duel_mobile/theme/game_tokens.dart';
import 'package:puzzle_duel_mobile/tournament/auth_coordinator.dart';
import 'package:puzzle_duel_mobile/tournament/auth_sheet.dart';
import 'package:puzzle_duel_mobile/tournament/guest_auth.dart';
import 'package:puzzle_duel_mobile/tournament/guest_session_recovery.dart';
import 'package:puzzle_duel_mobile/tournament/local_settings.dart';
import 'package:puzzle_duel_mobile/tournament/app_state_directory.dart';
import 'package:puzzle_duel_mobile/league/adaptive_league_config.dart';
import 'package:puzzle_duel_mobile/league/league_frame.dart';
import 'package:puzzle_duel_mobile/progression/domain/profile_frame_tier.dart';
import 'package:puzzle_duel_mobile/tournament/league_leaderboard_view.dart';
import 'package:puzzle_duel_mobile/tournament/player_profile_screen.dart';
import 'package:puzzle_duel_mobile/tournament/public_player_profile_screen.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/presentation/icons/pzd_lucide_icons.dart';
import 'package:puzzle_duel_mobile/tournament/practice_flow.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_combo_flow.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/practice_store.dart';
import 'package:puzzle_duel_mobile/tournament/provider_sign_in.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_leaderboard_view.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_page_route.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_settings.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_nav.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_flow.dart';
import 'package:puzzle_duel_mobile/tutorial/shared_pattern_lesson.dart';
import 'package:puzzle_duel_mobile/tutorial/tutorial_store.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_calendar.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_overview.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

export 'tournament_controller.dart';

Future<void> runTournamentUatApp(
  UatConfig config, {
  UatApi? api,
  String stagingGuestSlot = 'legacy',
  GuestAuthClient? sessionAuth,
  AuthCoordinator? authCoordinator,
  GuestSessionRecovery? sessionRecovery,
  CrashReporter? crashReporter,
  bool cloudHandoff = false,
}) async {
  final directory = await AppStateDirectory.resolveForGuestSlot(
    stagingGuestSlot,
  );
  final app = TournamentUatApp(
    config: config,
    api: api,
    stateDirectory: directory,
    sessionAuth: sessionAuth,
    authCoordinator: authCoordinator,
    sessionRecovery: sessionRecovery,
    crashReporter: crashReporter,
    sfx: AssetGameSfx(coupledHaptics: false),
    ownsSfx: true,
    ads: PzdAdManager.fromBuild(),
  );
  if (!cloudHandoff) {
    runApp(app);
    return;
  }
  await presentHomeBehindClouds(app);
}

final class TournamentUatApp extends StatefulWidget {
  const TournamentUatApp({
    super.key,
    required this.config,
    this.api,
    this.stateDirectory,
    this.sessionAuth,
    this.authCoordinator,
    this.sessionRecovery,
    this.crashReporter,
    this.haptics,
    this.sfx,
    this.ownsSfx = false,
    this.locale,
    this.textScaler,
    this.ads,
  });

  final UatConfig config;
  final UatApi? api;
  final Directory? stateDirectory;
  final GuestAuthClient? sessionAuth;
  final AuthCoordinator? authCoordinator;
  final GuestSessionRecovery? sessionRecovery;
  final CrashReporter? crashReporter;
  final TournamentHaptics? haptics;
  final GameSfx? sfx;
  final bool ownsSfx;
  final Locale? locale;
  final TextScaler? textScaler;
  final PzdAdManager? ads;

  @override
  State<TournamentUatApp> createState() => _TournamentUatAppState();
}

final class _TournamentUatAppState extends State<TournamentUatApp>
    with WidgetsBindingObserver {
  late final GameSfx _sfx = widget.sfx ?? SilentGameSfx();
  final GlobalKey<NavigatorState> _navKey = GlobalKey<NavigatorState>();
  TournamentController? _controller;
  String? _bootError;
  var _showTutorial = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.ads?.start();
    _bootstrap();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    _controller?.setAppForeground(foreground);
  }

  Future<void> _bootstrap() async {
    try {
      final directory =
          widget.stateDirectory ?? await AppStateDirectory.resolve();
      // Eligibility must run before identity/settings writes. A fresh
      // practice-identity.json would otherwise look like an existing install.
      final presentTutorial = TutorialLaunchPolicy.prepareAndShouldPresent(
        directory,
      );
      final settings = LocalSettings.load(directory);
      final identity = PracticeIdentityStore(directory);
      await identity.load();
      final controller = TournamentController(
        config: widget.config,
        api: widget.api,
        stateDirectory: directory,
        identity: identity,
        sessionAuth: widget.sessionAuth,
        initialSessionRecovery: widget.sessionRecovery,
        sfx: _sfx,
        settings: settings,
        haptics:
            widget.haptics ??
            DeviceTournamentHaptics(
              enabled: () => settings.haptics,
              successAllowed: () => !WidgetsBinding
                  .instance
                  .platformDispatcher
                  .accessibilityFeatures
                  .reduceMotion,
            ),
      );
      controller.ads = widget.ads;
      controller.onRequestRankedAuth = () {
        unawaited(
          controller.sessionRecoveryRequired
              ? _presentSessionRecovery(controller)
              : _presentRankedAuth(controller),
        );
      };
      controller.onRequestSignOut = () {
        unawaited(_presentSignOut(controller));
      };
      await controller.beginLocal();
      if (!mounted) {
        controller.session.dispose();
        controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _showTutorial = presentTutorial;
      });
      _markHomePresentationIfReady(controller, tutorial: presentTutorial);
      controller.addListener(_onHomePresentationTick);
      // Ranked refresh never gates Practice / Profile entry.
      // Startup: silent info banners; failures still surface as red/offline.
      // Recovery boot skips claim/writer HTTP entirely inside loadDay.
      unawaited(
        controller.refreshTournament(origin: TournamentRefreshOrigin.startup),
      );
      final bootRecovery = controller.activeSessionRecovery;
      if (bootRecovery != null) {
        unawaited(
          DiagnosticRuntime.logger.log(
            LogEvent(
              level: LogLevel.warning,
              code: LogCode.sessionRestoreFailed,
              operation: 'guest_recovery_shell_ready',
              requestId: bootRecovery.lastRequestId,
              errorCode: bootRecovery.code,
            ),
          ),
        );
      }
      // Audio warm-up must not delay first tap.
      unawaited(_sfx.prepare());
    } catch (error) {
      if (mounted) setState(() => _bootError = error.toString());
      HomePresentationGate.instance.markReady();
    }
  }

  void _onHomePresentationTick() {
    final controller = _controller;
    if (controller == null) return;
    _markHomePresentationIfReady(controller, tutorial: _showTutorial);
  }

  void _markHomePresentationIfReady(
    TournamentController controller, {
    required bool tutorial,
  }) {
    if (tutorial || controller.homePresentationReady) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        HomePresentationGate.instance.markReady();
      });
    }
  }

  void _finishFirstLaunchTutorial({required bool startPractice}) {
    final controller = _controller;
    if (!mounted || controller == null) return;
    setState(() => _showTutorial = false);
    if (!startPractice) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final navContext = _navKey.currentContext;
      if (navContext == null || !navContext.mounted) return;
      _openPractice(navContext, controller);
    });
  }

  Future<void> _presentRankedAuth(TournamentController controller) async {
    final coordinator = widget.authCoordinator;
    // Must use Navigator descendant context (same as recovery sheet) — the
    // State.context sits above MaterialApp and cannot present a modal route.
    final navContext = _navKey.currentContext;
    if (coordinator == null ||
        !mounted ||
        navContext == null ||
        controller.authUiBusy) {
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.warning,
            code: LogCode.authRefreshFailed,
            operation: 'ranked_auth_sheet_present_failed',
            errorCode: controller.authUiBusy
                ? 'AUTH_IN_FLIGHT'
                : 'AUTH_SHEET_CONTEXT_MISSING',
          ),
        ),
      );
      return;
    }
    controller.setAuthUiBusy(true);
    try {
      final pendingRecovery = await coordinator
          .consumePendingLinkRecoveryIfNeeded();
      if (!mounted) return;
      if (pendingRecovery != null &&
          pendingRecovery.outcome == AuthFlowOutcome.loggedIn &&
          pendingRecovery.access != null) {
        controller.api.bearer = UatApi.normalizeBearer(
          pendingRecovery.access!.accessToken,
        );
        await controller.completeRankedAuthAndEnter();
        _showAuthFeedback(controller, success: true);
        return;
      }
      final presentContext = _navKey.currentContext;
      if (!mounted || presentContext == null || !presentContext.mounted) {
        unawaited(
          DiagnosticRuntime.logger.log(
            LogEvent(
              level: LogLevel.warning,
              code: LogCode.authRefreshFailed,
              operation: 'ranked_auth_sheet_present_failed',
              errorCode: 'AUTH_SHEET_CONTEXT_MISSING',
            ),
          ),
        );
        return;
      }
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.info,
            code: LogCode.screenOpened,
            operation: 'ranked_auth_sheet_present',
          ),
        ),
      );
      final localProgressProtected =
          await PracticeStore.hasMeaningfulLocalProgress(
            controller.practiceStore(),
          );
      final sheetContext = _navKey.currentContext;
      if (!mounted || sheetContext == null || !sheetContext.mounted) {
        unawaited(
          DiagnosticRuntime.logger.log(
            LogEvent(
              level: LogLevel.warning,
              code: LogCode.authRefreshFailed,
              operation: 'ranked_auth_sheet_present_failed',
              errorCode: 'AUTH_SHEET_CONTEXT_MISSING',
            ),
          ),
        );
        return;
      }
      final result = await showRankedAuthSheet(
        context: sheetContext,
        coordinator: coordinator,
        localProgressProtected: localProgressProtected,
        recoverySeed:
            pendingRecovery?.outcome == AuthFlowOutcome.recoveryRequired
            ? pendingRecovery
            : null,
      );
      if (!mounted) return;
      if (result == null) return;
      if (result.outcome == AuthFlowOutcome.linked ||
          result.outcome == AuthFlowOutcome.loggedIn) {
        await controller.completeRankedAuthAndEnter(
          authorizeGuestBadgeAdoption: result.outcome == AuthFlowOutcome.linked,
        );
        _showAuthFeedback(controller, success: true);
      } else if (result.outcome == AuthFlowOutcome.failed) {
        _showAuthFeedback(controller, success: false);
      }
    } catch (_) {
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.warning,
            code: LogCode.authRefreshFailed,
            operation: 'ranked_auth_sheet_present_failed',
            errorCode: 'AUTH_SHEET_PRESENT_FAILED',
          ),
        ),
      );
      _showAuthFeedback(controller, success: false);
    } finally {
      if (mounted) controller.setAuthUiBusy(false);
    }
  }

  void _showAuthFeedback(
    TournamentController controller, {
    required bool success,
    bool logout = false,
  }) {
    final navContext = _navKey.currentContext;
    if (navContext == null || !navContext.mounted) return;
    final copy = TournamentCopy.of(navContext);
    final message = logout
        ? (success ? copy.logoutSucceeded : copy.logoutFailed)
        : (success ? copy.loginSucceeded : copy.loginFailed);
    controller.presentAppFeedback(
      kind: success ? AppFeedbackKind.info : AppFeedbackKind.warning,
      message: message,
      semanticsKey: success
          ? (logout ? 'auth-logout-success' : 'auth-login-success')
          : (logout ? 'auth-logout-failure' : 'auth-login-failure'),
    );
  }

  Future<void> _presentSessionRecovery(TournamentController controller) async {
    final navContext = _navKey.currentContext;
    if (!mounted || navContext == null) return;
    // Always use the mutable controller snapshot — never stale widget seed.
    final recovery = controller.activeSessionRecovery;
    if (recovery == null || !controller.sessionRecoveryRequired) return;
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'guest_session_recovery_sheet',
          requestId: recovery.lastRequestId,
          errorCode: recovery.code,
        ),
      ),
    );
    await showModalBottomSheet<void>(
      context: navContext,
      isScrollControlled: true,
      backgroundColor: GameTokens.surfaceHigh,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _GuestSessionRecoverySheet(
        recovery: recovery,
        coordinator: widget.authCoordinator,
        crashReporter: widget.crashReporter,
        api: controller.api,
        sessionAuth: controller.sessionAuth,
        onRetryNetwork: recovery.isTransientNetwork
            ? () async {
                await controller.refreshTournament(
                  origin: TournamentRefreshOrigin.pullToRefresh,
                );
                return !controller.sessionRecoveryRequired;
              }
            : null,
        onRecovered: (access) async {
          controller.clearSessionRecoveryGate(
            bearer: access.accessToken,
            access: access,
          );
          await controller.completeRankedAuthAndEnter();
        },
        onExplicitNewGuest: (access) async {
          controller.clearSessionRecoveryGate(
            bearer: access.accessToken,
            access: access,
          );
        },
      ),
    );
  }

  Future<void> _presentSignOut(TournamentController controller) async {
    final coordinator = widget.authCoordinator;
    final navContext = _navKey.currentContext;
    if (coordinator == null ||
        !mounted ||
        navContext == null ||
        !navContext.mounted ||
        controller.authUiBusy) {
      return;
    }
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'profile_logout_tapped',
        ),
      ),
    );
    final copy = TournamentCopy.of(navContext);
    final confirmed = await showDialog<bool>(
      context: navContext,
      builder: (dialogContext) => AlertDialog(
        key: const Key('profile-sign-out-dialog'),
        title: Text(copy.signOutConfirmTitle),
        content: Text(copy.signOutConfirmBody),
        actions: [
          TextButton(
            key: const Key('profile-sign-out-cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(copy.cancel),
          ),
          FilledButton(
            key: const Key('profile-sign-out-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(copy.signOutConfirmAction),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.info,
            code: LogCode.screenOpened,
            operation: 'auth_logout_cancelled',
          ),
        ),
      );
      return;
    }
    if (controller.authUiBusy) return;
    controller.setAuthUiBusy(true);
    try {
      // Revoke server writer session while verified bearer+secret still apply.
      await controller.revokeTournamentGameplaySession(reason: 'logout');
      final result = await coordinator.logoutAndStartGuest();
      if (!mounted) return;
      if (result.outcome != AuthFlowOutcome.loggedIn || result.access == null) {
        unawaited(
          DiagnosticRuntime.logger.log(
            LogEvent(
              level: LogLevel.warning,
              code: LogCode.authRefreshFailed,
              operation: 'auth_logout_failed',
              errorCode: result.errorCode ?? 'AUTH_UNAVAILABLE',
            ),
          ),
        );
        _showAuthFeedback(controller, success: false, logout: true);
        return;
      }
      controller.api.bearer = UatApi.normalizeBearer(
        result.access!.accessToken,
      );
      await controller.clearAuthenticatedPracticeScope();
      controller.applyGuestSessionAfterLogout(
        rankedAuthRequired: result.access!.isGuest,
      );
      // Reload public weekly calendar under the new guest scope.
      await controller.refreshTournament(
        origin: TournamentRefreshOrigin.background,
      );
      _showAuthFeedback(controller, success: true, logout: true);
    } catch (_) {
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.warning,
            code: LogCode.authRefreshFailed,
            operation: 'auth_logout_failed',
            errorCode: 'AUTH_UNAVAILABLE',
          ),
        ),
      );
      _showAuthFeedback(controller, success: false, logout: true);
    } finally {
      if (mounted) controller.setAuthUiBusy(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final controller = _controller;
    controller?.removeListener(_onHomePresentationTick);
    controller?.onRequestRankedAuth = null;
    controller?.onRequestSignOut = null;
    controller?.session.dispose();
    controller?.dispose();
    widget.ads?.dispose();
    if (widget.ownsSfx || widget.sfx == null) _sfx.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return GameSfxScope(
      sfx: _sfx,
      child: MaterialApp(
        title: 'Puzzle Duel',
        debugShowCheckedModeBanner: false,
        navigatorKey: _navKey,
        navigatorObservers: [ScreenBreadcrumbObserver()],
        theme: PuzzleDuelTheme.dark().copyWith(
          scaffoldBackgroundColor: GameTokens.bgDeep,
          canvasColor: GameTokens.bgDeep,
        ),
        locale: const Locale('en'),
        supportedLocales: const [Locale('en')],
        localizationsDelegates: const [TournamentCopyDelegate()],
        builder: (context, child) {
          final requested =
              widget.locale ?? View.of(context).platformDispatcher.locale;
          final copyLocale = requested.languageCode == 'tr'
              ? const Locale('tr')
              : const Locale('en');
          Widget tree = PzdAdScope(
            manager: widget.ads,
            child: TournamentLocale(
              locale: copyLocale,
              child: child ?? const SizedBox.shrink(),
            ),
          );
          final scaler = widget.textScaler;
          if (scaler != null) {
            tree = MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: scaler),
              child: tree,
            );
          }
          final live = controller;
          if (live == null) return tree;
          // App-wide Top Banner above Navigator so Profile/Settings logout
          // feedback is visible (Single Notification Presenter).
          return ListenableBuilder(
            listenable: live,
            builder: (context, _) {
              final copy = TournamentCopy.of(context);
              final syncing =
                  live.tournamentSync == TournamentSyncState.syncing;
              final topInset = MediaQuery.paddingOf(context).top;
              return Stack(
                fit: StackFit.expand,
                children: [
                  tree,
                  // Sit below typical app/header action row so Profile/Settings
                  // remain tappable while the banner stays swipe-dismissible.
                  Positioned(
                    top: topInset + 56,
                    left: 16,
                    right: 16,
                    child: AppTopBannerHost(
                      key: const Key('tournament-status-host'),
                      controller: live,
                      copy: copy,
                      // Play writer/auth rejections use noticeCode; Home refresh
                      // failures use tournamentNoticeCode.
                      notice: live.tournamentNoticeCode ?? live.noticeCode,
                      syncing: syncing,
                      infoBanners: live.tournamentInfoBannersEnabled,
                    ),
                  ),
                ],
              );
            },
          );
        },
        home: controller == null
            ? Scaffold(
                body: Center(
                  child: Text(
                    key: const Key('app-boot'),
                    _bootError == null
                        ? 'Loading…'
                        : 'Could not open local storage.\n$_bootError',
                  ),
                ),
              )
            : _showTutorial
            ? TutorialFlow(
                controller: controller,
                onSkip: () => _finishFirstLaunchTutorial(startPractice: false),
                onStartPractice: () =>
                    _finishFirstLaunchTutorial(startPractice: true),
              )
            : ListenableBuilder(
                listenable: controller,
                builder: (context, _) => _TournamentShell(
                  controller: controller,
                  crashReporter: widget.crashReporter,
                ),
              ),
      ),
    );
  }
}

final class SilentGameSfx extends GameSfx {
  @override
  bool muted = true;

  @override
  bool get isPrepared => true;

  @override
  Future<void> prepare() async {}

  @override
  void play(GameSfxEvent event) {}
}

final class _TournamentShell extends StatelessWidget {
  const _TournamentShell({required this.controller, this.crashReporter});

  final TournamentController controller;
  final CrashReporter? crashReporter;

  @override
  Widget build(BuildContext context) {
    final place = controller.route.place;
    final atHome = place == TournamentPlace.home;
    return PopScope(
      canPop: atHome && !controller.booting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (place == TournamentPlace.playing ||
            place == TournamentPlace.transition) {
          _confirmLeave(context, controller);
          return;
        }
        controller.back();
      },
      child: _body(context, place),
    );
  }

  Widget _body(BuildContext context, TournamentPlace place) {
    // Local Home is available as soon as beginLocal completes. Tournament
    // syncing never replaces the whole shell with a blocking spinner.
    if (!controller.localReady && controller.booting) {
      return _Loading(label: TournamentCopy.of(context).loading);
    }
    return switch (place) {
      TournamentPlace.playing => _PlayScreen(controller: controller),
      TournamentPlace.transition => _TransitionScreen(controller: controller),
      TournamentPlace.results => _ResultsScreen(controller: controller),
      // Home→Leaderboard is a pushed route. Keep Home as the shell underlay so
      // pop reveals a stable Home backdrop instead of a second leaderboard.
      TournamentPlace.daily || TournamentPlace.weekly =>
        controller.route.leaderboardReturn == TournamentPlace.home
            ? _HomeScreen(controller: controller, crashReporter: crashReporter)
            : adaptiveLeagueFeatureEnabled()
            ? LeagueLeaderboardView(
                controller: controller,
                onOpenOwnProfile: () => _openProfile(context, controller),
              )
            : TournamentLeaderboardView(
                controller: controller,
                onOpenPlayer: ({required self, publicId}) =>
                    _openLeaderboardPlayer(
                      context,
                      controller,
                      self: self,
                      publicId: publicId,
                    ),
              ),
      TournamentPlace.overview => _OverviewScreen(controller: controller),
      TournamentPlace.recovery => _RecoveryScreen(controller: controller),
      TournamentPlace.home => _HomeScreen(
        controller: controller,
        crashReporter: crashReporter,
      ),
    };
  }
}

final class _PlayFeedback extends StatelessWidget {
  const _PlayFeedback({required this.controller, required this.copy});

  final TournamentController controller;
  final TournamentCopy copy;

  @override
  Widget build(BuildContext context) {
    if (controller.hasPendingCommand) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: PzdLoadingButton(
          loading: controller.retryInFlight || controller.moveInFlight,
          onPressed: controller.retryUnknown,
          child: Text(copy.retrySame),
        ),
      );
    }
    // Same Practice timing: positive move delta only while resolving.
    return ListenableBuilder(
      listenable: controller.session,
      builder: (context, _) {
        final view = controller.session.view;
        final scriptDelta = view.activeScript?.applied.scoreDelta;
        final delta =
            (view.isResolving && scriptDelta != null && scriptDelta > 0)
            ? scriptDelta
            : controller.scoreDelta;
        // Ranked notices (including WRITER_NOT_AUTHORIZED) use the floating banner.
        if (delta != null && delta > 0 && view.isResolving) {
          return const SizedBox.shrink();
        }
        if (controller.moveInFlight && view.activeScript == null) {
          return IgnorePointer(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Text(
                copy.sending,
                textAlign: TextAlign.center,
                style: const TextStyle(color: GameTokens.accent),
              ),
            ),
          );
        }
        return const SizedBox.shrink();
      },
    );
  }
}

void _openSettings(
  BuildContext context,
  TournamentController controller, {
  CrashReporter? crashReporter,
}) {
  Navigator.of(context).push(
    tournamentPageRoute<void>(
      builder: (context) => TournamentSettingsScreen(
        controller: controller,
        crashReporter: crashReporter,
      ),
    ),
  );
}

void _openLeaderboardPlayer(
  BuildContext context,
  TournamentController controller, {
  required bool self,
  String? publicId,
}) {
  if (!publicProfileFeatureEnabled()) {
    if (self) {
      _openProfile(context, controller);
      return;
    }
    controller.presentAppFeedback(
      kind: AppFeedbackKind.info,
      message: TournamentCopy.of(context).profileUnavailable,
    );
    return;
  }
  final verified = controller.sessionAuth?.cachedAccess?.isVerified == true;
  if (self || !verified) {
    if (!self) {
      controller.presentAppFeedback(
        kind: AppFeedbackKind.info,
        message: TournamentCopy.of(context).guestPublicDenied,
      );
      return;
    }
    _openProfile(context, controller);
    return;
  }
  if (publicId == null || publicId.isEmpty) return;
  controller.haptics.selection();
  Navigator.of(context).push(
    tournamentPageRoute<void>(
      settings: const RouteSettings(name: 'public-player-profile'),
      builder: (context) =>
          PublicPlayerProfileScreen(controller: controller, publicId: publicId),
    ),
  );
}

void _openProfile(BuildContext context, TournamentController controller) {
  controller.haptics.selection();
  Navigator.of(context).push(
    tournamentPageRoute<void>(
      settings: const RouteSettings(name: 'player-profile'),
      builder: (context) => PlayerProfileScreen(controller: controller),
    ),
  );
}

void _openPractice(BuildContext context, TournamentController controller) {
  controller.haptics.selection();
  Navigator.of(context).push(
    tournamentPageRoute<void>(
      settings: const RouteSettings(name: 'practice'),
      builder: (context) => PracticeFlow(controller: controller),
    ),
  );
}

void _openWomboCombo(BuildContext context, TournamentController controller) {
  controller.haptics.selection();
  Navigator.of(context).push(
    tournamentPageRoute<void>(
      settings: const RouteSettings(name: 'wombo-combo'),
      builder: (context) => WomboComboFlow(controller: controller),
    ),
  );
}

void _openLeaderboardFromHome(
  BuildContext context,
  TournamentController controller,
) {
  if (controller.leaderboardActionInFlight) return;
  controller.haptics.selection();
  unawaited(controller.openWeekly(fromHome: true));
  Navigator.of(context)
      .push(
        tournamentPageRoute<void>(
          settings: const RouteSettings(name: 'leaderboard'),
          builder: (context) => ListenableBuilder(
            listenable: controller,
            builder: (context, _) => adaptiveLeagueFeatureEnabled()
                ? LeagueLeaderboardView(
                    controller: controller,
                    onClose: () => Navigator.of(context).pop(),
                    onOpenOwnProfile: () => _openProfile(context, controller),
                  )
                : TournamentLeaderboardView(
                    controller: controller,
                    onClose: () => Navigator.of(context).pop(),
                    onOpenPlayer: ({required self, publicId}) =>
                        _openLeaderboardPlayer(
                          context,
                          controller,
                          self: self,
                          publicId: publicId,
                        ),
                  ),
          ),
        ),
      )
      .then((_) {
        controller.returnToHomeShell();
      });
}

Future<void> _confirmLeave(
  BuildContext context,
  TournamentController controller,
) async {
  final copy = TournamentCopy.of(context);
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(copy.leaveTitle),
      content: Text(copy.leaveBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(copy.stay),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(copy.leave),
        ),
      ],
    ),
  );
  if (leave == true) await controller.showHome();
}

final class _Loading extends StatelessWidget {
  const _Loading({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ArcadeBackdrop(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(label),
            ],
          ),
        ),
      ),
    );
  }
}

/// True only when live gameplay identity is the Home-selected manifest.
///
/// Active gameplay score/pips/ordinal may paint Home only when:
/// - personal presentation is allowed (verified account scope),
/// - overview is account-scoped,
/// - active manifest date == selected date,
/// - series identity matches selected + controller series,
/// - [day] is non-empty (cleared on generation/epoch fence).
@visibleForTesting
bool activeGameplayMatchesSelection({
  required bool hidePersonal,
  required bool accountScoped,
  required String? selectedDate,
  required WeeklyTournamentDay? selected,
  required String? activeManifestUtcDate,
  required String? activeSeriesId,
  required TournamentDay? day,
}) {
  if (hidePersonal || !accountScoped) return false;
  if (selectedDate == null ||
      activeManifestUtcDate == null ||
      selectedDate != activeManifestUtcDate) {
    return false;
  }
  if (day == null || day.seriesId.isEmpty) return false;
  final selectedSeries = selected?.seriesId;
  if (selectedSeries != null &&
      selectedSeries.isNotEmpty &&
      selectedSeries != day.seriesId) {
    return false;
  }
  if (activeSeriesId != null &&
      activeSeriesId.isNotEmpty &&
      activeSeriesId != day.seriesId) {
    return false;
  }
  return true;
}

// Keep a short private alias for the Home screen call site.
bool _activeGameplayMatchesSelection({
  required bool hidePersonal,
  required bool accountScoped,
  required String? selectedDate,
  required WeeklyTournamentDay? selected,
  required String? activeManifestUtcDate,
  required String? activeSeriesId,
  required TournamentDay? day,
}) => activeGameplayMatchesSelection(
  hidePersonal: hidePersonal,
  accountScoped: accountScoped,
  selectedDate: selectedDate,
  selected: selected,
  activeManifestUtcDate: activeManifestUtcDate,
  activeSeriesId: activeSeriesId,
  day: day,
);

/// Home board pips for the selected manifest.
///
/// [WeeklyDayStatus.completed] is authoritative: stale active gameplay cannot
/// shrink the count or leave an active ordinal. Active gameplay may advance a
/// non-terminal manifest only when [activeMatches] is already true. A local
/// completed phase is not official completion evidence.
@visibleForTesting
final class SelectedManifestPresentation {
  const SelectedManifestPresentation({
    required this.boardCount,
    required this.ordinal,
    required this.phase,
  });

  final int? boardCount;
  final int? ordinal;
  final DayPhase phase;
}

@visibleForTesting
SelectedManifestPresentation selectedManifestPresentation({
  required bool hidePersonal,
  required bool activeMatches,
  required WeeklyTournamentDay? selected,
  required TournamentDay? day,
}) {
  DayPhase fromStatus(WeeklyDayStatus? status) => switch (status) {
    WeeklyDayStatus.completed => DayPhase.completed,
    WeeklyDayStatus.inProgress => DayPhase.inProgress,
    _ => DayPhase.ready,
  };

  if (hidePersonal) {
    return SelectedManifestPresentation(
      boardCount: null,
      ordinal: null,
      phase: fromStatus(selected?.status),
    );
  }
  if (selected == null) {
    final live = activeMatches ? day : null;
    return SelectedManifestPresentation(
      boardCount: live?.completedGames,
      ordinal: live?.ordinal,
      phase: live?.phase ?? DayPhase.ready,
    );
  }

  final total = selected.totalBoardCount < 1 ? 6 : selected.totalBoardCount;
  if (selected.status == WeeklyDayStatus.completed) {
    return SelectedManifestPresentation(
      boardCount: total,
      ordinal: null,
      phase: DayPhase.completed,
    );
  }

  final confirmed = _boundedBoardCount(selected.completedBoardCount, total);
  var shown = confirmed;
  final live = activeMatches ? day : null;
  if (live != null && live.phase != DayPhase.completed) {
    final liveCount = _boundedBoardCount(live.completedGames, total);
    if (liveCount < total && liveCount > shown) shown = liveCount;
    return SelectedManifestPresentation(
      boardCount: shown,
      ordinal: _confirmedActiveOrdinal(day: live, shown: shown, total: total),
      phase: live.phase,
    );
  }
  return SelectedManifestPresentation(
    boardCount: shown,
    ordinal: null,
    phase: fromStatus(selected.status),
  );
}

int _boundedBoardCount(int value, int total) {
  if (value < 0) return 0;
  if (value > total) return total;
  return value;
}

/// Active pip is the next uncompleted board, and only when gameplay confirms it.
int? _confirmedActiveOrdinal({
  required TournamentDay day,
  required int shown,
  required int total,
}) {
  if (shown >= total) return null;
  if (day.phase == DayPhase.ready || day.phase == DayPhase.unknown) {
    return null;
  }
  final raw = day.ordinal;
  if (raw == null) return null;
  final active = day.awaitAdvance ? raw + 1 : raw;
  if (active == shown + 1 && active >= 1 && active <= total) return active;
  return null;
}

final class _HomeScreen extends StatelessWidget {
  const _HomeScreen({required this.controller, this.crashReporter});

  final TournamentController controller;
  final CrashReporter? crashReporter;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final needsAuth = controller.rankedAuthRequired;
    final needsRecovery = controller.sessionRecoveryRequired;
    // Defense in depth: never paint authenticated personal tournament data
    // under a guest / recovery scope, even if a stale field briefly remains.
    final hidePersonalTournament = needsAuth || needsRecovery;
    final overview = controller.weeklyOverview;
    final overviewLoading =
        controller.weeklyOverviewLoading ||
        (controller.booting && overview == null);
    final overviewFailed = controller.weeklyOverviewFailed;
    final overviewUnavailable = overview == null && overviewFailed;
    final overviewPending = overview == null && overviewLoading;
    final selectedDate =
        controller.selectedTournamentDate ?? overview?.currentTournamentDate;
    final selected = selectedDate == null
        ? null
        : overview?.dayFor(selectedDate);
    // Active gameplay may paint Home only when it is the selected manifest.
    final activeMatchesSelected = _activeGameplayMatchesSelection(
      hidePersonal: hidePersonalTournament,
      accountScoped: overview?.accountScoped == true,
      selectedDate: selectedDate,
      selected: selected,
      activeManifestUtcDate: controller.activeManifestUtcDate,
      activeSeriesId: controller.seriesId,
      day: controller.day,
    );
    final day = activeMatchesSelected ? controller.day : null;
    final manifest = selectedManifestPresentation(
      hidePersonal: hidePersonalTournament,
      activeMatches: activeMatchesSelected,
      selected: selected,
      day: controller.day,
    );
    final phase = manifest.phase;
    final syncing = controller.tournamentSync == TournamentSyncState.syncing;
    final stale =
        !hidePersonalTournament &&
        controller.homeSnapshotStale &&
        !controller.tournamentReady &&
        overview != null;
    final connectivityLost = controller.tournamentConnectivityLost;
    final verified = activeMatchesSelected
        ? tournamentInt(controller.results['all'])
        : null;
    // A local completed phase is not official completion. Do not paint its
    // score until the selected calendar manifest is itself COMPLETED.
    final speculativeLocalCompletion =
        activeMatchesSelected &&
        selected?.status != WeeklyDayStatus.completed &&
        day?.phase == DayPhase.completed;
    final score =
        hidePersonalTournament || overviewUnavailable || overviewPending
        ? null
        : selected?.verifiedScore ??
              (activeMatchesSelected && !speculativeLocalCompletion
                  ? (phase == DayPhase.completed
                        ? verified ?? day?.seriesScore
                        : day?.seriesScore)
                  : null);
    final scoreLabel =
        hidePersonalTournament || overviewUnavailable || overviewPending
        ? copy.scoreUnavailable
        : (selected?.status == WeeklyDayStatus.completed && score != null)
        ? copy.verifiedScore
        : score == null
        ? copy.scoreUnavailable
        : copy.currentScore;
    final primary = needsRecovery
        ? copy.restoreSession
        : needsAuth
        ? copy.guestTournamentHeadline
        : overviewPending || (syncing && overview == null)
        ? copy.tournamentSyncing
        : overviewUnavailable
        ? copy.tryAgain
        : syncing
        ? copy.tournamentSyncing
        : selected == null
        ? copy.tryAgain
        : selected.status == WeeklyDayStatus.lockedFuture ||
              selected.status == WeeklyDayStatus.closed ||
              selected.status == WeeklyDayStatus.unavailable ||
              selected.status == WeeklyDayStatus.unknown
        ? copy.notAvailableYet
        : selected.status == WeeklyDayStatus.completed ||
              selected.canViewResults
        ? copy.viewResults
        : selected.status == WeeklyDayStatus.inProgress || selected.canResume
        ? copy.continueTournament
        : selected.status == WeeklyDayStatus.availablePast
        ? copy.startChallenge
        : copy.playToday;
    final headline = needsRecovery
        ? copy.sessionRecoveryRequired
        : needsAuth
        ? copy.guestTournamentHeadline
        : overviewPending || (syncing && overview == null)
        ? copy.loading
        : overviewUnavailable
        ? copy.weeklyOverviewUnavailable
        : stale
        ? copy.cachedTournamentHeadline
        : selected == null
        ? copy.weeklyOverviewUnavailable
        : selected.status == WeeklyDayStatus.completed && selected.isToday
        ? copy.completedHeadline
        : selected.status == WeeklyDayStatus.completed
        ? copy.pastChallengeHeadline
        : selected.status == WeeklyDayStatus.inProgress
        ? copy.progressHeadline
        : selected.status == WeeklyDayStatus.availablePast
        ? copy.pastChallengeHeadline
        : copy.readyHeadline;
    final bodyOverride = needsAuth
        ? copy.guestTournamentBody
        : overviewUnavailable
        ? null
        : (!hidePersonalTournament &&
              selected?.status == WeeklyDayStatus.availablePast)
        ? copy.latePlayExplanation
        : null;
    final hasRankedEligibility =
        selected != null &&
        !needsAuth &&
        !needsRecovery &&
        !overviewUnavailable &&
        !overviewPending &&
        (selected.canStart || selected.canResume || selected.canViewResults);
    final selectedIneligible =
        selected != null &&
        !needsAuth &&
        !needsRecovery &&
        selected.status != WeeklyDayStatus.lockedFuture &&
        !selected.canStart &&
        !selected.canResume &&
        !selected.canViewResults;
    VoidCallback? onPrimary;
    if (needsRecovery || needsAuth) {
      onPrimary = () => unawaited(controller.requestRankedEntry());
    } else if (overviewPending || (syncing && overview == null)) {
      onPrimary = null;
    } else if (overviewUnavailable || selected == null) {
      onPrimary = () => unawaited(
        controller.refreshTournament(
          origin: TournamentRefreshOrigin.pullToRefresh,
        ),
      );
    } else if (syncing) {
      onPrimary = null;
    } else if (selected.status == WeeklyDayStatus.lockedFuture ||
        selected.status == WeeklyDayStatus.closed ||
        selected.status == WeeklyDayStatus.unavailable ||
        selected.status == WeeklyDayStatus.unknown ||
        selectedIneligible ||
        !hasRankedEligibility) {
      onPrimary = null;
    } else {
      onPrimary = () => unawaited(controller.startSelectedManifest());
    }
    return Scaffold(
      backgroundColor: GameTokens.bgDeep,
      body: ArcadeBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: RefreshIndicator(
                  key: const Key('home-refresh'),
                  color: GameTokens.accent,
                  backgroundColor: GameTokens.surfaceHigh,
                  displacement: 36,
                  onRefresh: () => controller.refreshTournament(
                    origin: TournamentRefreshOrigin.pullToRefresh,
                  ),
                  child: SingleChildScrollView(
                    key: const Key('home-scroll'),
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          key: const Key('home-header-row'),
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    copy.appTitle.toUpperCase(),
                                    key: const Key('home-title'),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(
                                          letterSpacing: 1.6,
                                          fontWeight: FontWeight.w800,
                                        ),
                                  ),
                                  Text(
                                    copy.tagline,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: GameTokens.accent,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              key: const Key('home-pattern-help'),
                              tooltip: copy.isTurkish ? 'Patlama şekilleri ve eğitim' : 'Matching patterns and tutorial',
                              onPressed: () => showSharedPatternCatalog(context,
                                turkish: copy.isTurkish,
                                onTutorial: () => openHowToPlayTutorial(context, controller, popSourceOnStartPractice: false),
                              ),
                              icon: const Icon(Icons.help_outline),
                            ),
                            IconButton(
                              key: const Key('profile'),
                              tooltip: copy.profile,
                              onPressed: () =>
                                  _openProfile(context, controller),
                              icon: const Icon(Icons.person_rounded),
                            ),
                            IconButton(
                              key: const Key('settings'),
                              tooltip: copy.settingsTitle,
                              onPressed: () => _openSettings(
                                context,
                                controller,
                                crashReporter: crashReporter,
                              ),
                              icon: const Icon(Icons.settings_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _DailyCard(
                          key: const Key('home-daily-card'),
                          compact: true,
                          copy: copy,
                          day: day,
                          score: score,
                          scoreLabel: scoreLabel,
                          phase: phase,
                          headline: headline,
                          bodyOverride: bodyOverride,
                          action: primary,
                          onAction: onPrimary,
                          loading:
                              controller.busy ||
                              controller.manifestActionInFlight,
                          connectivityLost: connectivityLost,
                          overview: overview,
                          selectedDate: controller.selectedTournamentDate,
                          onSelectDay: controller.selectTournamentDay,
                          guestMode: needsAuth,
                          completedDayCount: overview?.completedDayCount ?? 0,
                          playablePastDayCount:
                              overview?.playablePastDayCount ?? 0,
                          selectedBoardCount: manifest.boardCount,
                          selectedTotalBoards: hidePersonalTournament
                              ? null
                              : (selected?.totalBoardCount ?? 6),
                          selectedOrdinal: manifest.ordinal,
                          selectedStatus: selected?.status,
                        ),
                        _HomeActions(
                          controller: controller,
                          onTournament: onPrimary,
                          tournamentLoading:
                              controller.busy ||
                              controller.manifestActionInFlight,
                        ),
                        const PzdHomeNativeAd(),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _HomeActions extends StatelessWidget {
  const _HomeActions({
    required this.controller,
    required this.onTournament,
    this.tournamentLoading = false,
  });

  final TournamentController controller;
  final VoidCallback? onTournament;
  final bool tournamentLoading;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final tournament = _ActionCard(
      cardKey: const Key('tournament'),
      glyph: PzdLucideGlyph.trophy,
      iconColor: const Color(0xFF5B9CFF),
      title: copy.tournamentMode,
      subtitle: copy.tournamentModeBlurb,
      loading: tournamentLoading,
      onTap: onTournament ?? () {},
      enabled: onTournament != null,
    );
    final wombo = _ActionCard(
      cardKey: const Key('wombo-combo'),
      glyph: PzdLucideGlyph.zap,
      iconColor: const Color(0xFFC084FC),
      title: copy.womboCombo,
      subtitle: copy.womboComboBlurb,
      badge: copy.womboComboNew,
      cosmic: true,
      onTap: () => _openWomboCombo(context, controller),
    );
    final practice = _ActionCard(
      cardKey: const Key('practice'),
      glyph: PzdLucideGlyph.gamepad,
      iconColor: GameTokens.accent,
      title: copy.practice,
      subtitle: copy.practiceLevels,
      onTap: () => _openPractice(context, controller),
    );
    final leaderboard = _ActionCard(
      cardKey: const Key('leaderboard'),
      glyph: PzdLucideGlyph.medal,
      iconColor: GameTokens.scoreGlow,
      title: copy.leagueRanking,
      subtitle: copy.leagueRankingBlurb,
      loading: controller.leaderboardActionInFlight,
      onTap: () => _openLeaderboardFromHome(context, controller),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tournament),
                const SizedBox(width: 10),
                Expanded(child: wombo),
              ],
            ),
          ),
          const SizedBox(height: 10),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: practice),
                const SizedBox(width: 10),
                Expanded(child: leaderboard),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

final class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.cardKey,
    required this.glyph,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.loading = false,
    this.enabled = true,
    this.badge,
    this.cosmic = false,
  });

  final Key cardKey;
  final PzdLucideGlyph glyph;
  final Color iconColor;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool loading;
  final bool enabled;
  final String? badge;
  final bool cosmic;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final active = enabled && !loading;
    return Semantics(
      button: true,
      enabled: active,
      label: badge == null ? '$title. $subtitle' : '$title. $badge. $subtitle',
      liveRegion: loading,
      child: Material(
        color: cosmic
            ? const Color(0xFF24143F).withValues(alpha: 0.96)
            : GameTokens.surface.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(GameTokens.radiusLg),
        child: InkWell(
          key: cardKey,
          onTap: active ? onTap : null,
          borderRadius: BorderRadius.circular(GameTokens.radiusLg),
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(GameTokens.radiusLg),
              border: Border.all(color: iconColor.withValues(alpha: 0.78)),
              gradient: cosmic
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF3B1D6E), Color(0xFF152038)],
                    )
                  : null,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 118, maxHeight: 148),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        loading
                            ? SizedBox(
                                width: 28,
                                height: 28,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  value: reduceMotion ? 0.75 : null,
                                  color: iconColor,
                                ),
                              )
                            : PzdLucideIcon(
                                glyph: glyph,
                                color: iconColor,
                                size: 28,
                              ),
                        if (badge != null) ...[
                          const SizedBox(width: 6),
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: iconColor.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  badge!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: iconColor,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.4,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const Spacer(),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                        color: GameTokens.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: GameTokens.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

final class _DailyCard extends StatelessWidget {
  const _DailyCard({
    super.key,
    this.compact = false,
    required this.copy,
    required this.day,
    required this.score,
    required this.scoreLabel,
    required this.phase,
    required this.headline,
    this.bodyOverride,
    required this.action,
    required this.onAction,
    this.loading = false,
    required this.connectivityLost,
    required this.overview,
    required this.selectedDate,
    required this.onSelectDay,
    required this.guestMode,
    required this.completedDayCount,
    required this.playablePastDayCount,
    this.selectedBoardCount,
    this.selectedTotalBoards,
    this.selectedOrdinal,
    this.selectedStatus,
  });

  final bool compact;
  final TournamentCopy copy;
  final TournamentDay? day;
  final int? score;
  final String scoreLabel;
  final DayPhase phase;
  final String headline;
  final String? bodyOverride;
  final String action;
  final VoidCallback? onAction;
  final bool loading;
  final bool connectivityLost;
  final WeeklyTournamentOverview? overview;
  final String? selectedDate;
  final ValueChanged<String> onSelectDay;
  final bool guestMode;
  final int completedDayCount;
  final int playablePastDayCount;
  final int? selectedBoardCount;
  final int? selectedTotalBoards;
  final int? selectedOrdinal;
  final WeeklyDayStatus? selectedStatus;

  @override
  Widget build(BuildContext context) {
    final label = day?.label ?? '';
    final tone = guestMode
        ? GameTokens.diamondFill
        : switch (selectedStatus) {
            WeeklyDayStatus.completed => GameTokens.success,
            WeeklyDayStatus.availablePast => GameTokens.scoreGlow,
            WeeklyDayStatus.lockedFuture ||
            WeeklyDayStatus.closed ||
            WeeklyDayStatus.unavailable ||
            WeeklyDayStatus.unknown => GameTokens.textMuted,
            WeeklyDayStatus.inProgress ||
            WeeklyDayStatus.availableToday ||
            null => GameTokens.accent,
          };
    final title = guestMode
        ? copy.weeklyTournament.toUpperCase()
        : copy.dailyChallenge.toUpperCase();
    final body =
        bodyOverride ??
        switch (selectedStatus) {
          WeeklyDayStatus.completed => copy.completedBody,
          WeeklyDayStatus.inProgress =>
            label.isEmpty ? copy.progressHeadline : label,
          WeeklyDayStatus.availablePast => copy.latePlayExplanation,
          WeeklyDayStatus.lockedFuture => copy.notAvailableYet,
          _ when day?.original == false => copy.alreadyClaimed,
          _ => copy.readyBody,
        };
    final progressLine = guestMode || overview == null
        ? null
        : copy.weeklyProgressLabel(completedDayCount, 7);
    final pastLine = guestMode || playablePastDayCount <= 0
        ? null
        : copy.playablePastChallenges(playablePastDayCount);
    final pipCompleted = guestMode ? 0 : (selectedBoardCount ?? 0);
    final showPips = !guestMode;
    final showScore = !guestMode;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            tone.withValues(alpha: 0.22),
            GameTokens.surface.withValues(alpha: 0.96),
          ],
        ),
        borderRadius: BorderRadius.circular(GameTokens.radiusLg),
        border: Border.all(color: tone.withValues(alpha: 0.85), width: 1.4),
        boxShadow: [
          BoxShadow(
            color: tone.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Padding(
            padding: compact
                ? const EdgeInsets.fromLTRB(12, 8, 12, 8)
                : const EdgeInsets.fromLTRB(18, 18, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: tone,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.1,
                    fontSize: compact ? 12 : null,
                  ),
                ),
                SizedBox(height: compact ? 4 : 8),
                Text(
                  headline,
                  maxLines: compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: compact
                      ? Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800)
                      : Theme.of(context).textTheme.titleLarge,
                ),
                SizedBox(height: compact ? 4 : 6),
                Text(
                  body,
                  maxLines: compact ? 1 : 3,
                  overflow: TextOverflow.ellipsis,
                ),
                if (progressLine != null) ...[
                  SizedBox(height: compact ? 4 : 8),
                  Text(
                    progressLine,
                    style: const TextStyle(
                      color: GameTokens.success,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
                if (pastLine != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    pastLine,
                    style: const TextStyle(color: GameTokens.textSecondary),
                  ),
                ],
                if (overview != null) ...[
                  SizedBox(height: compact ? 6 : 14),
                  WeeklyTournamentCalendar(
                    overview: overview!,
                    selectedDate: selectedDate,
                    onSelect: onSelectDay,
                    accountScoped: overview!.accountScoped,
                    compact: compact,
                  ),
                ],
                if (showPips) ...[
                  SizedBox(height: compact ? 6 : 14),
                  _Pips(
                    completed: pipCompleted,
                    current:
                        phase == DayPhase.completed ||
                            (selectedTotalBoards != null &&
                                pipCompleted >= (selectedTotalBoards ?? 0))
                        ? null
                        : selectedOrdinal,
                    homePresentation: true,
                  ),
                ],
                if (showScore) ...[
                  SizedBox(height: compact ? 6 : 14),
                  if (compact)
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            scoreLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: scoreLabel == copy.verifiedScore
                                  ? GameTokens.scoreGlow
                                  : GameTokens.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        Text(
                          score == null ? '—' : copy.groupedScore(score!),
                          key: const Key('home-daily-score'),
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: GameTokens.scoreGlow,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    )
                  else ...[
                    Text(
                      scoreLabel,
                      style: TextStyle(
                        color: scoreLabel == copy.verifiedScore
                            ? GameTokens.scoreGlow
                            : GameTokens.textMuted,
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        score == null ? '—' : copy.groupedScore(score!),
                        style: Theme.of(context).textTheme.displaySmall
                            ?.copyWith(
                              color: GameTokens.scoreGlow,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ),
                  ],
                ],
                if (guestMode) ...[
                  const SizedBox(height: 12),
                  Text(
                    copy.guestWeekInvite,
                    style: const TextStyle(color: GameTokens.textSecondary),
                  ),
                ],
                SizedBox(height: compact ? 8 : 16),
                SizedBox(
                  width: double.infinity,
                  child: PzdLoadingButton(
                    key: const Key('primary-action'),
                    loading: loading,
                    onPressed: onAction,
                    child: Text(
                      action,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (connectivityLost)
            Positioned(
              top: 10,
              right: 10,
              child: Tooltip(
                message: copy.noConnection,
                child: Icon(
                  Icons.wifi_off_rounded,
                  key: const Key('daily-offline-icon'),
                  size: 20,
                  color: GameTokens.notifyError,
                  semanticLabel: copy.noConnection,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

final class _OverviewScreen extends StatelessWidget {
  const _OverviewScreen({required this.controller});

  final TournamentController controller;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final current = controller.day?.ordinal;
    return _Page(
      title: copy.overviewTitle,
      onBack: controller.back,
      backLoading: controller.homeActionInFlight,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(copy.overviewBody),
          const SizedBox(height: 16),
          for (final entry in tournamentOrdinalLabels.entries)
            _GameRow(
              label: entry.value,
              difficulty: copy.difficultyOf(entry.value),
              current: entry.key == current,
              done: (controller.day?.completedGames ?? 0) >= entry.key,
            ),
          const SizedBox(height: 16),
          PzdLoadingButton(
            key: const Key('primary-action'),
            loading: controller.day?.phase == DayPhase.completed
                ? controller.resultsActionInFlight
                : controller.resumeInFlight || controller.busy,
            onPressed: controller.day?.phase == DayPhase.completed
                ? controller.openResults
                : controller.resume,
            child: Text(
              controller.day?.phase == DayPhase.completed
                  ? copy.viewResults
                  : copy.resume,
            ),
          ),
        ],
      ),
    );
  }
}

final class _GameRow extends StatelessWidget {
  const _GameRow({
    required this.label,
    required this.difficulty,
    required this.current,
    required this.done,
  });

  final String label;
  final String difficulty;
  final bool current;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final tone = _tone(label);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: current ? tone.withValues(alpha: 0.16) : GameTokens.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(GameTokens.radiusMd),
          side: BorderSide(color: current ? tone : GameTokens.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: CircleAvatar(
            backgroundColor: tone.withValues(alpha: 0.2),
            child: Text(
              label,
              style: TextStyle(color: tone, fontWeight: FontWeight.w800),
            ),
          ),
          title: Text(difficulty),
          trailing: Icon(
            done ? Icons.check_circle : Icons.circle_outlined,
            color: done ? GameTokens.success : GameTokens.textMuted,
          ),
        ),
      ),
    );
  }
}

final class _PlayScreen extends StatefulWidget {
  const _PlayScreen({required this.controller});

  final TournamentController controller;

  @override
  State<_PlayScreen> createState() => _PlayScreenState();
}

final class _PlayScreenState extends State<_PlayScreen> {
  final GlobalKey _boardKey = GlobalKey(debugLabel: 'ranked-board');
  final GlobalKey _scoreKey = GlobalKey(debugLabel: 'ranked-score');

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final copy = TournamentCopy.of(context);
    final day = controller.day;
    final tone = _tone(day?.label);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: const Color(0x00000000),
        systemNavigationBarColor: const Color(0xFF070B14),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: ArcadeBackdrop(
          child: Stack(
            children: [
              const Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0xC4070B14),
                          Color(0x66070B14),
                          Color(0x00070B14),
                        ],
                        stops: [0.0, 0.18, 0.42],
                      ),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: GameplayAtmosphereScaffold(
                  navigationBar: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(4, 4, 16, 0),
                      child: Row(
                        children: [
                          PzdLoadingIconButton(
                            key: const Key('nav-back'),
                            tooltip: copy.back,
                            loading: controller.homeActionInFlight,
                            onPressed: () => _confirmLeave(context, controller),
                            icon: const Icon(Icons.arrow_back),
                          ),
                          Text(
                            day?.label ?? '',
                            style: TextStyle(
                              color: tone,
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _IdleClock(
                              key: const Key('play-idle'),
                              label: copy.idle,
                              deadlineMs: controller.deadlineMs,
                              serverNowMs: controller.serverNowMs,
                              syncedAt: controller.syncedAt,
                            ),
                          ),
                          const SizedBox(width: 8),
                          ListenableBuilder(
                            listenable: controller.session,
                            builder: (context, _) {
                              final live = controller.session.view;
                              final shown = liveHudScore(
                                seriesScore: day?.seriesScore,
                                canonical: live.score,
                                presented: live.presentationScore,
                              );
                              return ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 96),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerRight,
                                  child: HudScoreReadout(
                                    key: _scoreKey,
                                    feedback: controller.rankedCelestial,
                                    score: shown,
                                    pulse: live.scorePulse,
                                    textKey: const Key('play-score'),
                                    style: const TextStyle(
                                      color: GameTokens.scoreGlow,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  atmosphere: controller.rankedCelestial == null
                      ? null
                      : CelestialComboAtmosphereOverlay(
                          source: controller.rankedCelestial!,
                          readCue: () =>
                              controller.rankedCelestial!.atmosphereCue,
                        ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(
                              child: _Pips(
                                completed: day?.completedGames ?? 0,
                                current: day?.ordinal,
                              ),
                            ),
                            const SizedBox(width: 8),
                            ListenableBuilder(
                              listenable: controller.session,
                              builder: (context, _) {
                                final live = controller.session.view;
                                final size =
                                    live.canonicalState?.boardSize ??
                                    day?.boardSize ??
                                    0;
                                return _TournamentMovesRemaining(
                                  moves: live.movesRemaining,
                                  size: size,
                                  copy: copy,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: _RankedBoardSlot(
                                controller: controller,
                                turkish: copy.isTurkish,
                                boardKey: _boardKey,
                              ),
                            ),
                            Positioned(
                              left: 0,
                              right: 0,
                              top: 0,
                              child: KeyedSubtree(
                                key: const Key('play-feedback'),
                                child: _PlayFeedback(
                                  controller: controller,
                                  copy: copy,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        key: const Key('offer-tray-frame'),
                        height: 152,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                          child: ListenableBuilder(
                            listenable: controller.session,
                            builder: (context, _) {
                              final live = controller.session.view;
                              // Prediction ON: allow next select after animation
                              // while FIFO HTTP drains, until queue capacity.
                              final locked =
                                  !live.acceptsInput ||
                                  controller.rankedWriterLocked ||
                                  controller
                                      .session
                                      .authoritativeOutcomeUnknown ||
                                  (controller.predictionPipelineEnabled
                                      ? controller.predictionInputPaused
                                      : (controller.hasPendingCommand ||
                                            controller.moveInFlight));
                              return OfferTray(
                                offers:
                                    live.canonicalState?.offers ??
                                    const [
                                      OfferEmpty(),
                                      OfferEmpty(),
                                      OfferEmpty(),
                                    ],
                                selectedIndex: live.selectedOfferIndex,
                                enabled: !locked,
                                selectionLabel: copy.selectPiece,
                                translucentChrome: true,
                                onSelect: (index) {
                                  final before = controller
                                      .session
                                      .view
                                      .selectedOfferIndex;
                                  controller.session.selectOffer(index);
                                  controller.noteSelection(
                                    before: before,
                                    after: controller
                                        .session
                                        .view
                                        .selectedOfferIndex,
                                  );
                                },
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned.fill(
                child: ScoreFlightLayer(
                  session: controller.session,
                  boardKey: _boardKey,
                  scoreKey: _scoreKey,
                  turkish: copy.isTurkish,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _RankedBoardSlot extends StatefulWidget {
  const _RankedBoardSlot({
    required this.controller,
    required this.turkish,
    required this.boardKey,
  });

  final TournamentController controller;
  final bool turkish;
  final GlobalKey boardKey;

  @override
  State<_RankedBoardSlot> createState() => _RankedBoardSlotState();
}

final class _RankedBoardSlotState extends State<_RankedBoardSlot> {
  int? _frameEpoch;

  @override
  void initState() {
    super.initState();
    PublicProfileCache.instance.addListener(_onFrame);
    widget.controller.addListener(_ensureFrame);
    _ensureFrame();
  }

  @override
  void didUpdateWidget(covariant _RankedBoardSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_ensureFrame);
      widget.controller.addListener(_ensureFrame);
      _frameEpoch = null;
      _ensureFrame();
    }
  }

  @override
  void dispose() {
    PublicProfileCache.instance.removeListener(_onFrame);
    widget.controller.removeListener(_ensureFrame);
    super.dispose();
  }

  void _onFrame() {
    if (mounted) setState(() {});
  }

  void _ensureFrame() {
    final epoch = widget.controller.accountStateEpoch;
    if (_frameEpoch == epoch) return;
    _frameEpoch = epoch;
    unawaited(
      OwnPublicSettingsCoordinator.instance.load(
        api: widget.controller.api,
        epoch: epoch,
        verified:
            widget.controller.sessionAuth?.cachedAccess?.isVerified == true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final epoch = widget.controller.accountStateEpoch;
    final verified =
        widget.controller.sessionAuth?.cachedAccess?.isVerified == true;
    final leagueOn = adaptiveLeagueFeatureEnabled();
    final tier = leagueOn
        ? (presentationFrameTier(
                leagueEnabled: true,
                verified: verified,
                leagueId: PublicProfileCache.instance.own?.leagueId,
                levelTier: PublicProfileCache.instance.tierForEpoch(epoch),
              ) ??
              ProfileFrameTier.neutral)
        : resolvePracticeBoardFrame(
            verified: verified,
            progressionEnabled: playerProgressionFeatureEnabled(),
            cacheMatchesAccount: PublicProfileCache.instance.epoch == epoch,
            tier: PublicProfileCache.instance.tierForEpoch(epoch),
          );
    return ListenableBuilder(
      listenable: widget.controller.session,
      builder: (context, _) => CelestialPlayBoard(
        session: widget.controller.session,
        tier: tier,
        hideLeagueFrame:
            verified &&
            PublicProfileCache.instance.hidesLeagueOrnamentForEpoch(epoch),
        celestialFeedback: widget.controller.rankedCelestial,
        comboLocaleTurkish: widget.turkish,
        boardKey: widget.boardKey,
        padding: const EdgeInsets.symmetric(vertical: 4),
        maxWidthFraction: 0.94,
      ),
    );
  }
}

final class _TournamentMovesRemaining extends StatelessWidget {
  const _TournamentMovesRemaining({
    required this.moves,
    required this.size,
    required this.copy,
  });

  final int moves;
  final int size;
  final TournamentCopy copy;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      label: copy.objective(moves, size),
      child: ExcludeSemantics(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 72, maxWidth: 112),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '$moves',
                  key: const Key('play-moves-remaining'),
                  maxLines: 1,
                  style: const TextStyle(
                    color: GameTokens.success,
                    fontWeight: FontWeight.w800,
                    fontSize: 36,
                    height: 1,
                  ),
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  copy.movesRemainingCaption,
                  key: const Key('play-moves-caption'),
                  maxLines: 1,
                  style: const TextStyle(
                    color: GameTokens.success,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _TransitionScreen extends StatelessWidget {
  const _TransitionScreen({required this.controller});

  final TournamentController controller;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final day = controller.day;
    final next = nextOrdinalLabel(day?.ordinal);
    final tone = _tone(day?.label);
    return _Page(
      title: copy.stageComplete,
      onBack: () => _confirmLeave(context, controller),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(
            day?.label ?? '',
            style: Theme.of(context).textTheme.displaySmall
                ?.copyWith(color: tone, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          Text(copy.finishReason(day?.terminalReason)),
          const SizedBox(height: 16),
          _ScoreHero(label: copy.gameScore, value: day?.gameScore, copy: copy),
          const SizedBox(height: 10),
          _ScoreHero(
            label: copy.totalScore,
            value: day?.seriesScore,
            copy: copy,
            compact: true,
          ),
          const SizedBox(height: 16),
          _Pips(completed: day?.completedGames ?? 0, current: day?.ordinal),
          if (next != null) ...[
            const SizedBox(height: 16),
            Material(
              color: GameTokens.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(GameTokens.radiusMd),
                side: BorderSide(color: _tone(next).withValues(alpha: 0.8)),
              ),
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                leading: Icon(Icons.flag_rounded, color: _tone(next)),
                title: Text('${copy.nextGame}  $next'),
                subtitle: Text(copy.difficultyOf(next)),
              ),
            ),
          ],
          if (controller.noticeCode != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                copy.forError(controller.noticeCode),
                style: const TextStyle(color: GameTokens.danger),
              ),
            ),
          const SizedBox(height: 20),
          PzdLoadingButton(
            key: const Key('continue-next'),
            loading:
                controller.advanceInFlight ||
                controller.retryInFlight ||
                controller.moveInFlight,
            onPressed: controller.hasPendingCommand
                ? controller.retryUnknown
                : () => unawaited(
                    _continueTournamentResult(
                      context,
                      controller,
                      controller.advance,
                      timedContinuation: true,
                    ),
                  ),
            child: Text(
              controller.hasPendingCommand ? copy.retrySame : copy.continueNext,
            ),
          ),
        ],
      ),
    );
  }
}

/// Test seam for ResultsScreen progression-banner integration (PZD-63).
@visibleForTesting
Widget progressionResultsScreenForTest({
  required TournamentController controller,
  bool? progressionEnabled,
}) => _ResultsScreen(
  controller: controller,
  progressionEnabled: progressionEnabled,
);

final class _ResultsScreen extends StatefulWidget {
  const _ResultsScreen({required this.controller, this.progressionEnabled});

  final TournamentController controller;
  final bool? progressionEnabled;

  @override
  State<_ResultsScreen> createState() => _ResultsScreenState();
}

final class _ResultsScreenState extends State<_ResultsScreen> {
  Map<String, Object?>? _bannerResultsRef;
  TournamentController? _bannerControllerRef;

  @override
  void initState() {
    super.initState();
    _bannerControllerRef = widget.controller;
    widget.controller.addListener(_onControllerTick);
  }

  @override
  void dispose() {
    _bannerControllerRef?.removeListener(_onControllerTick);
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _maybeProgressionBanner();
  }

  @override
  void didUpdateWidget(covariant _ResultsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      oldWidget.controller.removeListener(_onControllerTick);
      widget.controller.addListener(_onControllerTick);
      _bannerControllerRef = widget.controller;
      _bannerResultsRef = null;
    }
    // Always re-check: same mutable controller may have a new results map.
    _maybeProgressionBanner();
  }

  void _onControllerTick() {
    if (!mounted) return;
    _maybeProgressionBanner();
  }

  void _maybeProgressionBanner() {
    final results = widget.controller.results;
    if (identical(_bannerResultsRef, results) &&
        identical(_bannerControllerRef, widget.controller)) {
      return;
    }
    _bannerControllerRef = widget.controller;
    _bannerResultsRef = results;
    widget.controller.maybePresentProgressionAwardBanner(
      TournamentCopy.of(context),
      progressionEnabled: widget.progressionEnabled,
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final controller = widget.controller;
    final results = controller.results;
    final epoch = controller.accountStateEpoch;
    final total = tournamentInt(results['all']);
    final games = results['games'];
    final published = total != null;
    final onTime = results['onTimeAwarded'] == true;
    final share =
        controller.resultsError == null &&
            results['seriesId'] == controller.seriesId
        ? TournamentShareData.fromPublished(
            result: results,
            date: controller.activeManifestUtcDate,
            verified: controller.sessionAuth?.cachedAccess?.isVerified == true,
          )
        : null;
    return _Page(
      title: copy.resultsTitle,
      onBack: () => unawaited(
        _continueTournamentResult(context, controller, controller.showHome),
      ),
      backLoading: controller.homeActionInFlight,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          const Icon(
            Icons.emoji_events_rounded,
            color: GameTokens.scoreGlow,
            size: 36,
          ),
          const SizedBox(height: 8),
          Text(
            copy.verifiedScore,
            style: const TextStyle(color: GameTokens.textMuted),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              published ? copy.groupedScore(total) : '—',
              key: const Key('results-score'),
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                color: GameTokens.scoreGlow,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (!published)
            Text(
              copy.resultsPending,
              style: const TextStyle(color: GameTokens.danger),
            ),
          if (controller.resultsError != null)
            Text(
              copy.forError(controller.resultsError),
              style: const TextStyle(color: GameTokens.textMuted),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: (onTime ? GameTokens.success : GameTokens.textMuted)
                    .withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                child: Text(
                  onTime ? copy.onTime : copy.onTimeMissing,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: onTime
                        ? GameTokens.success
                        : GameTokens.textSecondary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          _Pips(
            completed: published ? 6 : controller.day?.completedGames ?? 0,
            current: null,
          ),
          const SizedBox(height: 12),
          if (games is List)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final item in games)
                  if (item is Map)
                    _StageChip(
                      label: item['label']?.toString() ?? '',
                      value: tournamentInt(item['score']),
                      copy: copy,
                    ),
              ],
            ),
          const SizedBox(height: 12),
          _ScoreLine(label: copy.easy, value: tournamentInt(results['easy'])),
          _ScoreLine(
            label: copy.medium,
            value: tournamentInt(results['medium']),
          ),
          _ScoreLine(label: copy.hard, value: tournamentInt(results['hard'])),
          const SizedBox(height: 18),
          PzdLoadingButton(
            key: const Key('leaderboard'),
            loading: controller.leaderboardActionInFlight || controller.busy,
            onPressed: () => unawaited(
              _continueTournamentResult(
                context,
                controller,
                controller.openWeekly,
              ),
            ),
            child: Text(copy.viewLeaderboard),
          ),
          if (share != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('tournament-challenge-share'),
              onPressed: () => openSharePreview(
                context,
                controller: controller,
                expectedEpoch: epoch,
                copy: copy,
                tournament: share,
              ),
              icon: const Icon(Icons.share),
              label: Text(copy.pick('Take the challenge', 'Meydan Oku')),
            ),
          ],
          const SizedBox(height: 10),
          PzdLoadingButton(
            key: const Key('practice'),
            variant: PzdLoadingButtonVariant.outlined,
            loading: controller.homeActionInFlight,
            onPressed: () => unawaited(
              _continueTournamentResult(
                context,
                controller,
                () => _openPractice(context, controller),
              ),
            ),
            child: Text(copy.practice),
          ),
          const SizedBox(height: 4),
          PzdLoadingButton(
            key: const Key('return-home'),
            variant: PzdLoadingButtonVariant.text,
            loading: controller.homeActionInFlight,
            onPressed: () => unawaited(
              _continueTournamentResult(
                context,
                controller,
                controller.showHome,
              ),
            ),
            child: Text(copy.returnHome),
          ),
          if (published && controller.resultsError == null)
            const PzdAdSlot(
              key: Key('tournament-results-adaptive-banner'),
              placement: PzdAdPlacement.tournamentResultsBanner,
              topGap: 24,
              horizontalPadding: 0,
            ),
        ],
      ),
    );
  }
}

/// Intermediate tournament boards have authoritative server cutoffs; do
/// not delay the timed continuation unless all deadlines are verifiable.
/// Final published results have no active board to interrupt.
Future<void> _continueTournamentResult(
  BuildContext context,
  TournamentController controller,
  FutureOr<void> Function() action, {
  bool timedContinuation = false,
}) async {
  final manager = controller.ads;
  if (manager == null) {
    await action();
    return;
  }
  final place = controller.route.place;
  final id = controller.seriesId;
  final ordinal = controller.day?.ordinal;
  final accountEpoch = controller.accountStateEpoch;
  bool current() =>
      context.mounted &&
      (ModalRoute.of(context)?.isCurrent ?? true) &&
      controller.route.place == place &&
      controller.seriesId == id &&
      controller.day?.ordinal == ordinal &&
      controller.accountStateEpoch == accountEpoch;
  bool safe() =>
      !timedContinuation &&
      !controller.hasPendingCommand &&
      !controller.moveInFlight;
  await manager.continueAfterResult(
    boundary: controller.adCompletionBoundary,
    stillCurrent: current,
    safeToPresent: safe,
    action: action,
  );
}

final class _RecoveryScreen extends StatelessWidget {
  const _RecoveryScreen({required this.controller});

  final TournamentController controller;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final code = controller.errorCode;
    return Scaffold(
      body: ArcadeBackdrop(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  copy.appTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Text(copy.forError(code), textAlign: TextAlign.center),
                if (code != null && code.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    '${copy.reference}: $code',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: GameTokens.textMuted),
                  ),
                ],
                const Spacer(),
                PzdLoadingButton(
                  loading:
                      controller.recoverInFlight || controller.retryInFlight,
                  onPressed: controller.recover,
                  child: Text(
                    controller.hasPendingCommand
                        ? copy.retrySame
                        : copy.tryAgain,
                  ),
                ),
                const SizedBox(height: 8),
                PzdLoadingButton(
                  key: const Key('recovery-practice'),
                  variant: PzdLoadingButtonVariant.text,
                  loading: controller.homeActionInFlight,
                  onPressed: () async {
                    await controller.showHome();
                    if (context.mounted) _openPractice(context, controller);
                  },
                  child: Text(copy.practice),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

final class _Page extends StatelessWidget {
  const _Page({
    required this.title,
    required this.onBack,
    required this.child,
    this.backLoading = false,
  });

  final String title;
  final VoidCallback onBack;
  final Widget child;
  final bool backLoading;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ArcadeBackdrop(
        child: SafeArea(
          child: Column(
            children: [
              Row(
                children: [
                  PzdLoadingIconButton(
                    key: const Key('nav-back'),
                    tooltip: TournamentCopy.of(context).back,
                    loading: backLoading,
                    onPressed: onBack,
                    icon: const Icon(Icons.arrow_back),
                  ),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

Color _homeCompletionTone(int ordinal) => ordinal <= 3
    ? GameTokens.scoreGlow
    : ordinal <= 5
    ? GameTokens.diamondFill
    : GameTokens.easyAccent;

final class _Pips extends StatelessWidget {
  const _Pips({
    required this.completed,
    required this.current,
    this.homePresentation = false,
  });

  final int completed;
  final int? current;

  /// Home-only numeric labels and owner-approved completion colors. Other screens keep
  /// protocol ordinal labels and difficulty colors.
  final bool homePresentation;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 1; i <= 6; i++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                key: ValueKey(
                  homePresentation ? 'home-pip-$i' : 'board-pip-$i',
                ),
                children: [
                  Text(
                    homePresentation
                        ? '$i'
                        : (tournamentOrdinalLabels[i] ?? ''),
                    style: TextStyle(
                      fontSize: 10,
                      color: homePresentation && i <= completed
                          ? _homeCompletionTone(i)
                          : GameTokens.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: i <= completed
                          ? (homePresentation
                                ? _homeCompletionTone(i)
                                : _tone(tournamentOrdinalLabels[i]))
                          : GameTokens.surfaceHigh,
                      borderRadius: BorderRadius.circular(4),
                      border: i == current
                          ? Border.all(color: GameTokens.textPrimary, width: 1)
                          : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

final class _ScoreHero extends StatelessWidget {
  const _ScoreHero({
    required this.label,
    required this.value,
    required this.copy,
    this.compact = false,
  });

  final String label;
  final int? value;
  final TournamentCopy copy;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: GameTokens.surface,
        borderRadius: BorderRadius.circular(GameTokens.radiusMd),
        border: Border.all(color: GameTokens.border),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(color: GameTokens.textSecondary),
              ),
            ),
            Text(
              value == null ? '—' : copy.groupedScore(value!),
              style: TextStyle(
                color: GameTokens.scoreGlow,
                fontWeight: FontWeight.w800,
                fontSize: compact ? 22 : 32,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

final class _StageChip extends StatelessWidget {
  const _StageChip({
    required this.label,
    required this.value,
    required this.copy,
  });

  final String label;
  final int? value;
  final TournamentCopy copy;

  @override
  Widget build(BuildContext context) {
    final tone = _tone(label);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: tone.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(GameTokens.radiusMd),
        border: Border.all(color: tone.withValues(alpha: 0.7)),
      ),
      child: SizedBox(
        width: 96,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(color: tone, fontWeight: FontWeight.w800),
              ),
              Text(
                value == null ? '—' : copy.groupedScore(value!),
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

final class _ScoreLine extends StatelessWidget {
  const _ScoreLine({required this.label, required this.value});

  final String label;
  final int? value;

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            value == null ? '—' : copy.groupedScore(value!),
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }
}

final class _IdleClock extends StatefulWidget {
  const _IdleClock({
    super.key,
    required this.label,
    required this.deadlineMs,
    required this.serverNowMs,
    required this.syncedAt,
  });

  final String label;
  final int? deadlineMs;
  final int? serverNowMs;
  final DateTime? syncedAt;

  @override
  State<_IdleClock> createState() => _IdleClockState();
}

final class _IdleClockState extends State<_IdleClock> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final deadline = widget.deadlineMs;
    final serverNow = widget.serverNowMs;
    final synced = widget.syncedAt;
    if (deadline == null || serverNow == null || synced == null) {
      return const SizedBox.shrink();
    }
    final elapsed = DateTime.now().difference(synced).inMilliseconds;
    final leftMs = deadline - (serverNow + elapsed);
    final left = Duration(milliseconds: leftMs < 0 ? 0 : leftMs);
    final text =
        '${widget.label} ${left.inMinutes}:${(left.inSeconds % 60).toString().padLeft(2, '0')}';
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: const TextStyle(color: GameTokens.textSecondary),
    );
  }
}

Color _tone(String? label) {
  if (label == null) return GameTokens.accent;
  if (label.startsWith('E')) return GameTokens.easyAccent;
  if (label.startsWith('M')) return GameTokens.mediumAccent;
  if (label.startsWith('H')) return GameTokens.hardAccent;
  return GameTokens.accent;
}

final class _GuestSessionRecoverySheet extends StatefulWidget {
  const _GuestSessionRecoverySheet({
    required this.recovery,
    required this.onRecovered,
    this.onExplicitNewGuest,
    this.onRetryNetwork,
    this.coordinator,
    this.sessionAuth,
    this.crashReporter,
    this.api,
  });

  final GuestSessionRecovery recovery;
  final Future<void> Function(GuestAccess access) onRecovered;
  final Future<void> Function(GuestAccess access)? onExplicitNewGuest;
  final Future<bool> Function()? onRetryNetwork;
  final AuthCoordinator? coordinator;
  final GuestAuthClient? sessionAuth;
  final CrashReporter? crashReporter;
  final UatApi? api;

  @override
  State<_GuestSessionRecoverySheet> createState() =>
      _GuestSessionRecoverySheetState();
}

final class _GuestSessionRecoverySheetState
    extends State<_GuestSessionRecoverySheet> {
  var _busy = false;
  String? _status;
  String? _error;

  Future<void> _recover(AuthProviderKind provider) async {
    final coordinator = widget.coordinator;
    final expected = widget.recovery.expectedPlayerId;
    if (coordinator == null || expected == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _status = null;
    });
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'guest_recovery_provider_started',
          requestId: widget.recovery.lastRequestId,
          errorCode: widget.recovery.code,
        ),
      ),
    );
    try {
      final AuthFlowResult result;
      if (widget.recovery.pendingLink != null) {
        result = await coordinator.recoverPendingLink(provider);
      } else {
        result = await coordinator.recoverKnownPlayer(
          provider: provider,
          expectedPlayerId: expected,
        );
      }
      if (!mounted) return;
      if (result.outcome == AuthFlowOutcome.loggedIn && result.access != null) {
        await widget.onRecovered(result.access!);
        if (mounted) Navigator.pop(context);
        return;
      }
      setState(() {
        _busy = false;
        _error = result.errorCode ?? 'RECOVERY_FAILED';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'RECOVERY_FAILED';
      });
    }
  }

  Future<void> _retryNetwork() async {
    final retry = widget.onRetryNetwork;
    if (retry == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _status = null;
    });
    try {
      final cleared = await retry();
      if (!mounted) return;
      if (cleared) {
        Navigator.pop(context);
        return;
      }
      setState(() {
        _busy = false;
        _error = widget.recovery.code;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = widget.recovery.code;
      });
    }
  }

  Future<void> _confirmStartNewGuest() async {
    final auth = widget.sessionAuth;
    final onNew = widget.onExplicitNewGuest;
    if (auth == null || onNew == null || _busy) return;
    if (!widget.recovery.allowsExplicitNewGuest) return;

    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'guest_explicit_new_prompt',
          requestId: widget.recovery.lastRequestId,
          errorCode: widget.recovery.code,
        ),
      ),
    );

    final copy = TournamentCopy.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(copy.startAsNewGuestConfirmTitle),
        content: Text(
          copy.startAsNewGuestConfirmBody,
          key: const Key('guest-recovery-new-guest-confirm-body'),
        ),
        actions: [
          TextButton(
            key: const Key('guest-recovery-new-guest-cancel'),
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(copy.cancel),
          ),
          FilledButton(
            key: const Key('guest-recovery-new-guest-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(copy.startAsNewGuest),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (confirmed != true) {
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.info,
            code: LogCode.screenOpened,
            operation: 'guest_explicit_new_cancelled',
            requestId: widget.recovery.lastRequestId,
            errorCode: widget.recovery.code,
          ),
        ),
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _status = null;
    });
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.authRefreshSucceeded,
          operation: 'guest_explicit_new_confirmed',
          requestId: widget.recovery.lastRequestId,
          errorCode: widget.recovery.code,
        ),
      ),
    );
    try {
      final access = await auth.replaceWithExplicitNewGuest();
      await onNew(access);
      if (mounted) Navigator.pop(context);
    } on GuestAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.code;
      });
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.warning,
            code: LogCode.authRefreshFailed,
            operation: 'guest_explicit_new_failed',
            requestId: auth.lastAuthRequestId,
            errorCode: error.code,
          ),
        ),
      );
    }
  }

  Future<void> _sendDiagnostics() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
      _error = null;
    });
    try {
      final result = await sendStagingManualDiagnostics(
        operation: 'guest_recovery_manual_report',
        requestId: widget.recovery.lastRequestId,
        errorCode: widget.recovery.code,
        crashReporter: widget.crashReporter,
        api: widget.api,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        if (result.serverDelivered || result.crashlyticsRecorded) {
          _status = result.userMessage;
        } else {
          _error = result.userMessage;
        }
      });
    } finally {
      if (mounted && _busy) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = TournamentCopy.of(context);
    final canProvider =
        widget.recovery.canAttemptProviderRecover && widget.coordinator != null;
    final canNewGuest =
        widget.recovery.allowsExplicitNewGuest &&
        widget.sessionAuth != null &&
        widget.onExplicitNewGuest != null;
    final transient = widget.recovery.isTransientNetwork;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              copy.sessionRecoveryTitle,
              key: const Key('guest-recovery-title'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              transient
                  ? copy.sessionRecoveryTransient
                  : copy.sessionRecoveryRequired,
              key: const Key('guest-recovery-body'),
            ),
            const SizedBox(height: 8),
            Text(
              widget.recovery.code,
              key: const Key('guest-recovery-code'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
            if (widget.recovery.lastRequestId != null) ...[
              const SizedBox(height: 4),
              SelectableText(
                'requestId=${widget.recovery.lastRequestId}',
                key: const Key('guest-recovery-request-id'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 16),
            if (transient) ...[
              PzdLoadingButton(
                key: const Key('guest-recovery-retry-network'),
                loading: _busy,
                onPressed: () => unawaited(_retryNetwork()),
                child: Text(copy.retryConnection),
              ),
              const SizedBox(height: 8),
            ],
            if (canProvider) ...[
              Text(
                copy.recoverMyAccount,
                key: const Key('guest-recovery-recover-label'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              PzdLoadingButton(
                key: const Key('guest-recovery-google'),
                loading: _busy,
                onPressed: () => unawaited(_recover(AuthProviderKind.google)),
                child: Text(copy.continueWithGoogle),
              ),
              const SizedBox(height: 8),
              PzdLoadingButton(
                key: const Key('guest-recovery-apple'),
                loading: _busy,
                onPressed: () => unawaited(_recover(AuthProviderKind.apple)),
                child: Text(copy.continueWithApple),
              ),
              const SizedBox(height: 8),
            ],
            if (canNewGuest) ...[
              PzdLoadingButton(
                key: const Key('guest-recovery-new-guest'),
                variant: PzdLoadingButtonVariant.tonal,
                loading: _busy,
                onPressed: () => unawaited(_confirmStartNewGuest()),
                child: Text(copy.startAsNewGuest),
              ),
              const SizedBox(height: 8),
            ],
            PzdLoadingButton(
              key: const Key('guest-recovery-send-diagnostics'),
              variant: PzdLoadingButtonVariant.outlined,
              loading: _busy,
              onPressed: () => unawaited(_sendDiagnostics()),
              child: Text(copy.sendDiagnosticsRecovery),
            ),
            const SizedBox(height: 8),
            TextButton(
              key: const Key('guest-recovery-practice'),
              onPressed: _busy ? null : () => Navigator.pop(context),
              child: Text(copy.practice),
            ),
            if (_status != null) ...[
              const SizedBox(height: 8),
              Text(_status!, key: const Key('guest-recovery-diag-status')),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, key: const Key('guest-recovery-error')),
            ],
          ],
        ),
      ),
    );
  }
}
