import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../advertising/pzd_ad_manager.dart';

import 'package:flutter/foundation.dart';
import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:flutter/services.dart';
import 'package:puzzle_duel_mobile/application/action_single_flight.dart';
import 'package:puzzle_duel_mobile/application/game_constants.dart';
import 'package:puzzle_duel_mobile/application/game_session.dart';
import 'package:puzzle_duel_mobile/presentation/audio/game_sfx.dart';
import 'package:puzzle_duel_mobile/presentation/debug/interaction_perf.dart';
import 'package:puzzle_duel_mobile/presentation/feedback/app_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/gameplay2_practice_feedback.dart';
import 'package:puzzle_duel_mobile/presentation/gameplay2/practice_celestial_feedback_config.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_award_notify_store.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_award_receipt.dart';
import 'package:puzzle_duel_mobile/badges/local/badge_sync_repository.dart';
import 'package:puzzle_duel_mobile/badges/local/local_badge_ledger.dart';
import 'package:puzzle_duel_mobile/badges/local/practice_badge_reconcile.dart';
import 'package:puzzle_duel_mobile/tournament/guest_auth.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/local_settings.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/provider_photo.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';
import 'package:puzzle_duel_mobile/tournament/personal_records_repository.dart';
import 'package:puzzle_duel_mobile/tournament/practice_store.dart';
import 'package:puzzle_duel_mobile/tournament/ranked_rules.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_home_snapshot.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_nav.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_request_policy.dart';
import 'package:puzzle_duel_mobile/tournament/uat_api.dart';
import 'package:puzzle_duel_mobile/tournament/wombo_completion_outbox.dart';
import 'package:puzzle_duel_mobile/tournament/guest_session_recovery.dart';
import 'package:puzzle_duel_mobile/tournament/same_device_recovery.dart';
import 'package:puzzle_duel_mobile/tournament/advance_recovery_store.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_command_queue.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_prediction_config.dart';
import 'package:puzzle_duel_mobile/tournament/weekly_tournament_overview.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Local features vs authoritative Tournament refresh.
enum TournamentSyncState { idle, syncing, ready, degraded }

/// Why a Tournament refresh was requested. Banner UX depends on this origin.
enum TournamentRefreshOrigin {
  /// Automatic launch refresh: silent on success; red banner on failure.
  startup,

  /// Explicit Home pull: blue loading/completed; red on failure.
  pullToRefresh,

  /// Other non-user refreshes: silent success; user-relevant errors only.
  background,
}

/// Local UAT identity. The bearer is issued by the UAT server, not by the app.
final class UatConfig {
  const UatConfig({
    required this.baseUrl,
    required this.bearer,
    required this.playerLabel,
    this.stagingSessionBinding,
  });

  /// Stable guest subject binding; only set in explicit staging mode.
  final String? stagingSessionBinding;
  final String baseUrl;
  final String bearer;
  final String playerLabel;
}

abstract class TournamentHaptics {
  void selection();
  void accepted();
  void rejected();
  void cleared();
  void completed();
}

final class DeviceTournamentHaptics implements TournamentHaptics {
  DeviceTournamentHaptics({this.enabled = _yes, this.successAllowed = _yes});

  static bool _yes() => true;

  final bool Function() enabled;
  final bool Function() successAllowed;

  @override
  void selection() {
    if (enabled()) HapticFeedback.selectionClick();
  }

  @override
  void accepted() {
    if (enabled()) HapticFeedback.lightImpact();
  }

  @override
  void rejected() {
    if (enabled()) HapticFeedback.heavyImpact();
  }

  @override
  void cleared() {
    if (enabled() && successAllowed()) HapticFeedback.mediumImpact();
  }

  @override
  void completed() {
    if (enabled() && successAllowed()) HapticFeedback.heavyImpact();
  }
}

final class SilentTournamentHaptics implements TournamentHaptics {
  const SilentTournamentHaptics();

  @override
  void selection() {}

  @override
  void accepted() {}

  @override
  void rejected() {}

  @override
  void cleared() {}

  @override
  void completed() {}
}

final class _QuietSfx extends GameSfx {
  @override
  bool muted = true;

  @override
  bool get isPrepared => true;

  @override
  Future<void> prepare() async {}

  @override
  void play(GameSfxEvent event) {}
}

final class TournamentController extends ChangeNotifier {
  TournamentController({
    required this.config,
    required this.stateDirectory,
    required this.identity,
    UatApi? api,
    SameDeviceRecovery? deviceRecovery,
    TournamentHaptics? haptics,
    GameSfx? sfx,
    LocalSettings? settings,
    LocalKvStore? kv,
    this.sessionAuth,
    GuestSessionRecovery? initialSessionRecovery,
    this._reduceMotion,
  }) : api =
           api ??
           UatApi(
             baseUrl: UatApi.apiOrigin(config.baseUrl),
             bearer: config.bearer,
           ),
       _deviceRecovery = deviceRecovery ?? const SameDeviceRecovery(),
       haptics = haptics ?? DeviceTournamentHaptics(),
       sfx = sfx ?? _QuietSfx(),
       settings = settings ?? LocalSettings.load(stateDirectory),
       _kv = kv ?? DirectoryKvStore(stateDirectory),
       _stateFile = File('${stateDirectory.path}/pzd-uat-session.json') {
    _progressionAwardNotifyStore = ProgressionAwardNotifyStore(_kv);
    session.addListener(_onSessionResolution);
    if (initialSessionRecovery != null) {
      _applySessionRecovery(initialSessionRecovery);
    }
  }

  final UatConfig config;
  final Directory stateDirectory;
  final PracticeIdentityStore identity;

  /// When set, guest accounts are gated before ranked claim (PZD-27).
  final GuestAuthClient? sessionAuth;
  final UatApi api;
  final TournamentHaptics haptics;
  final GameSfx sfx;
  final LocalSettings settings;
  final bool Function()? _reduceMotion;
  final LocalKvStore _kv;
  final File _stateFile;
  final GameSession session = GameSession();
  PzdAdManager? ads;
  int? adCompletionBoundary;
  int _adCompletionEpoch = 0;
  final TournamentCommandQueue _commandQueue = TournamentCommandQueue();
  late final TournamentCommandJournal _commandJournal =
      TournamentCommandJournal(_kv);
  late final TournamentHomeSnapshotStore _homeSnapshots =
      TournamentHomeSnapshotStore(_kv);
  late final AdvanceRecoveryStore _advanceRecovery = AdvanceRecoveryStore(_kv);
  final ActionSingleFlight<void> _advanceFlight = ActionSingleFlight<void>();
  final ActionSingleFlight<void> _manifestFlight = ActionSingleFlight<void>();
  final ActionSingleFlight<void> _resumeFlight = ActionSingleFlight<void>();
  final ActionSingleFlight<void> _resultsFlight = ActionSingleFlight<void>();
  final ActionSingleFlight<void> _retryFlight = ActionSingleFlight<void>();
  final ActionSingleFlight<void> _recoverFlight = ActionSingleFlight<void>();
  final ActionSingleFlight<void> _rankedEntryFlight =
      ActionSingleFlight<void>();
  final ActionSingleFlight<void> _homeFlight = ActionSingleFlight<void>();
  int _leaderboardOpens = 0;
  Map<String, Object?>? _lastAdvanceAdmission;
  Map<String, AdvanceRejectRecord> _advanceRejects = {};

  /// Practice persistence for the active guest or verified player scope.
  PracticeStore practiceStore() => PracticeStore(
    directory: stateDirectory,
    store: _kv,
    scope: identity.activeScope,
    identity: identity,
  );

  late final PersonalRecordsRepository personalRecords =
      PersonalRecordsRepository(
        kv: _kv,
        api: api,
        sessionAuth: sessionAuth,
        practiceStore: practiceStore,
      );

  late final WomboCompletionOutbox womboCompletions = WomboCompletionOutbox(_kv);
  final _womboCompletionStates = <String, WomboCompletionState>{};
  final _womboConfirmations = <String, WomboConfirmation>{};
  Future<void>? _womboSyncFlight;
  Timer? _womboRetryTimer;
  int? _womboSyncEpoch;
  int? _womboSyncRequestedEpoch;

  WomboCompletionState? womboCompletionState(String completionId) =>
      _womboCompletionStates[completionId];

  WomboConfirmation? womboConfirmation(String completionId) =>
      _womboConfirmations[completionId];

  void _applyWomboReceipt(int epoch, Map<String, Object?> receipt) {
    if (_disposed || epoch != accountStateEpoch) return;
    final confirmed = WomboConfirmation.fromValidatedReceipt(receipt);
    _womboCompletionStates[confirmed.completionId] = WomboCompletionState.confirmed;
    _womboConfirmations[confirmed.completionId] = confirmed;
    final snap = ProgressionMath.snapshotForXp(confirmed.totalXP);
    PublicProfileCache.instance.replaceProgression(
      epoch,
      PrivateProgression(
        level: snap.level,
        frameTier: snap.frameTier,
        totalXP: snap.totalXp,
        xpIntoLevel: snap.xpIntoLevel,
        xpRequiredForNextLevel: snap.levelCost,
        ruleVersion: confirmed.ruleVersion,
        revision: confirmed.revision,
      ),
    );
  }

  /// Verified player proof sync is independent of ranked gameplay state.
  /// The captured access token cannot be replaced by another account's token
  /// during connection establishment. Offline failures retain the durable proof.
  Future<void> syncWomboCompletions() async {
    if (_disposed || !_appForeground || !identity.isAuthenticated) return;
    final epoch = accountStateEpoch;
    final scope = identity.activeScope;
    final auth = sessionAuth;
    if (scope.kind != PracticeIdentityKind.player || auth == null) return;
    bool current() => _badgeWorkStillActive(epoch, scope) && _appForeground;
    if (_womboSyncFlight != null && _womboSyncEpoch == epoch) {
      _womboSyncRequestedEpoch = epoch;
      await _womboSyncFlight;
      return;
    }
    _womboRetryTimer?.cancel();
    late final Future<void> operation;
    operation = () async {
      var retry = false;
      try {
        final records = await womboCompletions.records(scope);
        if (!current()) return;
        // Rehydrate the per-game durable receipt, but not confirmed profile
        // totals from local disk. Profile GET/live receipt owns that cache.
        for (final record in records) {
          if (!current()) return;
          _womboCompletionStates[record.proof.completionId] = record.state;
          final receipt = record.receipt;
          if (record.state == WomboCompletionState.confirmed && receipt != null) {
            _womboConfirmations[record.proof.completionId] =
                WomboConfirmation.fromValidatedReceipt(receipt);
          }
        }
        notifyListeners();
        if (!current()) return;
        retry = records.any(
          (record) => record.state == WomboCompletionState.pending,
        );
        if (!retry) return;
        final access = await auth.authenticate();
        if (!current() ||
            !access.isVerified ||
            PracticeIdentityScope.tryPlayer(access.playerId) != scope) {
          return;
        }
        await womboCompletions.sync(
          scope: scope,
          stillCurrent: current,
          post: (body) async {
            if (!current()) throw StateError('Wombo account changed');
            final response = await api.postWomboReplay(
              body,
              accessToken: access.accessToken,
            );
            return WomboReplayReply(response.status, response.map);
          },
          onConfirmed: (receipt) {
            if (!current()) return;
            _applyWomboReceipt(epoch, receipt);
            notifyListeners();
          },
          onRejected: (id) {
            if (!current()) return;
            _womboCompletionStates[id] = WomboCompletionState.rejected;
            notifyListeners();
          },
        );
        retry = await womboCompletions.hasPending(scope);
      } catch (_) {
        // Network/unavailable proof storage does not grant or erase XP.
      } finally {
        if (identical(_womboSyncFlight, operation)) {
          _womboSyncFlight = null;
          _womboSyncEpoch = null;
        }
        final requestedAgain = _womboSyncRequestedEpoch == epoch;
        if (requestedAgain) _womboSyncRequestedEpoch = null;
        if ((retry || requestedAgain) && current()) {
          _womboRetryTimer?.cancel();
          _womboRetryTimer = Timer(const Duration(seconds: 30), () {
            unawaited(syncWomboCompletions());
          });
        }
      }
    }();
    _womboSyncFlight = operation;
    _womboSyncEpoch = epoch;
    await operation;
  }

  late final LocalBadgeLedger localBadgeLedger = LocalBadgeLedger(
    store: _kv,
    identity: identity,
  );

  late final BadgeSyncRepository badgeSync = BadgeSyncRepository(
    api: api,
    sessionAuth: sessionAuth,
    ledger: localBadgeLedger,
    onSynced: noteBadgeProgressChanged,
  );

  /// Bumps after local badge evidence or a successful verified badge sync.
  int badgeProgressRevision = 0;

  void noteBadgeProgressChanged() {
    badgeProgressRevision++;
    PublicProfileCache.instance.invalidate(accountStateEpoch);
    notifyListeners();
  }

  /// Record one terminal practice completion for guest-compatible badges.
  /// Does not wait for network sync and never blocks gameplay or results.
  Future<void> recordCompletedPracticeBadge({
    required String completionId,
    required int completedAtMs,
    required String difficulty,
    required String rulesVersion,
    required String generatorVersion,
    PracticeIdentityScope? expectedScope,
    int? expectedEpoch,
  }) async {
    final epoch = expectedEpoch ?? accountStateEpoch;
    final scope = expectedScope ?? identity.activeScope;
    if (!_badgeWorkStillActive(epoch, scope)) return;
    await localBadgeLedger.recordPracticeCompletion(
      completionId: completionId,
      completedAtMs: completedAtMs,
      difficulty: difficulty,
      rulesVersion: rulesVersion,
      generatorVersion: generatorVersion,
      expectedScope: scope,
    );
    if (!_badgeWorkStillActive(epoch, scope)) return;
    noteBadgeProgressChanged();
    unawaited(badgeSync.scheduleSyncIfNeeded());
  }

  /// Authorized guest link only. Guest practice history is not auto-merged
  /// into an unrelated verified account.
  Future<void> reconcileGuestPracticeBadgesForAdoption(
    String guestLocalId,
  ) async {
    final epoch = accountStateEpoch;
    final scope = identity.activeScope;
    if (scope.kind != PracticeIdentityKind.player) return;
    if (!_badgeWorkStillActive(epoch, scope)) return;
    final adopted = await localBadgeLedger.hasAuthorizedGuestAdoption(
      sourceGuestLocalId: guestLocalId,
      targetPlayerId: scope.id,
    );
    if (!adopted || !_badgeWorkStillActive(epoch, scope)) return;
    final records = await PracticeStore(
      directory: stateDirectory,
      store: _kv,
      scope: PracticeIdentityScope.guest(guestLocalId),
      identity: identity,
    ).load();
    if (!_badgeWorkStillActive(epoch, scope)) return;
    await reconcilePracticeBadgeHistory(
      ledger: localBadgeLedger,
      records: records,
      expectedScope: scope,
      stillActive: () => _badgeWorkStillActive(epoch, scope),
    );
  }

  Future<void> reconcilePracticeBadgeHistoryForActiveScope() async {
    final epoch = accountStateEpoch;
    final scope = identity.activeScope;
    if (!_badgeWorkStillActive(epoch, scope)) return;
    final records = await practiceStore().load();
    if (!_badgeWorkStillActive(epoch, scope)) return;
    await reconcilePracticeBadgeHistory(
      ledger: localBadgeLedger,
      records: records,
      expectedScope: scope,
      stillActive: () => _badgeWorkStillActive(epoch, scope),
    );
    if (!_badgeWorkStillActive(epoch, scope)) return;
    noteBadgeProgressChanged();
    unawaited(badgeSync.scheduleSyncIfNeeded());
  }

  bool _badgeWorkStillActive(int epoch, PracticeIdentityScope scope) {
    return !_disposed &&
        accountStateEpoch == epoch &&
        identity.activeScope == scope;
  }

  /// Guest history is reconciled only after a successful authorized adoption.
  Future<void> adoptGuestBadgesAndReconcile({
    required String guestLocalId,
    required String targetPlayerId,
  }) async {
    final epoch = accountStateEpoch;
    final scope = identity.activeScope;
    final adopted = await localBadgeLedger.adoptGuestProgressIntoActivePlayer(
      BadgeGuestAdoptionAuthorization(
        sourceGuestLocalId: guestLocalId,
        targetPlayerId: targetPlayerId,
      ),
    );
    if (!adopted || !_badgeWorkStillActive(epoch, scope)) return;
    await reconcileGuestPracticeBadgesForAdoption(guestLocalId);
    if (!_badgeWorkStillActive(epoch, scope)) return;
    await reconcilePracticeBadgeHistoryForActiveScope();
    if (!_badgeWorkStillActive(epoch, scope)) return;
    await badgeSync.scheduleSyncIfNeeded(force: true);
  }

  TournamentRoute route = const TournamentRoute();
  TournamentDay? day;
  Map<String, Object?> board = const {};
  Map<String, Object?> results = const {};
  Map<String, Object?> leaderboard = const {};
  Map<String, Object?> leagueStandings = const {};
  Map<String, Object?> leagueSummit = const {};
  bool leagueSummitInFlight = false;
  String? nextCursor;
  String? seriesId;
  String category = 'ALL';
  String? weekStart;
  List<String> weeks = const [];
  bool weeklyFinal = false;

  /// True once local identity/settings are ready. Practice never waits for HTTP.
  bool localReady = false;

  /// Authoritative Tournament refresh lifecycle (independent of [localReady]).
  TournamentSyncState tournamentSync = TournamentSyncState.idle;

  /// Last successful Home summary for the active identity (may be stale).
  TournamentHomeSnapshot? homeSnapshot;
  bool homeSnapshotStale = false;

  /// PZD-55 account-scoped weekly hub (null until first successful fetch).
  WeeklyTournamentOverview? weeklyOverview;

  /// Home calendar selection only — independent of active gameplay series date.
  String? selectedTournamentDate;

  /// UTC date of the active claimed/resumed series (snapshot / resume identity).
  /// Never inferred from Home selection alone; set only after a successful claim.
  String? activeManifestUtcDate;

  bool weeklyOverviewLoading = false;

  /// True after a calendar fetch failure until the next successful overview.
  bool weeklyOverviewFailed = false;

  /// Cold-start Home can paint a stable first frame.
  /// Guest, authenticated, empty, and error calendars all wait for overview
  /// success or failure. Recovery can paint without ranked calendar data.
  bool get homePresentationReady {
    if (!localReady) return false;
    if (sessionRecoveryRequired) return true;
    return weeklyOverview != null || weeklyOverviewFailed;
  }

  /// Test-only: awaited at the start of [_hydrateHomeSnapshot] before disk I/O.
  @visibleForTesting
  Future<void> Function()? debugBeforeHomeSnapshotLoad;

  /// Test-only entry for delayed-hydration isolation regressions.
  @visibleForTesting
  Future<void> debugHydrateHomeSnapshot() => _hydrateHomeSnapshot();

  /// Test-only: whether same-device registration succeeded for this restore.
  @visibleForTesting
  bool get debugSameDeviceRegistered => _sameDeviceRegistered;

  /// Test-only identity of the adopted tournament session. Null before commit.
  @visibleForTesting
  String? get debugVerifiedSessionId => _verifiedSessionId;

  @visibleForTesting
  String? get debugVerifiedPlayerId => _verifiedSessionPlayerId;

  /// Test-only: a renewal timer belongs to the credentials published now.
  @visibleForTesting
  bool get debugSessionRenewalArmed => _sessionRenewalTimer != null;

  /// Test-only yield inside identity binding, before the player id is written.
  @visibleForTesting
  Future<void> Function()? debugBeforeIdentityBind;

  /// Test-only capture of session-recovery diagnostics, including bootstrap status.
  @visibleForTesting
  List<LogEvent>? debugSessionEvents;

  /// True when [tournamentEpoch]/[accountEpoch] still own presentation mutations.
  bool _ownsAccountPresentation({
    required int tournamentEpoch,
    required int accountEpoch,
    String? scopeKey,
  }) {
    if (tournamentEpoch != _tournamentEpoch) return false;
    if (accountEpoch != accountStateEpoch) return false;
    if (scopeKey != null && scopeKey != identity.activeScope.storageKey) {
      return false;
    }
    return true;
  }

  bool booting = true;
  bool busy = false;
  bool moveInFlight = false;
  String? noticeCode;
  String? errorCode;

  /// Tournament-area banner when refresh fails without blocking Practice.
  String? tournamentNoticeCode;
  String? resultsError;
  TournamentVerificationState? _resultsVerificationState;
  String? _resultsVerificationSeriesId;
  TournamentVerificationState? get resultsVerificationState =>
      _resultsVerificationSeriesId == seriesId ? _resultsVerificationState : null;
  set resultsVerificationState(TournamentVerificationState? value) {
    _resultsVerificationState = value;
    _resultsVerificationSeriesId = value == null ? null : seriesId;
  }
  int? scoreDelta;
  int? deadlineMs;
  int? serverNowMs;
  DateTime? syncedAt;

  Map<String, Object?>? _claim;
  Object? _pending;
  String? _pendingKey;
  final SameDeviceRecovery _deviceRecovery;
  String? _verifiedSessionPlayerId;
  String? _verifiedSessionId;
  bool _openedFreshSession = false;
  bool _sameDeviceRegistered = false;

  /// Last device-registration denial code (never fabricated).
  String? _deviceRegistrationDenial;
  int? _sessionExpiresAtMs;
  bool _renewingWriter = false;
  Timer? _sessionRenewalTimer;
  Future<bool>? _sessionRenewalInFlight;

  /// Bumped on gameplay-session invalidation so delayed renewals cannot apply
  /// or clear a newer in-flight renewal via [Future.whenComplete].
  int _sessionRenewalGeneration = 0;

  /// Single-flight readable-session recovery. A stale completion must not
  /// clear a newer attempt started after logout or account switch.
  /// Join requires the same session generation and account epoch.
  _ReadableRecoveryFlight? _readableRecovery;
  int _recoveryAttempt = 0;

  /// Set for the whole writer-establishment await, including claim and
  /// command submission. Automatic replacement checks this after every await.
  int _writerFence = 0;
  int _leaderboardRequest = 0;
  int _leagueSummitRequest = 0;

  /// Test clock for session expiry. Production uses the device clock.
  @visibleForTesting
  DateTime Function() debugUtcNow = DateTime.now;

  int get _nowMs => debugUtcNow().toUtc().millisecondsSinceEpoch;

  bool _appForeground = true;
  bool _disposed = false;
  Object? _activeAuthoritativeCommand;

  /// Captured with [_pending] so unknown-outcome retry can animate the accepted move.
  GameState? _pendingPreState;
  TournamentDynamicFunState? _pendingPreEnvelope;
  CelestialRankedPublicBoard? _pendingPreCelestial;
  CelestialRankedPublicBoard? _rankedPublicBoard;

  /// Authoritative Dynamic Fun envelope of [board]; null for legacy boards.
  TournamentDynamicFunState? _rankedEnvelope;

  /// True while the adopted series uses the ranked Dynamic Fun contract.
  bool get rankedDynamicFunActive => _rankedEnvelope != null;
  bool get rankedCelestialFlowActive => _rankedPublicBoard != null;
  bool get _serverTraceOnly =>
      rankedDynamicFunActive || rankedCelestialFlowActive;

  Gameplay2PracticeFeedbackController? _rankedCelestial;

  /// Test hook for the shared Celestial pipeline; production leaves it null.
  @visibleForTesting
  static Gameplay2PracticeFeedbackController Function({
    required bool hapticsEnabled,
  })?
  debugCelestialFactory;

  /// The exact Practice Celestial pipeline, driven by the authoritative
  /// ranked trace. Only Dynamic Fun series use it; legacy keeps its cues.
  Gameplay2PracticeFeedbackController? get rankedCelestial =>
      _serverTraceOnly ? _rankedCelestial : null;

  void _syncRankedCelestial() {
    if (!_serverTraceOnly ||
        !PracticeCelestialFeedbackConfig.enabled ||
        _rankedCelestial != null ||
        _disposed) {
      return;
    }
    final factory = debugCelestialFactory;
    final created = factory != null
        ? factory(hapticsEnabled: settings.haptics)
        : Gameplay2PracticeFeedbackController.forProductionPractice(
            hapticsEnabled: settings.haptics,
          );
    created.syncAudioMuted(!settings.sound);
    _rankedCelestial = created;
  }

  /// Subgame end cue: Celestial finale once per subgame, else legacy cue.
  void _subgameEndCue(TournamentPlace place) {
    final celestial = rankedCelestial;
    if (celestial != null) {
      celestial.handleGameEnded(
        identity: 'tournament-finale-${seriesId ?? ''}-${day?.ordinal ?? 0}',
      );
      return;
    }
    if (place == TournamentPlace.results) {
      sfx.play(GameSfxEvent.chainComplete);
    } else {
      sfx.play(GameSfxEvent.roundEnd);
    }
    _haptic((feel) => feel.completed());
  }

  void _rejectCue() {
    final celestial = rankedCelestial;
    if (celestial != null) {
      celestial.handleRejected();
    } else {
      sfx.play(GameSfxEvent.reject);
    }
  }

  int? _pendingOfferIndex;
  Coordinate? _pendingTap;
  int _tournamentEpoch = 0;
  Future<void>? _refreshInFlight;
  TournamentRefreshOrigin _refreshOrigin = TournamentRefreshOrigin.background;

  /// Destination after Practice-parity resolution + completion beat.
  TournamentPlace? _pendingAfterResolution;
  bool _awaitingResolutionNav = false;
  int _resolutionNavEpoch = 0;
  int? _pendingResolutionId;
  Timer? _resolutionHold;

  bool get hasPendingCommand =>
      _pending != null ||
      (TournamentPredictionConfig.enabled && !_commandQueue.isEmpty);

  bool get advanceInFlight => _advanceFlight.isRunning;
  bool get manifestActionInFlight =>
      _manifestFlight.isRunning || _rankedEntryFlight.isRunning;
  bool get resumeInFlight => _resumeFlight.isRunning;
  bool get resultsActionInFlight => _resultsFlight.isRunning;
  bool get retryInFlight => _retryFlight.isRunning;
  bool get recoverInFlight => _recoverFlight.isRunning;
  bool get homeActionInFlight => _homeFlight.isRunning;
  bool get leaderboardActionInFlight => _leaderboardOpens > 0;

  /// Staging prediction pipeline active (compile-time / test override).
  bool get predictionPipelineEnabled => TournamentPredictionConfig.enabled;

  /// Prediction queue depth (0 when flag OFF).
  int get predictionQueueDepth =>
      TournamentPredictionConfig.enabled ? _commandQueue.depth : 0;

  /// True when prediction input must pause (queue full or unknown outcome).
  bool get predictionInputPaused =>
      TournamentPredictionConfig.enabled &&
      (_commandQueue.isFull ||
          session.authoritativeOutcomeUnknown ||
          _commandQueue.snapshot.any(
            (c) => c.status == TournamentCommandStatus.unknown,
          ));

  /// Ranked play fenced after WRITER_NOT_AUTHORIZED until a new writer session.
  bool rankedWriterLocked = false;

  /// Guest must complete Apple/Google verification before claim (PZD-27).
  bool rankedAuthRequired = false;

  /// Refresh family revoked/expired or transient auth outage: Practice open.
  bool sessionRecoveryRequired = false;

  /// Single mutable recovery snapshot (binding / pending link / requestId).
  GuestSessionRecovery? activeSessionRecovery;

  /// Compatibility alias for Settings / older call sites.
  GuestSessionRecovery? get sessionRecovery => activeSessionRecovery;

  /// Set when the user explicitly requests ranked entry; consumed once after
  /// successful verification so claim is not auto-replayed.
  bool _pendingRankedEntryOnce = false;

  /// UI hook: present the authentication sheet without starting a claim.
  VoidCallback? onRequestRankedAuth;

  /// UI hook: sign out verified session and restore a guest Practice session.
  VoidCallback? onRequestSignOut;

  /// True while logout/login UI work is in flight (blocks duplicate taps).
  bool authUiBusy = false;

  /// Bumps when account type / player scope changes so Profile can refresh.
  int accountStateEpoch = 0;

  /// Centralized Top Banner feedback (exclusive transient notification channel).
  AppFeedbackNotice? appFeedback;
  int _appFeedbackGeneration = 0;

  late final ProgressionAwardNotifyStore _progressionAwardNotifyStore;
  int _progressionAwardPresentGeneration = 0;

  void setAuthUiBusy(bool value) {
    if (authUiBusy == value) return;
    authUiBusy = value;
    notifyListeners();
  }

  void markAccountStateUpdated() {
    accountStateEpoch++;
    _womboRetryTimer?.cancel();
    _womboCompletionStates.clear();
    _womboConfirmations.clear();
    _womboSyncRequestedEpoch = null;
    PublicProfileCache.instance.invalidate(accountStateEpoch);
    OwnPublicSettingsCoordinator.instance.reset();
    _progressionAwardPresentGeneration++;
    // Drop feedback tied to the previous account scope.
    final pendingFeedback = appFeedback;
    if (pendingFeedback != null &&
        pendingFeedback.accountEpoch < accountStateEpoch) {
      appFeedback = null;
    }
    // Fence before kick so in-flight work from the previous account cannot
    // mutate the newly published scope.
    personalRecords.fenceSync();
    localBadgeLedger.fence();
    badgeSync.fence();
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'profile_account_state_updated',
        ),
      ),
    );
    _kickPersonalRecordsSync();
    notifyListeners();
  }

  /// Non-blocking banner when results include a newly granted series XP award.
  ///
  /// Persistent account-scoped atomic claim by canonical source identity.
  /// Defers [notifyListeners] via microtask so ResultsScreen can call this
  /// from widget lifecycle safely. Disposal, account, route/result, and
  /// identity fences apply before and after the durable claim.
  void maybePresentProgressionAwardBanner(
    TournamentCopy copy, {
    bool? progressionEnabled,
  }) {
    if (_disposed) return;
    if (!(progressionEnabled ?? playerProgressionFeatureEnabled())) return;
    final receipt = ProgressionAwardReceipt.tryParse(
      results['progressionAward'],
    );
    if (receipt == null) return;
    final snap = ProgressionMath.snapshotForXp(receipt.awardedTotalXP);
    PublicProfileCache.instance.replaceProgression(
      accountStateEpoch,
      PrivateProgression(
        level: snap.level,
        frameTier: snap.frameTier,
        totalXP: snap.totalXp,
        xpIntoLevel: snap.xpIntoLevel,
        xpRequiredForNextLevel: snap.levelCost,
        ruleVersion: receipt.ruleVersion,
        revision: receipt.revision,
      ),
    );
    final seriesId = results['seriesId']?.toString().toLowerCase() ?? '';
    if (seriesId.isEmpty || seriesId != receipt.sourceId) return;
    final scope = identity.activeScope.storageKey;
    if (scope.isEmpty) return;
    final epochAtSchedule = accountStateEpoch;
    final presentGeneration = _progressionAwardPresentGeneration;
    final resultsRef = results;
    final message = copy.progressionSeriesXpAwardBanner(
      xpGranted: receipt.xpDelta,
      newLevel: receipt.awardedLevel,
      levelsGained: receipt.levelsGained,
    );
    final sourceKey = receipt.canonicalSourceKey;
    unawaited(() async {
      if (_disposed) return;
      if (_progressionAwardPresentGeneration != presentGeneration) return;
      if (accountStateEpoch != epochAtSchedule) return;
      if (!identical(results, resultsRef)) return;
      if (identity.activeScope.storageKey != scope) return;

      final claimed = await _progressionAwardNotifyStore.tryClaimNotification(
        accountScopeKey: scope,
        canonicalSourceKey: sourceKey,
      );
      if (!claimed) return;

      // Claim consumed a durable slot — only present if fences still hold.
      if (_disposed) return;
      if (_progressionAwardPresentGeneration != presentGeneration) return;
      if (accountStateEpoch != epochAtSchedule) return;
      if (!identical(results, resultsRef)) return;
      if (identity.activeScope.storageKey != scope) return;

      scheduleMicrotask(() {
        if (_disposed) return;
        if (_progressionAwardPresentGeneration != presentGeneration) return;
        if (accountStateEpoch != epochAtSchedule) return;
        if (!identical(results, resultsRef)) return;
        if (identity.activeScope.storageKey != scope) return;
        presentAppFeedback(
          kind: AppFeedbackKind.info,
          message: message,
          semanticsKey: 'progression-series-award',
        );
      });
    }());
  }

  /// Presents one transient Top Banner. Replaces any visible feedback.
  void presentAppFeedback({
    required AppFeedbackKind kind,
    required String message,
    String? semanticsKey,
  }) {
    final generation = ++_appFeedbackGeneration;
    appFeedback = AppFeedbackNotice(
      generation: generation,
      accountEpoch: accountStateEpoch,
      kind: kind,
      message: message,
      semanticsKey: semanticsKey,
    );
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'app_feedback_presented',
          errorCode: switch (kind) {
            AppFeedbackKind.info => 'INFO',
            AppFeedbackKind.warning => 'WARNING',
            AppFeedbackKind.success => 'SUCCESS',
          },
        ),
      ),
    );
    notifyListeners();
  }

  /// Clears feedback only when [generation] still owns the active notice.
  void clearAppFeedback(int generation) {
    if (appFeedback?.generation != generation) return;
    appFeedback = null;
    notifyListeners();
  }

  /// User/gesture/auto dismiss of feedback [generation] only (idempotent).
  ///
  /// Stale callbacks must pass the generation they own — never clear a newer
  /// [appFeedback] instance that replaced the original.
  void dismissAppFeedback({required String reason, required int generation}) {
    final current = appFeedback;
    if (current == null || current.generation != generation) return;
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: reason == 'gesture'
              ? 'app_feedback_dismissed_gesture'
              : 'app_feedback_dismissed_auto',
          errorCode: switch (current.kind) {
            AppFeedbackKind.info => 'INFO',
            AppFeedbackKind.warning => 'WARNING',
            AppFeedbackKind.success => 'SUCCESS',
          },
        ),
      ),
    );
    clearAppFeedback(generation);
  }

  void _clearPersonalTournamentFields({bool resetWriterLock = false}) {
    _cancelPendingResolutionNav();
    _resolutionHold?.cancel();
    _resolutionHold = null;
    day = null;
    board = const {};
    results = const {};
    leaderboard = const {};
    leagueStandings = const {};
    leagueSummit = const {};
    ++_leagueSummitRequest;
    leagueSummitInFlight = false;
    locallyBlockedPublicIds.clear();
    ProviderPhoto.clearImageCache();
    nextCursor = null;
    seriesId = null;
    category = 'ALL';
    weekStart = null;
    weeks = const [];
    weeklyFinal = false;
    homeSnapshot = null;
    homeSnapshotStale = false;
    weeklyOverview = null;
    selectedTournamentDate = null;
    activeManifestUtcDate = null;
    weeklyOverviewLoading = false;
    weeklyOverviewFailed = false;
    resultsError = null;
    resultsVerificationState = null;
    errorCode = null;
    noticeCode = null;
    tournamentNoticeCode = null;
    scoreDelta = null;
    deadlineMs = null;
    serverNowMs = null;
    syncedAt = null;
    _claim = null;
    _pending = null;
    _pendingKey = null;
    _pendingPreState = null;
    _pendingPreEnvelope = null;
    _pendingPreCelestial = null;
    _pendingOfferIndex = null;
    _pendingTap = null;
    _advanceRejects = {};
    _rankedEnvelope = null;
    _rankedPublicBoard = null;
    _activeAuthoritativeCommand = null;
    _rankedCelestial?.cancelActive();
    // Flag OFF must not read/write/clear the prediction journal (RC parity).
    if (TournamentPredictionConfig.enabled) {
      _invalidatePredictionQueue(persistClear: true);
    } else {
      _commandQueue.clear();
    }
    if (resetWriterLock) {
      rankedWriterLocked = false;
    }
    busy = false;
    moveInFlight = false;
    session.clearRankedCelestialPresentation();
  }

  WeeklyTournamentDay? get selectedWeeklyDay {
    final overview = weeklyOverview;
    final selected = selectedTournamentDate;
    if (overview == null || selected == null) return null;
    return overview.dayFor(selected);
  }

  /// Home day-card selection only — never claims or starts ranked gameplay.
  void selectTournamentDay(String date) {
    final overview = weeklyOverview;
    if (overview == null) return;
    final day = overview.dayFor(date);
    if (day == null) return;
    if (day.status == WeeklyDayStatus.unknown) return;
    selectedTournamentDate = date;
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: 'selectTournamentDay',
        ),
      ),
    );
    notifyListeners();
  }

  /// Guest / unverified gate: clear personal fields, no auto auth warning banner.
  /// Preserves [rankedWriterLocked] so recovery gates remain authoritative.
  void _applyRankedAuthRequiredGate({required bool presentHome}) {
    _tournamentEpoch++;
    _clearPersonalTournamentFields();
    rankedAuthRequired = true;
    booting = false;
    tournamentSync = TournamentSyncState.degraded;
    if (presentHome) route = const TournamentRoute();
    notifyListeners();
  }

  /// Clears in-memory account-scoped tournament presentation and fences async
  /// completions. Does not wipe Practice, device settings, or server history.
  void invalidateAccountScopedPresentation({required String reason}) {
    _tournamentEpoch++;
    _clearPersonalTournamentFields(resetWriterLock: true);
    tournamentSync = TournamentSyncState.idle;
    // Authenticated-only routes must not linger under the next account scope.
    if (route.place != TournamentPlace.home) {
      route = const TournamentRoute();
    }
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.sessionRestored,
          operation: 'account_scoped_state_invalidated',
          errorCode: reason.toUpperCase(),
        ),
      ),
    );
  }

  void _kickPersonalRecordsSync() {
    final generation = personalRecords.accountSyncGeneration;
    unawaited(personalRecords.refreshAndSync(expectedGeneration: generation));
    badgeSync.allowResume();
    unawaited(badgeSync.scheduleSyncIfNeeded(force: true));
    unawaited(syncWomboCompletions());
  }

  bool get tournamentReady => tournamentSync == TournamentSyncState.ready;

  /// Origin of the current or just-finished Tournament refresh (banner policy).
  TournamentRefreshOrigin get tournamentRefreshOrigin => _refreshOrigin;

  /// Confirmed offline/timeout preventing Tournament refresh (not auth/writer).
  bool get tournamentConnectivityLost {
    final code = tournamentNoticeCode;
    return code == 'OFFLINE' || code == 'TIMEOUT';
  }

  /// True while a ranked refresh Future is shared (pull-to-refresh dedupe).
  bool get tournamentRefreshInFlight => _refreshInFlight != null;

  /// Info toasts only for explicit Home pull-to-refresh.
  bool get tournamentInfoBannersEnabled =>
      _refreshOrigin == TournamentRefreshOrigin.pullToRefresh;

  /// The exact command waiting for reconciliation. Retries send this object.
  Object? get pendingCommand => _pending;

  /// True while Transition/Results are deferred until animation + beat finish.
  bool get awaitingResolutionNavigation =>
      _pendingAfterResolution != null || _awaitingResolutionNav;

  @override
  void notifyListeners() {
    if (_disposed) return;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _womboRetryTimer?.cancel();
    _sessionRenewalTimer?.cancel();
    _cancelPendingResolutionNav();
    session.removeListener(_onSessionResolution);
    _rankedCelestial?.dispose();
    _rankedCelestial = null;
    super.dispose();
  }

  /// Local-only boot: Home + Practice usable without Tournament HTTP.
  Future<void> beginLocal() async {
    InteractionPerf.mark('tournament.beginLocal');
    sfx.muted = !settings.sound;
    _wireMoveSubmissionPath();
    await _hydrateHomeSnapshot();
    // Journal restore waits for verified series/ordinal binding (not cold boot).
    localReady = true;
    booting = false;
    errorCode = null;
    route = const TournamentRoute();
    notifyListeners();
    // Finish local badge reconciliation before boot returns so a disposed
    // controller cannot keep writing identity files after its directory closes.
    await reconcilePracticeBadgeHistoryForActiveScope();
  }

  void _wireMoveSubmissionPath() {
    // Prediction is optional; Dynamic Fun series always use the server-wins
    // path. Rules are pinned per series, so the mode never flips mid-series.
    if (!_serverTraceOnly &&
        session.predictionEnabled &&
        !_commandQueue.isEmpty) {
      return;
    }
    if (TournamentPredictionConfig.enabled && !_serverTraceOnly) {
      session.predictionEnabled = true;
      session.predictionQueueDepth = () => _commandQueue.depth;
      session.predictionQueueCapacity = () =>
          TournamentPredictionConfig.maxQueuedCommands;
      session.onAuthoritativeTap = null;
      session.onPredictedMove = _onPredictedMove;
      session.onPredictionPhase = (phase, {required traceId, required clock}) {
        if (traceId != null && clock != null) {
          _movePhase(phase, traceId, clock);
        }
      };
    } else {
      session.predictionEnabled = false;
      session.onPredictedMove = null;
      session.onPredictionPhase = null;
      session.predictionQueueDepth = null;
      session.predictionQueueCapacity = null;
      session.predictionTraceId = null;
      session.predictionClock = null;
      session.onAuthoritativeTap = _submitTap;
    }
  }

  /// Ranked Home refresh. Failures stay in the Tournament area.
  ///
  /// Concurrent callers join one in-flight Future. A pull that joins startup
  /// upgrades [_refreshOrigin] so the user still sees pull feedback.
  Future<void> refreshTournament({
    TournamentRefreshOrigin origin = TournamentRefreshOrigin.background,
    bool preserveRoute = false,
  }) {
    if (_refreshInFlight != null) {
      if (origin == TournamentRefreshOrigin.pullToRefresh &&
          _refreshOrigin != TournamentRefreshOrigin.pullToRefresh) {
        _refreshOrigin = TournamentRefreshOrigin.pullToRefresh;
        notifyListeners();
      }
      return _refreshInFlight!;
    }
    _refreshOrigin = origin;
    return _refreshInFlight =
        _refreshTournamentBody(preserveRoute: preserveRoute).whenComplete(() {
          _refreshInFlight = null;
        });
  }

  Future<void> _refreshTournamentBody({bool preserveRoute = false}) async {
    final epoch = ++_tournamentEpoch;
    InteractionPerf.mark('tournament.refresh.start');
    if (sessionRecoveryRequired) {
      final recovered = await _tryClearTransientSessionRecovery();
      if (!recovered) {
        rankedWriterLocked = true;
        busy = false;
        booting = false;
        errorCode = null;
        tournamentNoticeCode =
            activeSessionRecovery?.code ?? 'GUEST_RECOVERY_REQUIRED';
        tournamentSync = TournamentSyncState.degraded;
        if (!preserveRoute) route = const TournamentRoute();
        notifyListeners();
        return;
      }
    }
    tournamentSync = TournamentSyncState.syncing;
    tournamentNoticeCode = null;
    errorCode = null;
    notifyListeners();
    // Best-effort gameplay session restore; weekly overview is Bearer-scoped.
    await _restoreSession(degradedOnFailure: true);
    if (epoch != _tournamentEpoch) return;
    // Do not follow a rejected bearer with calendar (avoids request storms).
    if (tournamentNoticeCode == 'UNAUTHENTICATED') {
      busy = false;
      booting = false;
      if (!preserveRoute) route = const TournamentRoute();
      notifyListeners();
      return;
    }
    await fetchWeeklyTournamentOverview(epoch: epoch);
    if (epoch != _tournamentEpoch) return;
    if (!preserveRoute) route = const TournamentRoute();
    busy = false;
    booting = false;
    notifyListeners();
  }

  /// Read-only weekly hub fetch. Never creates claims or consumes attempts.
  Future<void> fetchWeeklyTournamentOverview({int? epoch}) async {
    final activeEpoch = epoch ?? _tournamentEpoch;
    weeklyOverviewLoading = true;
    notifyListeners();
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.httpStarted,
          operation: 'fetchWeeklyTournament',
        ),
      ),
    );
    if (sessionAuth != null) {
      try {
        final access = await sessionAuth!.authenticate();
        if (activeEpoch != _tournamentEpoch) return;
        api.bearer = UatApi.normalizeBearer(access.accessToken);
        rankedAuthRequired = !access.isVerified;
      } on GuestAuthException catch (error) {
        if (activeEpoch != _tournamentEpoch) return;
        if (GuestSessionRecovery.isRecoverableStartup(error.code)) {
          await enterSessionRecovery(error.code);
          weeklyOverviewLoading = false;
          return;
        }
        _fail(error.code, degradedOnFailure: true);
        weeklyOverviewLoading = false;
        weeklyOverviewFailed = true;
        return;
      }
    }
    final response = await api.get('/v1/tournament/calendar');
    if (activeEpoch != _tournamentEpoch) return;
    weeklyOverviewLoading = false;
    if (!_accepted(response, const {200}, degradedOnFailure: true)) {
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.warning,
            code: LogCode.httpFailed,
            operation: 'fetchWeeklyTournament',
            // Transport failures use status 0 — omit invalid HTTP codes.
            httpStatus: response.status >= 100 && response.status <= 599
                ? response.status
                : null,
            errorCode: response.error,
          ),
        ),
      );
      weeklyOverviewFailed = true;
      // Cold failure: never leave fabricated eligibility. Stale prior overview
      // may remain until the next successful fetch (homeSnapshotStale path).
      final transport = tournamentNoticeCode;
      if (transport != 'TIMEOUT' &&
          transport != 'OFFLINE' &&
          transport != 'UNAUTHENTICATED') {
        tournamentNoticeCode = 'WEEKLY_OVERVIEW_UNAVAILABLE';
      }
      notifyListeners();
      return;
    }
    final parsed = WeeklyTournamentOverview.tryParse(response.map);
    if (parsed == null) {
      _fail('WEEKLY_OVERVIEW_UNAVAILABLE', degradedOnFailure: true);
      weeklyOverviewFailed = true;
      return;
    }
    final previousSelection = selectedTournamentDate;
    weeklyOverview = parsed;
    weeklyOverviewFailed = false;
    serverNowMs = parsed.serverNowMs;
    if (previousSelection != null && parsed.dayFor(previousSelection) != null) {
      selectedTournamentDate = previousSelection;
    } else {
      selectedTournamentDate = parsed.currentTournamentDate;
    }
    if (rankedAuthRequired || !parsed.accountScoped) {
      day = null;
      seriesId = null;
      results = const {};
      _claim = null;
      activeManifestUtcDate = null;
    }
    tournamentSync = TournamentSyncState.ready;
    // Keep session-auth / transport banners; clear calendar-load failure.
    const keepNotices = {
      'TIMEOUT',
      'UNAUTHENTICATED',
      'AUTH_UNAVAILABLE',
      'OFFLINE',
    };
    if (tournamentNoticeCode == null ||
        tournamentNoticeCode == 'WEEKLY_OVERVIEW_UNAVAILABLE' ||
        !keepNotices.contains(tournamentNoticeCode)) {
      tournamentNoticeCode = null;
    }
    errorCode = null;
    syncedAt = DateTime.now().toUtc();
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.httpCompleted,
          operation: 'fetchWeeklyTournament',
          httpStatus: 200,
        ),
      ),
    );
    notifyListeners();
  }

  /// Compatibility entry used by older tests: local ready then ranked refresh.
  Future<void> start() async {
    await beginLocal();
    await refreshTournament(origin: TournamentRefreshOrigin.startup);
  }

  /// Claims or resumes the given UTC date (defaults to selected/today).
  /// Home day selection must not call this — only the primary CTA / resume path.
  Future<void> loadDay({
    required bool presentHome,
    int? epoch,
    String? originalUtcDate,
  }) async {
    _writerFence++;
    try {
      await _loadDayBody(
        presentHome: presentHome,
        epoch: epoch,
        originalUtcDate: originalUtcDate,
      );
    } finally {
      _writerFence--;
    }
  }

  Future<void> _loadDayBody({
    required bool presentHome,
    int? epoch,
    String? originalUtcDate,
  }) async {
    final activeEpoch = epoch ?? _tournamentEpoch;
    busy = true;
    notifyListeners();
    if (sessionRecoveryRequired) {
      final recovered = await _tryClearTransientSessionRecovery();
      if (activeEpoch != _tournamentEpoch) return;
      if (!recovered) {
        rankedWriterLocked = true;
        busy = false;
        booting = false;
        errorCode = null;
        tournamentNoticeCode =
            activeSessionRecovery?.code ?? 'GUEST_RECOVERY_REQUIRED';
        tournamentSync = TournamentSyncState.degraded;
        if (presentHome) route = const TournamentRoute();
        notifyListeners();
        return;
      }
    }
    if (sessionAuth != null) {
      try {
        final access = await sessionAuth!.authenticate();
        if (activeEpoch != _tournamentEpoch) return;
        api.bearer = UatApi.normalizeBearer(access.accessToken);
        if (!access.isVerified) {
          unawaited(
            DiagnosticRuntime.logger.log(
              LogEvent(
                level: LogLevel.info,
                code: LogCode.screenOpened,
                operation: 'tournament_auth_gate',
              ),
            ),
          );
          _applyRankedAuthRequiredGate(presentHome: presentHome);
          return;
        }
        rankedAuthRequired = false;
      } on GuestAuthException catch (error) {
        if (activeEpoch != _tournamentEpoch) return;
        if (GuestSessionRecovery.isRecoverableStartup(error.code)) {
          await enterSessionRecovery(error.code);
          if (activeEpoch != _tournamentEpoch) return;
          if (presentHome) route = const TournamentRoute();
          return;
        }
        _fail(error.code, degradedOnFailure: true);
        return;
      }
    }
    // Explicit selected/active date only — never invent client-local `_today()`.
    final claimDate =
        originalUtcDate ??
        selectedTournamentDate ??
        weeklyOverview?.currentTournamentDate;
    if (claimDate == null ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(claimDate)) {
      busy = false;
      booting = false;
      tournamentNoticeCode = 'MALFORMED_REQUEST';
      tournamentSync = TournamentSyncState.degraded;
      notifyListeners();
      return;
    }
    final overviewDay = weeklyOverview?.dayFor(claimDate);
    if (overviewDay != null &&
        originalUtcDate == null &&
        !overviewDay.canStart &&
        !overviewDay.canResume) {
      // Server overview says this day is not claimable; do not silently claim.
      busy = false;
      booting = false;
      tournamentNoticeCode = 'TOURNAMENT_UNAVAILABLE';
      tournamentSync = TournamentSyncState.degraded;
      notifyListeners();
      return;
    }
    final claim = await api.post('/v1/tournament/claims/daily', {
      'originalUtcDate': claimDate,
    });
    if (activeEpoch != _tournamentEpoch) return;
    if (claim.status == 403 && claim.error == 'RANKED_AUTH_REQUIRED') {
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.warning,
            code: LogCode.httpFailed,
            operation: 'tournament_auth_gate',
            httpStatus: 403,
            errorCode: 'RANKED_AUTH_REQUIRED',
          ),
        ),
      );
      _applyRankedAuthRequiredGate(presentHome: presentHome);
      return;
    }
    if (!_accepted(claim, const {200, 201}, degradedOnFailure: true)) return;
    rankedAuthRequired = false;
    _claim = claim.map;
    seriesId = claim.map['seriesId']?.toString();
    activeManifestUtcDate =
        claim.map['originalUtcDate']?.toString() ?? claimDate;
    final id = seriesId;
    if (id == null || id.isEmpty) {
      _fail('MALFORMED_REQUEST', degradedOnFailure: true);
      return;
    }
    // Ownership does not prove the CURRENT session owns the writer. Do not
    // rely on the once-per-fresh-session flag: a denied recovery can become
    // eligible after the original writer expires.
    String? recoveryDenial;
    final openedFresh = _openedFreshSession;
    _openedFreshSession = false;
    final view = await _tournamentRead(
      '/v1/tournament/series/$id/board',
      preserveWriter: true,
    );
    if (activeEpoch != _tournamentEpoch) return;
    if (!_accepted(view, const {200}, degradedOnFailure: true)) return;
    final activeClaim = claim.map['status'] != 'COMPLETED';
    final writerMatches = view.map['writerSessionMatches'];
    final needsRecovery =
        activeClaim &&
        claim.map['original'] == false &&
        (writerMatches == false || (writerMatches == null && openedFresh));
    if (needsRecovery) {
      recoveryDenial = await _attemptWriterRecovery(
        seriesId: id,
        activeEpoch: activeEpoch,
      );
      if (activeEpoch != _tournamentEpoch) return;
      if (recoveryDenial == null) {
        final verified = await _tournamentRead(
          '/v1/tournament/series/$id/board',
          preserveWriter: true,
        );
        if (activeEpoch != _tournamentEpoch) return;
        if (!_accepted(verified, const {200}, degradedOnFailure: true)) {
          return;
        }
        if (verified.map['writerSessionMatches'] != true) {
          recoveryDenial = 'WRITER_NOT_AUTHORIZED';
          _diagRecovery(
            operation: 'writer_recovery_denied',
            errorCode: recoveryDenial,
          );
        } else {
          _applyBoard(verified.map, reveal: false);
        }
      }
    }
    if (!needsRecovery || recoveryDenial != null) {
      _applyBoard(view.map, reveal: false);
    }
    if (activeEpoch != _tournamentEpoch) return;
    if (day?.phase == DayPhase.completed) {
      await _loadResults(stillCurrent: () => activeEpoch == _tournamentEpoch);
    }
    if (activeEpoch != _tournamentEpoch) return;
    await _persistHomeSnapshot();
    if (activeEpoch != _tournamentEpoch) return;
    homeSnapshotStale = false;
    busy = false;
    booting = false;
    errorCode = null;
    rankedWriterLocked = recoveryDenial != null;
    tournamentNoticeCode = recoveryDenial;
    tournamentSync = recoveryDenial == null
        ? TournamentSyncState.ready
        : TournamentSyncState.degraded;
    if (recoveryDenial == null) _scheduleSessionRenewal();
    if (presentHome) route = const TournamentRoute();
    InteractionPerf.mark(
      recoveryDenial == null
          ? 'tournament.refresh.ready'
          : 'tournament.refresh.recovery_denied',
    );
    notifyListeners();
  }

  Future<void> showHome() {
    return _homeFlight.run(
      _showHomeBody,
      onDuplicate: _logDuplicateAction,
      epoch: accountStateEpoch,
    );
  }

  Future<void> _showHomeBody() async {
    _cancelPendingResolutionNav();
    noticeCode = null;
    errorCode = null;
    route = const TournamentRoute();
    notifyListeners();
    // Always refresh calendar on Home return — even when tournamentReady.
    // Completing a weekly day leaves ready=true with a stale overview until
    // GET /v1/tournament/calendar runs. refreshTournament dedupes in-flight
    // callers and fetchWeeklyTournamentOverview preserves selected date.
    await refreshTournament(origin: TournamentRefreshOrigin.background);
  }

  /// Returns the shell to Home without starting a network refresh.
  /// Used when a pushed Leaderboard route is popped.
  void returnToHomeShell() {
    _cancelPendingResolutionNav();
    noticeCode = null;
    errorCode = null;
    if (route.place == TournamentPlace.home) return;
    route = const TournamentRoute();
    notifyListeners();
  }

  void showOverview() {
    _cancelPendingResolutionNav();
    route = const TournamentRoute(place: TournamentPlace.overview);
    notifyListeners();
  }

  /// Home primary action when ranked auth may be required (PZD-27).
  Future<void> requestRankedEntry() {
    if (_manifestFlight.isRunning) {
      _logDuplicateAction();
      return _manifestFlight.run(
        _startSelectedManifestBody,
        onDuplicate: _logDuplicateAction,
        epoch: accountStateEpoch,
      );
    }
    return _rankedEntryFlight.run(
      _requestRankedEntryBody,
      onDuplicate: _logDuplicateAction,
      epoch: accountStateEpoch,
    );
  }

  Future<void> _requestRankedEntryBody() async {
    if (sessionRecoveryRequired) {
      if (activeSessionRecovery?.isTransientNetwork == true) {
        final recovered = await _tryClearTransientSessionRecovery();
        if (recovered) {
          // Fall through so guest/verified + writer gates still apply.
        } else {
          tournamentNoticeCode =
              activeSessionRecovery?.code ?? 'GUEST_RECOVERY_REQUIRED';
          notifyListeners();
          onRequestRankedAuth?.call();
          return;
        }
      } else {
        tournamentNoticeCode =
            activeSessionRecovery?.code ?? 'GUEST_RECOVERY_REQUIRED';
        notifyListeners();
        onRequestRankedAuth?.call();
        return;
      }
    }
    if (sessionAuth == null) {
      await _startSelectedManifestBody();
      return;
    }
    GuestAccess access;
    try {
      access = await sessionAuth!.authenticate();
      api.bearer = UatApi.normalizeBearer(access.accessToken);
    } on GuestAuthException catch (error) {
      if (GuestSessionRecovery.isRecoverableStartup(error.code)) {
        await enterSessionRecovery(error.code);
        onRequestRankedAuth?.call();
        return;
      }
      _fail(error.code, degradedOnFailure: true);
      return;
    }
    if (!access.isVerified) {
      _pendingRankedEntryOnce = true;
      rankedAuthRequired = true;
      // Sheet presentation is the feedback; avoid a redundant Top Banner.
      if (tournamentNoticeCode == 'RANKED_AUTH_REQUIRED') {
        tournamentNoticeCode = null;
      }
      notifyListeners();
      onRequestRankedAuth?.call();
      return;
    }
    rankedAuthRequired = false;
    await _startSelectedManifestBody();
  }

  /// Starts, resumes, or opens results for the Home-selected tournament day.
  ///
  /// Server `canStart` / `canResume` / `canViewResults` are authoritative.
  /// Never falls back to client `_today()` when selection/eligibility is missing.
  Future<void> startSelectedManifest() {
    if (_rankedEntryFlight.isRunning) {
      _logDuplicateAction();
      return _rankedEntryFlight.run(
        _requestRankedEntryBody,
        onDuplicate: _logDuplicateAction,
        epoch: accountStateEpoch,
      );
    }
    return _manifestFlight.run(
      _startSelectedManifestBody,
      onDuplicate: _logDuplicateAction,
      epoch: accountStateEpoch,
    );
  }

  Future<void> _startSelectedManifestBody() async {
    if (rankedAuthRequired || sessionRecoveryRequired) {
      await _requestRankedEntryBody();
      return;
    }
    final selected = selectedWeeklyDay;
    if (selected == null) {
      tournamentNoticeCode = 'TOURNAMENT_UNAVAILABLE';
      notifyListeners();
      return;
    }
    if (selected.status == WeeklyDayStatus.lockedFuture ||
        selected.status == WeeklyDayStatus.closed ||
        selected.status == WeeklyDayStatus.unavailable ||
        selected.status == WeeklyDayStatus.unknown) {
      tournamentNoticeCode = selected.status == WeeklyDayStatus.lockedFuture
          ? 'CLAIM_WINDOW_CLOSED'
          : 'TOURNAMENT_UNAVAILABLE';
      notifyListeners();
      return;
    }
    if (selected.canViewResults &&
        (selected.status == WeeklyDayStatus.completed ||
            selected.seriesId != null)) {
      if (selected.seriesId != null && selected.seriesId!.isNotEmpty) {
        if (seriesId != selected.seriesId) {
          results = const {};
          resultsError = null;
        }
        seriesId = selected.seriesId;
        resultsVerificationState = selected.verificationState;
      }
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.info,
            code: LogCode.screenOpened,
            operation: 'viewManifestResults',
          ),
        ),
      );
      await openResults();
      return;
    }
    if (!selected.canStart && !selected.canResume) {
      tournamentNoticeCode = 'TOURNAMENT_UNAVAILABLE';
      notifyListeners();
      return;
    }
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.screenOpened,
          operation: selected.canResume
              ? 'resumeSelectedManifest'
              : 'startSelectedManifest',
        ),
      ),
    );
    await loadDay(presentHome: false, originalUtcDate: selected.date);
    if (!tournamentReady || rankedWriterLocked) return;
    await resume();
  }

  /// Applies post-logout guest credentials without starting a claim.
  ///
  /// Guest mode after logout is expected — do not emit a RANKED_AUTH_REQUIRED
  /// Top Banner; the Home CTA already explains sign-in is required.
  void applyGuestSessionAfterLogout({required bool rankedAuthRequired}) {
    invalidateAccountScopedPresentation(reason: 'logout');
    this.rankedAuthRequired = rankedAuthRequired;
    activeSessionRecovery = null;
    sessionRecoveryRequired = false;
    unawaited(invalidateTournamentGameplaySession(reason: 'logout'));
    if (rankedAuthRequired) {
      tournamentSync = TournamentSyncState.degraded;
    }
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.sessionRestored,
          operation: 'auth_account_scope_cleared',
        ),
      ),
    );
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.sessionRestored,
          operation: 'guest_home_state_initialized',
        ),
      ),
    );
    // fenceSync runs inside markAccountStateUpdated.
    markAccountStateUpdated();
  }

  /// Captures vault binding / pending link / last request id for recovery UX.
  Future<void> enterSessionRecovery(String code) async {
    if (sessionAuth != null) {
      _applySessionRecovery(await sessionAuth!.captureSessionRecovery(code));
    } else {
      _applySessionRecovery(GuestSessionRecovery(code: code));
    }
  }

  void _applySessionRecovery(GuestSessionRecovery recovery) {
    activeSessionRecovery = recovery;
    sessionRecoveryRequired = true;
    rankedWriterLocked = true;
    busy = false;
    booting = false;
    errorCode = null;
    tournamentNoticeCode = recovery.code;
    tournamentSync = TournamentSyncState.degraded;
    notifyListeners();
  }

  /// Transient network only: retry refresh without minting a guest.
  Future<bool> _tryClearTransientSessionRecovery() async {
    final active = activeSessionRecovery;
    final auth = sessionAuth;
    if (active == null || auth == null || !active.isTransientNetwork) {
      return false;
    }
    final vault = await auth.credentials.readRefreshToken();
    if (vault == null || vault.isEmpty) {
      // No existing session to restore; never mint a replacement guest here.
      return false;
    }
    try {
      final access = await auth.authenticate(allowGuestCreate: false);
      clearSessionRecoveryGate(bearer: access.accessToken, access: access);
      return true;
    } on GuestAuthException catch (error) {
      if (GuestSessionRecovery.isTransientNetworkCode(error.code) ||
          GuestSessionRecovery.isHardRecoveryCode(error.code)) {
        await enterSessionRecovery(error.code);
      }
      return false;
    }
  }

  /// Clears recovery gate after identity-preserving recover or network retry.
  ///
  /// Does not unlock the writer: [rankedWriterLocked] stays until loadDay /
  /// resume applies server-authoritative writer authorization. Account-type
  /// gate follows the recovered access token (guest → ranked auth required).
  void clearSessionRecoveryGate({required String bearer, GuestAccess? access}) {
    api.bearer = UatApi.normalizeBearer(bearer);
    activeSessionRecovery = null;
    sessionRecoveryRequired = false;
    final resolved = access ?? _guestAccessFromBearer(bearer);
    if (resolved != null && resolved.isVerified) {
      rankedAuthRequired = false;
      tournamentNoticeCode = null;
    } else if (resolved != null) {
      rankedAuthRequired = true;
      // Guest after recovery: CTA only — no automatic auth warning banner.
      if (tournamentNoticeCode == 'RANKED_AUTH_REQUIRED') {
        tournamentNoticeCode = null;
      }
      tournamentSync = TournamentSyncState.degraded;
    } else if (tournamentNoticeCode == 'RANKED_AUTH_REQUIRED') {
      tournamentNoticeCode = null;
    }
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.sessionRestored,
          operation: 'guest_session_recovery_cleared',
        ),
      ),
    );
    notifyListeners();
  }

  GuestAccess? _guestAccessFromBearer(String bearer) {
    final trimmed = bearer.trim();
    if (trimmed.isEmpty) return null;
    final token =
        trimmed.length >= 7 &&
            trimmed.substring(0, 7).toLowerCase() == 'bearer '
        ? trimmed.substring(7).trim()
        : trimmed;
    if (token.isEmpty) return null;
    try {
      return GuestAccess.parse(
        accessToken: token,
        expiresAt: DateTime.now().toUtc().add(const Duration(hours: 1)),
      );
    } catch (_) {
      return null;
    }
  }

  /// After successful provider link/login: bind account first, then resume.
  ///
  /// Account identity (bearer + Practice scope + epoch) is published before
  /// tournament session restore so Profile badge reads do not depend on
  /// gameplay session readiness.
  Future<void> completeRankedAuthAndEnter({
    bool authorizeGuestBadgeAdoption = false,
  }) async {
    final shouldEnter = _pendingRankedEntryOnce;
    _pendingRankedEntryOnce = false;
    rankedAuthRequired = false;
    activeSessionRecovery = null;
    sessionRecoveryRequired = false;
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.sessionRestored,
          operation: 'auth_state_transition_started',
        ),
      ),
    );
    if (sessionAuth != null) {
      try {
        final access = await sessionAuth!.authenticate();
        // Revoke previous tournament writer session before publishing account.
        await revokeTournamentGameplaySession(reason: 'account_transition');
        // Never flash previous account personal data under the new identity.
        invalidateAccountScopedPresentation(reason: 'account_transition');
        api.bearer = UatApi.normalizeBearer(access.accessToken);
        if (!access.isVerified) {
          rankedAuthRequired = true;
          await clearAuthenticatedPracticeScope();
          markAccountStateUpdated();
          unawaited(
            DiagnosticRuntime.logger.log(
              LogEvent(
                level: LogLevel.warning,
                code: LogCode.sessionRestoreFailed,
                operation: 'auth_state_transition_failed',
                errorCode: 'RANKED_AUTH_REQUIRED',
              ),
            ),
          );
          return;
        }
        final guestLocalId = identity.guestLocalId;
        await _bindPlayerId(access.playerId);
        // Guest→verified link only (explicit authorization). Login / account
        // switch must not pull guest evidence into an unrelated player.
        if (authorizeGuestBadgeAdoption) {
          unawaited(
            adoptGuestBadgesAndReconcile(
              guestLocalId: guestLocalId,
              targetPlayerId: access.playerId,
            ),
          );
        }
        unawaited(
          DiagnosticRuntime.logger.log(
            LogEvent(
              level: LogLevel.info,
              code: LogCode.sessionRestored,
              operation: 'auth_account_scope_bound',
            ),
          ),
        );
      } on GuestAuthException catch (error) {
        if (GuestSessionRecovery.isRecoverableStartup(error.code)) {
          await enterSessionRecovery(error.code);
          return;
        }
        unawaited(
          DiagnosticRuntime.logger.log(
            LogEvent(
              level: LogLevel.warning,
              code: LogCode.sessionRestoreFailed,
              operation: 'auth_state_transition_failed',
              errorCode: error.code,
            ),
          ),
        );
        _fail(error.code, degradedOnFailure: true);
        return;
      }
    }
    markAccountStateUpdated();
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.sessionRestored,
          operation: 'auth_state_transition_completed',
        ),
      ),
    );
    // Tournament restore is independent of account publication.
    await refreshTournament(
      origin: TournamentRefreshOrigin.pullToRefresh,
      preserveRoute: true,
    );
    if (shouldEnter && tournamentReady && !rankedWriterLocked) {
      await resume();
    }
  }

  /// Best-effort server revoke while verified bearer + secret are still set.
  /// Call before guest logout credential replacement.
  Future<void> revokeTournamentGameplaySession({required String reason}) async {
    final accountEpoch = accountStateEpoch;
    final tournamentEpoch = _tournamentEpoch;
    final secret = api.sessionSecret;
    String? revokeError;
    var revokeAttempted = false;
    if (secret != null && secret.isNotEmpty) {
      revokeAttempted = true;
      try {
        final deleted = await api.delete('/v1/tournament/session');
        if (deleted.status == 204) {
          revokeError = null;
        } else if (deleted.status == 401) {
          revokeError = 'UNAUTHENTICATED';
        } else {
          revokeError =
              UatApi.diagnosticErrorCode(deleted.error) ?? 'REQUEST_FAILED';
        }
      } catch (_) {
        revokeError = 'OFFLINE';
      }
    }
    if (accountEpoch != accountStateEpoch ||
        tournamentEpoch != _tournamentEpoch) {
      _diagRecovery(
        operation: 'tournament_session_revoke_stale',
        errorCode: 'ACCOUNT_TRANSITION',
      );
      return;
    }
    if (revokeAttempted) {
      _diagRecovery(
        operation: revokeError == null
            ? 'tournament_session_revoked'
            : 'tournament_session_revoke_failed',
        errorCode: revokeError,
      );
    }
    await invalidateTournamentGameplaySession(reason: reason);
  }

  /// Clears gameplay session secret/renewal without signing the account out.
  Future<void> invalidateTournamentGameplaySession({
    required String reason,
  }) async {
    _sessionRenewalTimer?.cancel();
    _sessionRenewalTimer = null;
    _sessionRenewalGeneration++;
    _recoveryAttempt++;
    _sessionRenewalInFlight = null;
    _readableRecovery = null;
    api.sessionSecret = null;
    _verifiedSessionId = null;
    _verifiedSessionPlayerId = null;
    _sessionExpiresAtMs = null;
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.sessionRestoreFailed,
          operation: 'tournament_session_invalidated',
          errorCode: reason == 'account_transition'
              ? 'ACCOUNT_TRANSITION'
              : 'SESSION_INVALIDATED',
        ),
      ),
    );
  }

  /// Device-crypto recovery first (when registered); else verified unanchored
  /// reclaim. Never fabricates device proof or unlocks without server OK.
  Future<String?> _attemptWriterRecovery({
    required String seriesId,
    required int activeEpoch,
  }) async {
    if (_sameDeviceRegistered &&
        _verifiedSessionPlayerId != null &&
        _verifiedSessionId != null) {
      _diagRecovery(operation: 'device_recovery_challenge');
      final attempt = await _deviceRecovery.recoverDetailed(
        api: api,
        playerId: _verifiedSessionPlayerId!,
        newSessionId: _verifiedSessionId!,
        origin: UatApi.apiOrigin(config.baseUrl),
        seriesId: seriesId,
      );
      if (activeEpoch != _tournamentEpoch) return 'RECOVERY_NOT_ELIGIBLE';
      if (attempt.succeeded) {
        _diagRecovery(operation: 'device_writer_recovery');
        return null;
      }
      final deviceDenial =
          UatApi.diagnosticErrorCode(attempt.errorCode) ??
          'RECOVERY_NOT_ELIGIBLE';
      // Anchored path denied; do not fall through to unanchored reclaim when
      // registration succeeded (claim is likely device-anchored).
      if (deviceDenial != 'RECOVERY_NOT_ELIGIBLE' &&
          deviceDenial != 'NOT_FOUND') {
        _diagRecovery(
          operation: 'writer_recovery_denied',
          errorCode: deviceDenial,
        );
        return deviceDenial;
      }
    } else if (!_sameDeviceRegistered) {
      _diagRecovery(
        operation: 'device_registration_skipped',
        errorCode: _deviceRegistrationDenial,
      );
    }

    _diagRecovery(operation: 'unanchored_writer_reclaim');
    final reclaim = await _deviceRecovery.reclaimUnanchored(
      api: api,
      seriesId: seriesId,
    );
    if (activeEpoch != _tournamentEpoch) return 'RECOVERY_NOT_ELIGIBLE';
    if (reclaim.succeeded) {
      _diagRecovery(operation: 'unanchored_writer_reclaim');
      return null;
    }
    final denial =
        UatApi.diagnosticErrorCode(reclaim.errorCode) ??
        'RECOVERY_NOT_ELIGIBLE';
    _diagRecovery(operation: 'writer_recovery_denied', errorCode: denial);
    return denial;
  }

  void _diagRecovery({required String operation, String? errorCode}) {
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: errorCode == null ? LogLevel.info : LogLevel.warning,
          code: errorCode == null
              ? LogCode.sessionRestored
              : LogCode.writerBindingRejected,
          operation: operation,
          errorCode: errorCode,
        ),
      ),
    );
  }

  Future<void> resume() {
    return _resumeFlight.run(
      _resumeBody,
      onDuplicate: _logDuplicateAction,
      epoch: accountStateEpoch,
    );
  }

  Future<void> _resumeBody() async {
    // The Home action must never appear tappable but do nothing. A degraded
    // session may be refreshed safely before deciding whether resume is legal.
    if (!tournamentReady || rankedWriterLocked) {
      // Explicit user action can retry same-device proof after the original
      // session expires; it must never bypass the server writer fence.
      await refreshTournament(
        origin: TournamentRefreshOrigin.pullToRefresh,
        preserveRoute: true,
      );
    }
    // Calendar ready ≠ claimed series. Claim/resume only the selected eligible
    // day — never invent `_today()` when selection/identity is missing.
    // Writer-locked resume still re-enters loadDay so same-device recovery can
    // be retried after refresh (server fence remains authoritative).
    final needsSeries = day == null || seriesId == null || seriesId!.isEmpty;
    if (!rankedAuthRequired && (needsSeries || rankedWriterLocked)) {
      final selected = selectedWeeklyDay;
      if (selected != null && (selected.canStart || selected.canResume)) {
        await loadDay(presentHome: false, originalUtcDate: selected.date);
      }
    }
    if (!tournamentReady ||
        rankedWriterLocked ||
        day == null ||
        seriesId == null ||
        seriesId!.isEmpty) {
      // Never bypass the server-owned writer fence or attempt an unsafe move.
      tournamentNoticeCode = rankedWriterLocked
          ? (tournamentNoticeCode ?? 'WRITER_NOT_AUTHORIZED')
          : (tournamentNoticeCode ?? 'TOURNAMENT_UNAVAILABLE');
      notifyListeners();
      return;
    }
    _cancelPendingResolutionNav();
    // An in-progress series may be at the between-game transition: follow
    // the authoritative board phase instead of leaving the player on Home.
    await _reload(reveal: true, followGameplay: true);
  }

  Future<void> openResults() {
    return _resultsFlight.run(
      _openResultsBody,
      onDuplicate: _logDuplicateAction,
      epoch: accountStateEpoch,
    );
  }

  Future<void> _openResultsBody() async {
    _cancelPendingResolutionNav();
    final epoch = _resolutionNavEpoch;
    final accountEpoch = accountStateEpoch;
    final id = seriesId;
    bool owns() =>
        !_disposed &&
        epoch == _resolutionNavEpoch &&
        accountEpoch == accountStateEpoch &&
        id == seriesId;
    await _loadResults(stillCurrent: owns);
    if (!owns()) return;
    route = const TournamentRoute(place: TournamentPlace.results);
    errorCode = null;
    notifyListeners();
  }

  void setSound(bool value) {
    settings.sound = value;
    settings.save();
    sfx.muted = !value;
    _rankedCelestial?.syncAudioMuted(!value);
    notifyListeners();
  }

  void setHaptics(bool value) {
    settings.haptics = value;
    settings.save();
    _rankedCelestial?.setHapticsEnabled(value);
    notifyListeners();
  }

  void noteSelection({int? before, int? after}) {
    final celestial = rankedCelestial;
    if (celestial != null) {
      celestial.noteOfferSelection(before: before, after: after);
    } else {
      // Legacy series still use the old place cue. Dynamic Fun uses selection.
      sfx.play(GameSfxEvent.place);
    }
    _haptic((feel) => feel.selection());
  }

  void _haptic(void Function(TournamentHaptics feel) call) {
    if (settings.haptics) call(haptics);
  }

  final Set<String> locallyBlockedPublicIds = {};

  void hideBlockedPublicIdentity(String publicId) {
    locallyBlockedPublicIds.add(publicId);
    ProviderPhoto.clearImageCache();
    leaderboard = fenceLeaderboardPayload(leaderboard, locallyBlockedPublicIds);
    notifyListeners();
  }

  void releaseBlockedPublicIdentity(String publicId) {
    locallyBlockedPublicIds.remove(publicId);
    notifyListeners();
  }

  // Historical entry names remain for callers, but always open League.
  Future<void> openDaily() => openWeekly(fromHome: true);

  Future<void> openWeekly({String? week, bool fromHome = false}) =>
      _runLeaderboardOpen(_openLeagueStandings);

  Future<void> setCategory(String next) => Future<void>.value();

  /// Historical session-secret/read contract for tests only.
  /// No product route or switch selects this reader.
  @visibleForTesting
  Future<void> readHistoricalRankingForTest({
    required bool weekly,
    String? week,
    bool fromHome = false,
  }) => _runLeaderboardOpen(
    () => _readHistoricalRanking(weekly: weekly, week: week, fromHome: fromHome),
  );

  /// Tracks overlapping leaderboard opens for the loading button without
  /// joining the whole read. Concurrent recovery reads must keep their own
  /// traces, and a newer account epoch must start a fresh open.
  Future<void> _runLeaderboardOpen(Future<void> Function() action) async {
    _leaderboardOpens++;
    notifyListeners();
    try {
      await action();
    } finally {
      if (_leaderboardOpens > 0) _leaderboardOpens--;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> back() async {
    _cancelPendingResolutionNav();
    final next = route.back();
    if (next.place == TournamentPlace.home && day == null) {
      await showHome();
      return;
    }
    route = next;
    notifyListeners();
  }

  Future<void> recover() {
    return _recoverFlight.run(
      _recoverBody,
      onDuplicate: _logDuplicateAction,
      epoch: accountStateEpoch,
    );
  }

  Future<void> _recoverBody() async {
    _cancelPendingResolutionNav();
    if (hasPendingCommand) {
      await retryUnknown();
      return;
    }
    errorCode = null;
    tournamentNoticeCode = null;
    route = const TournamentRoute();
    notifyListeners();
    await refreshTournament(origin: TournamentRefreshOrigin.background);
  }

  Future<void> advance() {
    return _advanceFlight.run(
      _advanceBody,
      onDuplicate: _logDuplicateAction,
      epoch: accountStateEpoch,
    );
  }

  Future<void> _advanceBody() async {
    // Guard is already active via [_advanceFlight] before the first await.
    if (!tournamentReady ||
        rankedWriterLocked ||
        moveInFlight ||
        hasPendingCommand ||
        day?.verificationState != null ||
        _renewingWriter ||
        (TournamentPredictionConfig.enabled && !_commandQueue.isEmpty)) {
      return;
    }
    final originalSeries = seriesId;
    final originalOrdinal = day?.ordinal;
    final accountEpoch = accountStateEpoch;
    final scopeKey = identity.activeScope.storageKey;
    if (!await _ensureLiveWriterSession()) return;
    if (_disposed ||
        accountEpoch != accountStateEpoch ||
        scopeKey != identity.activeScope.storageKey) {
      return;
    }
    if (!tournamentReady ||
        rankedWriterLocked ||
        originalSeries != seriesId ||
        originalOrdinal != day?.ordinal) {
      return;
    }
    final eligible = await _refreshAdvanceEligibility(
      expectedSeries: originalSeries,
      expectedOrdinal: originalOrdinal,
      accountEpoch: accountEpoch,
      scopeKey: scopeKey,
    );
    if (!eligible) return;
    final id = seriesId;
    final ordinal = day?.ordinal;
    if (id == null || ordinal == null) return;
    await _loadAdvanceRejects();
    var recoveredOnce = false;
    while (true) {
      if (_disposed ||
          accountEpoch != accountStateEpoch ||
          scopeKey != identity.activeScope.storageKey ||
          seriesId != id ||
          day?.ordinal != ordinal) {
        return;
      }
      final key = await _nextAdvanceKey(id, ordinal);
      if (_disposed ||
          accountEpoch != accountStateEpoch ||
          scopeKey != identity.activeScope.storageKey ||
          seriesId != id ||
          day?.ordinal != ordinal ||
          route.place != TournamentPlace.transition ||
          rankedWriterLocked) {
        return;
      }
      final navEpoch = _resolutionNavEpoch;
      final tournamentEpoch = _tournamentEpoch;
      final sessionId = _verifiedSessionId;
      final sessionSecret = api.sessionSecret;
      final writerGeneration = board['writerGeneration'];
      _advanceDiag('advance_request_started');
      await _sendCommand(
        {'commandType': 'advance', 'idempotencyKey': key},
        key: key,
        fromPlay: false,
        deferTimeoutNotice: true,
      );
      if (_disposed ||
          accountEpoch != accountStateEpoch ||
          scopeKey != identity.activeScope.storageKey) {
        return;
      }
      if (_pendingKey == key && noticeCode == null) {
        // One bounded recovery for a transport timeout; never mint a new key.
        recoveredOnce = true;
        await _recoverTimedOutAdvance(
          id: id,
          ordinal: ordinal,
          key: key,
          accountEpoch: accountEpoch,
          scopeKey: scopeKey,
          tournamentEpoch: tournamentEpoch,
          navEpoch: navEpoch,
          sessionId: sessionId,
          sessionSecret: sessionSecret,
          writerGeneration: writerGeneration,
        );
        if (_disposed ||
            !_ownsAccountPresentation(
              tournamentEpoch: tournamentEpoch,
              accountEpoch: accountEpoch,
              scopeKey: scopeKey,
            ) ||
            seriesId != id) {
          return;
        }
      }
      if (hasPendingCommand) {
        noticeCode ??= 'outcome_unknown';
        notifyListeners();
        _advanceDiag('advance_outcome_unknown');
        return;
      }
      if (noticeCode == null && !hasPendingCommand) {
        await _clearAdvanceReject(id, ordinal);
        _advanceDiag('advance_completed');
        return;
      }
      final reject = noticeCode;
      if (reject != null) {
        _advanceDiag('advance_rejected', errorCode: _safeAdvanceError(reject));
      }
      if (reject == 'ADVANCE_NOT_ELIGIBLE') {
        await _recordAdvanceReject(id, ordinal, key);
        final stillEligible = await _refreshAdvanceEligibility(
          expectedSeries: id,
          expectedOrdinal: ordinal,
          accountEpoch: accountEpoch,
          scopeKey: scopeKey,
        );
        if (stillEligible && !recoveredOnce) {
          recoveredOnce = true;
          _advanceDiag('advance_retry_eligible');
          continue;
        }
      }
      if (reject == 'IDEMPOTENCY_PAYLOAD_CONFLICT') {
        final recovered = await _reconcileAdvancePayloadConflict(
          seriesId: id,
          ordinal: ordinal,
          key: key,
          accountEpoch: accountEpoch,
          scopeKey: scopeKey,
        );
        if (recovered == _AdvanceConflictResolution.retryNewKey &&
            !recoveredOnce) {
          recoveredOnce = true;
          _advanceDiag('advance_retry_eligible');
          continue;
        }
        if (recovered == _AdvanceConflictResolution.completed) {
          await _clearAdvanceReject(id, ordinal);
          _advanceDiag('advance_completed');
        }
      }
      return;
    }
  }

  // The server may have committed the Advance after the response deadline.
  // First read the owned board. Only replay the identical pending command once
  // if the same writer/session still owns the same awaiting ordinal.
  Future<void> _recoverTimedOutAdvance({
    required String id,
    required int ordinal,
    required String key,
    required int accountEpoch,
    required String scopeKey,
    required int tournamentEpoch,
    required int navEpoch,
    required String? sessionId,
    required String? sessionSecret,
    required Object? writerGeneration,
  }) async {
    final pending = _pending;
    bool stillOwns() =>
        !_disposed &&
        _ownsAccountPresentation(
          tournamentEpoch: tournamentEpoch,
          accountEpoch: accountEpoch,
          scopeKey: scopeKey,
        ) &&
        seriesId == id &&
        _resolutionNavEpoch == navEpoch &&
        route.place == TournamentPlace.transition &&
        _verifiedSessionId == sessionId &&
        api.sessionSecret == sessionSecret &&
        sessionSecret != null &&
        identical(_pending, pending) &&
        _pendingKey == key;
    if (pending is! Map || !stillOwns()) return;

    final view = await _tournamentRead(
      '/v1/tournament/series/$id/board',
      preserveWriter: true,
    );
    if (!stillOwns() || view.status != 200) return;
    if (view.map['writerSessionMatches'] != true ||
        writerGeneration == null ||
        view.map['writerGeneration'] != writerGeneration ||
        rankedWriterLocked) {
      // Do not replay when writer ownership is uncertain.
      return;
    }
    final serverOrdinal = view.map['ordinal'];
    if (serverOrdinal == ordinal + 1 && view.map['awaitAdvance'] == false) {
      if (view.map['resultsPublished'] == true) return;
      final rawState = view.map['state'];
      if (rawState is! Map) return;
      try {
        final snapshot = parseRankedBoardState(
          rawState,
          allowCelestial: TournamentCelestialConfig.enabled,
        );
        if (snapshot.celestial != null &&
            snapshot.celestial!.stateHash != view.map['stateHash']) {
          return;
        }
      } catch (_) {
        return;
      }
      _applyBoard(view.map, reveal: true);
      if (noticeCode != null || day?.ordinal != ordinal + 1) return;
      _clearPendingCommand();
      session.clearAuthoritativeUnknown();
      errorCode = null;
      route = const TournamentRoute(place: TournamentPlace.playing);
      notifyListeners();
      _advanceDiag('advance_admission_applied');
      return;
    }
    if (serverOrdinal != ordinal || view.map['awaitAdvance'] != true) return;

    // Readback still awaits Advance, including the case where the first
    // request is in flight. The durable server journal deduplicates this key.
    await _sendCommand(pending, key: key, fromPlay: false);
  }

  Future<void> retryUnknown() {
    return _retryFlight.run(
      _retryUnknownBody,
      onDuplicate: _logDuplicateAction,
      epoch: accountStateEpoch,
    );
  }

  Future<void> _retryUnknownBody() async {
    if (advanceInFlight) return;
    if (TournamentPredictionConfig.enabled && !_serverTraceOnly) {
      if (moveInFlight) return;
      final head = _commandQueue.head;
      if (head != null && head.status == TournamentCommandStatus.unknown) {
        // Keep input blocked until authoritative recovery succeeds.
        unawaited(_pumpCommandQueue());
        return;
      }
      // Journal-only unknown after relaunch: fall through to legacy retry body.
    }
    final pending = _pending;
    if (pending is! Map || moveInFlight) return;
    await _sendCommand(
      pending,
      key: _pendingKey ?? '',
      fromPlay: route.place == TournamentPlace.playing,
      preState: _pendingPreState,
      preEnvelope: _pendingPreEnvelope,
      preCelestial: _pendingPreCelestial,
      offerIndex: _pendingOfferIndex,
      tap: _pendingTap,
    );
  }

  Future<bool> _refreshAdvanceEligibility({
    required String? expectedSeries,
    required int? expectedOrdinal,
    required int accountEpoch,
    required String scopeKey,
  }) async {
    final id = seriesId;
    if (id == null || expectedSeries == null || id != expectedSeries) {
      _advanceDiag(
        'advance_eligibility_checked',
        errorCode: 'SERIES_NOT_OWNED',
      );
      return false;
    }
    final ok = await _reload(reveal: true, followGameplay: true);
    if (!ok ||
        _disposed ||
        accountEpoch != accountStateEpoch ||
        scopeKey != identity.activeScope.storageKey ||
        seriesId != id) {
      return false;
    }
    final ordinal = day?.ordinal;
    final writerMatches = board['writerSessionMatches'] == true;
    final awaiting = board['awaitAdvance'] == true && day?.awaitAdvance == true;
    _advanceDiag(
      'advance_eligibility_checked',
      errorCode: awaiting && writerMatches ? null : 'ADVANCE_NOT_ELIGIBLE',
    );
    if (expectedOrdinal != null && ordinal != expectedOrdinal) {
      return false;
    }
    if (!writerMatches || rankedWriterLocked) {
      rankedWriterLocked = true;
      tournamentNoticeCode = 'WRITER_NOT_AUTHORIZED';
      notifyListeners();
      return false;
    }
    if (!awaiting) {
      // Authoritative board already moved the route via followGameplay.
      return false;
    }
    return true;
  }

  Future<void> _loadAdvanceRejects() async {
    _advanceRejects = await _advanceRecovery.load();
  }

  Future<String> _nextAdvanceKey(String seriesId, int ordinal) async {
    if (_pendingKey != null && _pendingKey!.isNotEmpty) return _pendingKey!;
    final slot = _advanceRecovery.slot(
      identity.activeScope.storageKey,
      seriesId,
      ordinal,
    );
    final rejected = _advanceRejects[slot];
    if (rejected == null) {
      return advanceIdempotencyKey(
        seriesId: seriesId,
        ordinal: ordinal,
        attempt: 1,
      );
    }
    return advanceIdempotencyKey(
      seriesId: seriesId,
      ordinal: ordinal,
      attempt: rejected.attempt + 1,
    );
  }

  Future<void> _recordAdvanceReject(
    String seriesId,
    int ordinal,
    String key,
  ) async {
    final scope = identity.activeScope.storageKey;
    final slot = _advanceRecovery.slot(scope, seriesId, ordinal);
    final previous = _advanceRejects[slot];
    final attempt = previous == null
        ? 1
        : (key == previous.idempotencyKey
              ? previous.attempt
              : previous.attempt + 1);
    _advanceRejects[slot] = AdvanceRejectRecord(
      scopeKey: scope,
      seriesId: seriesId,
      ordinal: ordinal,
      idempotencyKey: key,
      attempt: attempt < 1 ? 1 : attempt,
    );
    await _advanceRecovery.save(_advanceRejects);
  }

  Future<void> _clearAdvanceReject(String seriesId, int ordinal) async {
    final slot = _advanceRecovery.slot(
      identity.activeScope.storageKey,
      seriesId,
      ordinal,
    );
    if (_advanceRejects.remove(slot) != null) {
      await _advanceRecovery.save(_advanceRejects);
    }
  }

  String? _safeAdvanceError(String code) {
    return RegExp(r'^[A-Z][A-Z0-9_]{0,63}$').hasMatch(code) ? code : null;
  }

  Map<String, Object?>? _parseAdvanceAdmission(Map<String, Object?> map) {
    final raw = map['advanceAdmission'];
    if (raw is! Map) return null;
    final outcome = raw['outcome']?.toString();
    if (outcome != 'applied' && outcome != 'rejected' && outcome != 'pending') {
      return null;
    }
    return {
      'outcome': outcome,
      if (raw['rejectReason'] is String) 'rejectReason': raw['rejectReason'],
      if (raw['awaitAdvance'] is bool) 'awaitAdvance': raw['awaitAdvance'],
      if (raw['subgameOrdinal'] is int) 'subgameOrdinal': raw['subgameOrdinal'],
    };
  }

  Future<_AdvanceConflictResolution> _reconcileAdvancePayloadConflict({
    required String seriesId,
    required int ordinal,
    required String key,
    required int accountEpoch,
    required String scopeKey,
  }) async {
    _advanceDiag(
      'advance_payload_conflict',
      errorCode: 'IDEMPOTENCY_PAYLOAD_CONFLICT',
    );
    final admission = _lastAdvanceAdmission;
    final outcome = admission?['outcome']?.toString();
    if (outcome == 'pending' || outcome == null) {
      _advanceDiag('advance_outcome_unknown');
      noticeCode = 'outcome_unknown';
      notifyListeners();
      return _AdvanceConflictResolution.stop;
    }
    final ok = await _reload(reveal: true, followGameplay: true);
    if (!ok ||
        _disposed ||
        accountEpoch != accountStateEpoch ||
        scopeKey != identity.activeScope.storageKey ||
        this.seriesId != seriesId) {
      return _AdvanceConflictResolution.stop;
    }
    final currentOrdinal = day?.ordinal;
    final awaiting = board['awaitAdvance'] == true && day?.awaitAdvance == true;
    if (outcome == 'applied') {
      if ((currentOrdinal != null && currentOrdinal != ordinal) || !awaiting) {
        _advanceDiag('advance_admission_applied');
        return _AdvanceConflictResolution.completed;
      }
      _advanceDiag('advance_outcome_unknown');
      noticeCode = 'outcome_unknown';
      notifyListeners();
      return _AdvanceConflictResolution.stop;
    }
    if ((currentOrdinal != null && currentOrdinal != ordinal) || !awaiting) {
      _advanceDiag('advance_admission_applied');
      return _AdvanceConflictResolution.completed;
    }
    final historical = admission?['rejectReason']?.toString();
    _advanceDiag(
      'advance_admission_rejected',
      errorCode: historical == null ? null : _safeAdvanceError(historical),
    );
    if (outcome == 'rejected' && historical == 'ADVANCE_NOT_ELIGIBLE') {
      await _recordAdvanceReject(seriesId, ordinal, key);
      final stillEligible = await _refreshAdvanceEligibility(
        expectedSeries: seriesId,
        expectedOrdinal: ordinal,
        accountEpoch: accountEpoch,
        scopeKey: scopeKey,
      );
      if (stillEligible) return _AdvanceConflictResolution.retryNewKey;
    }
    return _AdvanceConflictResolution.stop;
  }

  void _advanceDiag(String operation, {String? errorCode}) {
    if (!DiagnosticRuntime.policy.captureMemory) return;
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: errorCode == null ? LogLevel.info : LogLevel.warning,
          code: errorCode == null ? LogCode.httpCompleted : LogCode.httpFailed,
          operation: operation,
          errorCode: errorCode,
        ),
      ),
    );
  }

  void _logDuplicateAction() {
    _advanceDiag('duplicate_action_suppressed');
  }

  void _clearPendingCommand() {
    _pending = null;
    _pendingKey = null;
    _pendingPreState = null;
    _pendingPreEnvelope = null;
    _pendingPreCelestial = null;
    _pendingOfferIndex = null;
    _pendingTap = null;
  }

  /// A single monotonic clock follows one accepted UI tap across writer
  /// renewal, command POST, board GET and authoritative animation arming.
  /// No coordinates, board state, player identity or auth data are emitted.
  static String _newMoveTraceId() {
    final random = Random.secure();
    return List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  static void _movePhase(String phase, String traceId, Stopwatch clock) {
    if (!DiagnosticRuntime.policy.captureMemory) return;
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          // Report-store's established allowlist accepts this status-style code.
          code: LogCode.httpCompleted,
          operation: phase,
          traceId: traceId,
          durationMs: clock.elapsedMilliseconds,
        ),
      ),
    );
  }

  void _invalidatePredictionQueue({required bool persistClear}) {
    _commandQueue.invalidateAll();
    if (persistClear && TournamentPredictionConfig.enabled) {
      final scope = identity.activeScope.storageKey;
      unawaited(_commandJournal.clear(scope));
    }
  }

  bool _predictionOwns({
    required int accountEpoch,
    required int tournamentEpoch,
    required String accountScopeKey,
    required String seriesId,
  }) {
    return _ownsAccountPresentation(
          tournamentEpoch: tournamentEpoch,
          accountEpoch: accountEpoch,
          scopeKey: accountScopeKey,
        ) &&
        this.seriesId == seriesId;
  }

  /// Active dispatch only: token + account/series fence.
  bool _ownsDispatch({
    required int token,
    required int accountEpoch,
    required int tournamentEpoch,
    required String accountScopeKey,
    required String seriesId,
  }) {
    return _commandQueue.isActiveDispatch(token) &&
        _predictionOwns(
          accountEpoch: accountEpoch,
          tournamentEpoch: tournamentEpoch,
          accountScopeKey: accountScopeKey,
          seriesId: seriesId,
        );
  }

  /// Bind journal only when the active series/ordinal matches the journal.
  /// Unrelated selection must NOT discard an unresolved journal entry.
  Future<void> _tryBindCommandJournal() async {
    if (!TournamentPredictionConfig.enabled || _serverTraceOnly) return;
    final accountEpoch = accountStateEpoch;
    final tournamentEpoch = _tournamentEpoch;
    final scope = identity.activeScope.storageKey;
    final id = seriesId;
    final ordinal = board['ordinal'];
    if (id == null || ordinal is! int) return;
    if (!_predictionOwns(
      accountEpoch: accountEpoch,
      tournamentEpoch: tournamentEpoch,
      accountScopeKey: scope,
      seriesId: id,
    )) {
      return;
    }

    final journal = await _commandJournal.read(scope);
    if (!_predictionOwns(
      accountEpoch: accountEpoch,
      tournamentEpoch: tournamentEpoch,
      accountScopeKey: scope,
      seriesId: id,
    )) {
      return; // stale — zero mutations
    }
    if (journal == null) return;

    final key = journal['idempotencyKey'];
    final series = journal['seriesId'];
    final journalOrdinal = journal['ordinal'];
    final revision = journal['expectedBoardRevision'];
    final writer = journal['writerGeneration'];
    final offer = journal['offerIndex'];
    final row = journal['tapRow'];
    final col = journal['tapColumn'];
    final rawBody = journal['body'];
    if (key is! String ||
        series is! String ||
        journalOrdinal is! int ||
        revision is! int ||
        writer is! int ||
        offer is! int ||
        row is! int ||
        col is! int) {
      // Corrupt entry only — safe to clear under current ownership.
      if (_predictionOwns(
        accountEpoch: accountEpoch,
        tournamentEpoch: tournamentEpoch,
        accountScopeKey: scope,
        seriesId: id,
      )) {
        try {
          await _commandJournal.clear(scope);
        } catch (_) {}
      }
      return;
    }
    if (series != id || journalOrdinal != ordinal) {
      // Keep journal for the unresolved series; do not retry elsewhere.
      return;
    }
    final body = rawBody is Map
        ? Map<String, Object?>.unmodifiable(Map<String, Object?>.from(rawBody))
        : Map<String, Object?>.unmodifiable({
            'commandType': 'move',
            'idempotencyKey': key,
            'move': Map<String, Object?>.unmodifiable({
              'offerIndex': offer,
              'tap': [row, col],
              'expectedBoardRevision': revision,
              'writerGeneration': writer,
            }),
          });
    session.markAuthoritativeUnknown();
    noticeCode = 'outcome_unknown';
    _pendingKey = key;
    _pending = body;
    _pendingOfferIndex = offer;
    _pendingTap = Coordinate(row: row, column: col);
    if (_commandQueue.isEmpty) {
      final raw = board['state'];
      if (raw is Map) {
        try {
          final state = parseRankedBoardState(raw).board;
          _commandQueue.enqueue(
            TournamentQueuedCommand(
              idempotencyKey: key,
              expectedBoardRevision: revision,
              writerGeneration: writer,
              seriesId: series,
              ordinal: journalOrdinal,
              accountScopeKey: scope,
              accountEpoch: accountEpoch,
              tournamentEpoch: tournamentEpoch,
              body: body,
              preState: state,
              predictedPostState: state,
              predictedApplied: MoveApplied(
                landing: Coordinate(row: row, column: col),
                turnsUsed: state.turnsUsed,
                scoreDelta: 0,
                waves: const [],
                finalState: state,
              ),
              offerIndex: offer,
              tap: Coordinate(row: row, column: col),
              expectedPreStateHash: board['stateHash'] is String
                  ? board['stateHash'] as String
                  : null,
              animationArmed: false,
              status: TournamentCommandStatus.unknown,
            ),
          );
        } catch (_) {}
      }
    }
    notifyListeners();
  }

  /// Animation already armed by [GameSession]; enqueue + FIFO dispatch.
  Future<void> _onPredictedMove({
    required int offerIndex,
    required Coordinate tap,
    required GameState preState,
    required MoveApplied applied,
    required String? moveTraceId,
    required Stopwatch? moveClock,
  }) async {
    if (!TournamentPredictionConfig.enabled) return;
    if (!tournamentReady ||
        rankedWriterLocked ||
        _renewingWriter ||
        session.authoritativeOutcomeUnknown) {
      session.showAuthoritative(preState);
      return;
    }
    if (route.place != TournamentPlace.playing) {
      session.showAuthoritative(preState);
      return;
    }
    final id = seriesId;
    final ordinal = board['ordinal'];
    final revision = board['boardRevision'];
    final writer = board['writerGeneration'];
    if (id == null || ordinal is! int || revision is! int || writer is! int) {
      session.showServerRejection('STATE_CONFLICT');
      return;
    }

    // Chain expected revision from confirmed board + already-queued depth.
    final expectedRevision = revision + _commandQueue.depth;

    final delta = applied.scoreDelta;
    scoreDelta = delta > 0 ? delta : null;
    if (delta > 0) {
      sfx.play(GameSfxEvent.clear);
      _haptic((feel) => feel.cleared());
    } else {
      sfx.play(GameSfxEvent.place);
      _haptic((feel) => feel.accepted());
    }

    final key =
        'tap-$id-$ordinal-$expectedRevision-$offerIndex-${tap.row}-${tap.column}';
    final body = Map<String, Object?>.unmodifiable({
      'commandType': 'move',
      'idempotencyKey': key,
      'move': Map<String, Object?>.unmodifiable({
        'offerIndex': offerIndex,
        'tap': [tap.row, tap.column],
        'expectedBoardRevision': expectedRevision,
        'writerGeneration': writer,
      }),
    });
    final preHash = board['stateHash'] is String
        ? board['stateHash'] as String
        : null;
    final command = TournamentQueuedCommand(
      idempotencyKey: key,
      expectedBoardRevision: expectedRevision,
      writerGeneration: writer,
      seriesId: id,
      ordinal: ordinal,
      accountScopeKey: identity.activeScope.storageKey,
      accountEpoch: accountStateEpoch,
      tournamentEpoch: _tournamentEpoch,
      body: body,
      preState: preState,
      predictedPostState: applied.finalState,
      predictedApplied: applied,
      offerIndex: offerIndex,
      tap: tap,
      expectedPreStateHash: preHash,
      moveTraceId: moveTraceId,
      moveClock: moveClock,
      enqueuedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
    );
    if (!_commandQueue.enqueue(command)) {
      session.showAuthoritative(preState);
      if (moveTraceId != null && moveClock != null) {
        _movePhase('move_input_unlocked', moveTraceId, moveClock);
      }
      notifyListeners();
      return;
    }
    if (moveTraceId != null && moveClock != null) {
      _movePhase('move_command_enqueued', moveTraceId, moveClock);
    }
    notifyListeners();
    unawaited(_pumpCommandQueue());
  }

  Future<void> _pumpCommandQueue() async {
    if (!TournamentPredictionConfig.enabled || _serverTraceOnly) return;
    if (_commandQueue.isDispatching || moveInFlight) return;
    final started = _commandQueue.beginDispatch();
    if (started == null) return;
    final next = started.command;
    final token = started.token;
    final recoveringUnknown = started.recoveringUnknown;

    if (!next.matchesScope(
      seriesId: seriesId ?? '',
      ordinal: board['ordinal'] is int ? board['ordinal'] as int : null,
      accountScopeKey: identity.activeScope.storageKey,
      accountEpoch: accountStateEpoch,
      tournamentEpoch: _tournamentEpoch,
    )) {
      await _settlePredictFailure(
        next,
        token: token,
        unknown: false,
        settlePresentation: true,
      );
      return;
    }

    final confirmedRevision = board['boardRevision'];
    final confirmedWriter = board['writerGeneration'];
    if (confirmedRevision is! int || confirmedWriter is! int) {
      await _settlePredictFailure(
        next,
        token: token,
        unknown: true,
        settlePresentation: false,
      );
      return;
    }

    final revisionMatches =
        confirmedRevision == next.expectedBoardRevision &&
        confirmedWriter == next.writerGeneration;
    // Timeout-after-commit: revision may already have advanced. Never treat
    // that alone as rejection — resolve via original idempotent key/payload.
    if (!revisionMatches && !recoveringUnknown) {
      await _settlePredictFailure(
        next,
        token: token,
        unknown: false,
        settlePresentation: true,
      );
      return;
    }

    if (next.moveTraceId != null && next.queueWaitMs != null) {
      _movePhase(
        'move_queue_wait',
        next.moveTraceId!,
        next.moveClock ?? (Stopwatch()..start()),
      );
    }

    final accountEpoch = next.accountEpoch;
    final tournamentEpoch = next.tournamentEpoch;
    final scopeKey = next.accountScopeKey;
    final series = next.seriesId;

    final writerReady = await _ensureLiveWriterSession();
    if (next.moveTraceId != null && next.moveClock != null) {
      _movePhase('move_writer_checked', next.moveTraceId!, next.moveClock!);
    }
    if (!_ownsDispatch(
      token: token,
      accountEpoch: accountEpoch,
      tournamentEpoch: tournamentEpoch,
      accountScopeKey: scopeKey,
      seriesId: series,
    )) {
      return; // stale — zero shared mutations
    }
    if (!writerReady) {
      await _settlePredictFailure(
        next,
        token: token,
        unknown: recoveringUnknown,
        settlePresentation: !recoveringUnknown,
      );
      return;
    }
    final revisionAfter = board['boardRevision'];
    final writerAfter = board['writerGeneration'];
    final matchesAfter =
        revisionAfter == next.expectedBoardRevision &&
        writerAfter == next.writerGeneration;
    if (!matchesAfter && !recoveringUnknown) {
      await _settlePredictFailure(
        next,
        token: token,
        unknown: false,
        settlePresentation: true,
      );
      return;
    }

    // recoveringUnknown with advanced revision: still POST original body.
    await _dispatchPredictedCommand(
      next,
      token: token,
      recoveringUnknown: recoveringUnknown,
    );
  }

  Future<void> _settlePredictFailure(
    TournamentQueuedCommand command, {
    required int token,
    required bool unknown,
    required bool settlePresentation,
  }) async {
    if (!_ownsDispatch(
      token: token,
      accountEpoch: command.accountEpoch,
      tournamentEpoch: command.tournamentEpoch,
      accountScopeKey: command.accountScopeKey,
      seriesId: command.seriesId,
    )) {
      return; // stale — zero shared mutations
    }
    if (unknown) {
      _commandQueue.markHeadUnknown(command.idempotencyKey, token);
      _pending = command.body;
      _pendingKey = command.idempotencyKey;
      _pendingPreState = command.preState;
      _pendingOfferIndex = command.offerIndex;
      _pendingTap = command.tap;
      noticeCode = 'outcome_unknown';
      session.markAuthoritativeUnknown();
      try {
        await _commandJournal.writeInFlight(
          accountScopeKey: command.accountScopeKey,
          seriesId: command.seriesId,
          ordinal: command.ordinal,
          idempotencyKey: command.idempotencyKey,
          expectedBoardRevision: command.expectedBoardRevision,
          writerGeneration: command.writerGeneration,
          offerIndex: command.offerIndex,
          tapRow: command.tap.row,
          tapColumn: command.tap.column,
          body: command.body,
        );
      } catch (_) {
        noticeCode = 'outcome_unknown';
        session.markAuthoritativeUnknown();
      }
    } else {
      _commandQueue.failHeadAndInvalidateDependents(
        command.idempotencyKey,
        token,
      );
      _clearPendingCommand();
      // Keep input blocked until authoritative recovery succeeds.
      session.markAuthoritativeUnknown();
      noticeCode = noticeCode ?? 'STATE_CONFLICT';
      try {
        await _commandJournal.clear(command.accountScopeKey);
      } catch (_) {}
      if (!_ownsDispatch(
        token: token,
        accountEpoch: command.accountEpoch,
        tournamentEpoch: command.tournamentEpoch,
        accountScopeKey: command.accountScopeKey,
        seriesId: command.seriesId,
      )) {
        return;
      }
      if (settlePresentation && route.place == TournamentPlace.playing) {
        final ok = await _reload(reveal: true, followGameplay: false);
        if (!_ownsDispatch(
          token: token,
          accountEpoch: command.accountEpoch,
          tournamentEpoch: command.tournamentEpoch,
          accountScopeKey: command.accountScopeKey,
          seriesId: command.seriesId,
        )) {
          return;
        }
        if (ok) {
          session.clearAuthoritativeUnknown();
          session.showServerRejection(noticeCode ?? 'STATE_CONFLICT');
        }
        // Reload failed → remain blocked (authoritativeOutcomeUnknown).
      }
    }
    if (!_ownsDispatch(
      token: token,
      accountEpoch: command.accountEpoch,
      tournamentEpoch: command.tournamentEpoch,
      accountScopeKey: command.accountScopeKey,
      seriesId: command.seriesId,
    )) {
      return;
    }
    moveInFlight = false;
    _commandQueue.endDispatch(token);
    notifyListeners();
  }

  Future<void> _dispatchPredictedCommand(
    TournamentQueuedCommand command, {
    required int token,
    required bool recoveringUnknown,
  }) async {
    final id = command.seriesId;
    final commandNavEpoch = _resolutionNavEpoch;
    final accountEpoch = command.accountEpoch;
    final tournamentEpoch = command.tournamentEpoch;
    final scopeKey = command.accountScopeKey;
    var drainNext = false;
    moveInFlight = true;
    notifyListeners();

    Future<void> finishActive({required bool drain}) async {
      if (!_ownsDispatch(
        token: token,
        accountEpoch: accountEpoch,
        tournamentEpoch: tournamentEpoch,
        accountScopeKey: scopeKey,
        seriesId: id,
      )) {
        return; // stale — zero shared mutations
      }
      if (command.moveTraceId != null && command.moveClock != null) {
        _movePhase(
          'move_pipeline_returned',
          command.moveTraceId!,
          command.moveClock!,
        );
      }
      moveInFlight = false;
      _commandQueue.endDispatch(token);
      notifyListeners();
      if (drain) {
        unawaited(_pumpCommandQueue());
      }
    }

    try {
      try {
        await _commandJournal.writeInFlight(
          accountScopeKey: command.accountScopeKey,
          seriesId: command.seriesId,
          ordinal: command.ordinal,
          idempotencyKey: command.idempotencyKey,
          expectedBoardRevision: command.expectedBoardRevision,
          writerGeneration: command.writerGeneration,
          offerIndex: command.offerIndex,
          tapRow: command.tap.row,
          tapColumn: command.tap.column,
          body: command.body,
        );
      } catch (_) {
        await _settlePredictFailure(
          command,
          token: token,
          unknown: true,
          settlePresentation: false,
        );
        return;
      }

      if (!_ownsDispatch(
        token: token,
        accountEpoch: accountEpoch,
        tournamentEpoch: tournamentEpoch,
        accountScopeKey: scopeKey,
        seriesId: id,
      )) {
        return;
      }

      final traceId = command.moveTraceId;
      // Backend P1-E04: duplicate same key+digest returns frozen decision.
      final response =
          traceId == null || !DiagnosticRuntime.policy.captureMemory
          ? await api.post('/v1/tournament/series/$id/commands', command.body)
          : await api.postTraced(
              '/v1/tournament/series/$id/commands',
              command.body,
              traceId: traceId,
            );

      if (!_ownsDispatch(
        token: token,
        accountEpoch: accountEpoch,
        tournamentEpoch: tournamentEpoch,
        accountScopeKey: scopeKey,
        seriesId: id,
      )) {
        return;
      }
      if (command.moveTraceId != null && command.moveClock != null) {
        _movePhase(
          'move_command_returned',
          command.moveTraceId!,
          command.moveClock!,
        );
      }

      if (response.status == 0) {
        await _settlePredictFailure(
          command,
          token: token,
          unknown: true,
          settlePresentation: false,
        );
        if (_ownsDispatch(
              token: token,
              accountEpoch: accountEpoch,
              tournamentEpoch: tournamentEpoch,
              accountScopeKey: scopeKey,
              seriesId: id,
            ) &&
            command.moveTraceId != null &&
            command.moveClock != null) {
          _movePhase(
            'move_reconciliation_unknown',
            command.moveTraceId!,
            command.moveClock!,
          );
        }
        return;
      }

      if (response.status == 200) {
        rankedWriterLocked = false;
        session.clearAuthoritativeUnknown();
        _clearPendingCommand();
        final ok = await _adoptAuthoritativeAfterPredicted(
          command: command,
          response: response,
          commandNavEpoch: commandNavEpoch,
          token: token,
        );
        if (!_ownsDispatch(
          token: token,
          accountEpoch: accountEpoch,
          tournamentEpoch: tournamentEpoch,
          accountScopeKey: scopeKey,
          seriesId: id,
        )) {
          return;
        }
        if (!ok) {
          final head = _commandQueue.head;
          if (head != null &&
              head.idempotencyKey == command.idempotencyKey &&
              head.status == TournamentCommandStatus.inFlight) {
            await _settlePredictFailure(
              command,
              token: token,
              unknown: recoveringUnknown,
              settlePresentation: true,
            );
          }
          return;
        }
        _commandQueue.confirmHead(command.idempotencyKey, token);
        try {
          await _commandJournal.clear(command.accountScopeKey);
        } catch (_) {}
        if (!_ownsDispatch(
          token: token,
          accountEpoch: accountEpoch,
          tournamentEpoch: tournamentEpoch,
          accountScopeKey: scopeKey,
          seriesId: id,
        )) {
          return;
        }
        _armPostMoveNavigationIfNeeded();
        if (command.moveTraceId != null && command.moveClock != null) {
          _movePhase(
            'move_authoritative_confirmed',
            command.moveTraceId!,
            command.moveClock!,
          );
          _movePhase(
            'move_reconciliation_match',
            command.moveTraceId!,
            command.moveClock!,
          );
        }
        drainNext = true;
        return;
      }

      // Hard cutoff / terminal / writer / auth — explicit settle.
      if (_ownsDispatch(
        token: token,
        accountEpoch: accountEpoch,
        tournamentEpoch: tournamentEpoch,
        accountScopeKey: scopeKey,
        seriesId: id,
      )) {
        sfx.play(GameSfxEvent.reject);
        _cancelPendingResolutionNav();
        if (command.moveTraceId != null && command.moveClock != null) {
          _movePhase(
            'move_reconciliation_reject',
            command.moveTraceId!,
            command.moveClock!,
          );
        }
      } else {
        return;
      }

      if (response.status == 401) {
        await _settlePredictFailure(
          command,
          token: token,
          unknown: false,
          settlePresentation: false,
        );
        if (!_ownsDispatch(
          token: token,
          accountEpoch: accountEpoch,
          tournamentEpoch: tournamentEpoch,
          accountScopeKey: scopeKey,
          seriesId: id,
        )) {
          return;
        }
        session.showServerRejection('UNAUTHENTICATED');
        _sessionExpiresAtMs = null;
        await refreshTournament(preserveRoute: true);
        if (_ownsDispatch(
              token: token,
              accountEpoch: accountEpoch,
              tournamentEpoch: tournamentEpoch,
              accountScopeKey: scopeKey,
              seriesId: id,
            ) &&
            tournamentReady &&
            route.place == TournamentPlace.playing) {
          final ok = await _reload(reveal: true, followGameplay: false);
          if (_ownsDispatch(
                token: token,
                accountEpoch: accountEpoch,
                tournamentEpoch: tournamentEpoch,
                accountScopeKey: scopeKey,
                seriesId: id,
              ) &&
              ok) {
            session.clearAuthoritativeUnknown();
          }
        }
        if (_ownsDispatch(
          token: token,
          accountEpoch: accountEpoch,
          tournamentEpoch: tournamentEpoch,
          accountScopeKey: scopeKey,
          seriesId: id,
        )) {
          _haptic((feel) => feel.rejected());
        }
        return;
      }
      if (response.error == 'WRITER_NOT_AUTHORIZED' ||
          response.error == 'HARD_CUTOFF_EXPIRED' ||
          response.error == 'SERIES_TERMINAL' ||
          response.error == 'IDLE_EXPIRED') {
        await _settlePredictFailure(
          command,
          token: token,
          unknown: false,
          settlePresentation: response.error != 'WRITER_NOT_AUTHORIZED',
        );
        if (!_ownsDispatch(
          token: token,
          accountEpoch: accountEpoch,
          tournamentEpoch: tournamentEpoch,
          accountScopeKey: scopeKey,
          seriesId: id,
        )) {
          return;
        }
        noticeCode = response.error;
        if (response.error == 'WRITER_NOT_AUTHORIZED') {
          rankedWriterLocked = true;
          tournamentNoticeCode = 'WRITER_NOT_AUTHORIZED';
        }
        _haptic((feel) => feel.rejected());
        return;
      }

      // Recovering unknown with non-200: try board reconcile before reject.
      if (recoveringUnknown) {
        final reloaded = await _reload(reveal: false, followGameplay: false);
        if (!_ownsDispatch(
          token: token,
          accountEpoch: accountEpoch,
          tournamentEpoch: tournamentEpoch,
          accountScopeKey: scopeKey,
          seriesId: id,
        )) {
          return;
        }
        if (reloaded) {
          final raw = board['state'];
          if (raw is Map) {
            try {
              final authoritative = parseRankedBoardState(raw).board;
              if (authoritative == command.predictedPostState) {
                session.acknowledgePredictedMatch();
                session.clearAuthoritativeUnknown();
                _commandQueue.confirmHead(command.idempotencyKey, token);
                try {
                  await _commandJournal.clear(command.accountScopeKey);
                } catch (_) {}
                if (_ownsDispatch(
                  token: token,
                  accountEpoch: accountEpoch,
                  tournamentEpoch: tournamentEpoch,
                  accountScopeKey: scopeKey,
                  seriesId: id,
                )) {
                  _clearPendingCommand();
                  drainNext = true;
                }
                return;
              }
            } catch (_) {}
          }
        }
      }

      await _settlePredictFailure(
        command,
        token: token,
        unknown: false,
        settlePresentation: true,
      );
      if (_ownsDispatch(
        token: token,
        accountEpoch: accountEpoch,
        tournamentEpoch: tournamentEpoch,
        accountScopeKey: scopeKey,
        seriesId: id,
      )) {
        noticeCode = response.error;
        _haptic((feel) => feel.rejected());
      }
    } finally {
      await finishActive(drain: drainNext);
    }
  }

  /// Adopts embedded/GET board; compares to THIS command's prediction only.
  /// Matching predictions never re-arm animation/SFX/haptics and never clobber
  /// later predicted presentation state.
  Future<bool> _adoptAuthoritativeAfterPredicted({
    required TournamentQueuedCommand command,
    required UatHttpResult response,
    required int commandNavEpoch,
    required int token,
  }) async {
    final id = command.seriesId;
    final accountEpoch = command.accountEpoch;
    final tournamentEpoch = command.tournamentEpoch;
    final scopeKey = command.accountScopeKey;

    final attached = response.map['authoritativeBoard'];
    Map<String, Object?>? attachedBoard;
    if (attached is Map) {
      try {
        final candidate = Map<String, Object?>.from(attached);
        if (candidate['seriesId'] == id &&
            candidate['boardRevision'] == response.map['boardRevision'] &&
            candidate['stateHash'] == response.map['stateHash'] &&
            candidate['state'] is Map &&
            candidate['writerGeneration'] != null) {
          parseRankedBoardState(candidate['state']);
          attachedBoard = candidate;
        }
      } catch (_) {}
    }
    final bool ok;
    if (attachedBoard != null) {
      if (!_ownsDispatch(
        token: token,
        accountEpoch: accountEpoch,
        tournamentEpoch: tournamentEpoch,
        accountScopeKey: scopeKey,
        seriesId: id,
      )) {
        return false;
      }
      _applyBoard(attachedBoard, reveal: false);
      if (command.moveTraceId != null && command.moveClock != null) {
        _movePhase(
          'move_board_embedded',
          command.moveTraceId!,
          command.moveClock!,
        );
      }
      ok = true;
    } else {
      ok = await _reload(
        reveal: false,
        followGameplay: false,
        moveTraceId: command.moveTraceId,
      );
    }
    if (!_ownsDispatch(
      token: token,
      accountEpoch: accountEpoch,
      tournamentEpoch: tournamentEpoch,
      accountScopeKey: scopeKey,
      seriesId: id,
    )) {
      return false;
    }
    if (command.moveTraceId != null && command.moveClock != null) {
      _movePhase(
        'move_board_reloaded',
        command.moveTraceId!,
        command.moveClock!,
      );
    }
    if (!ok ||
        commandNavEpoch != _resolutionNavEpoch ||
        route.place != TournamentPlace.playing ||
        id != seriesId) {
      // Keep input blocked until a later successful recovery.
      session.markAuthoritativeUnknown();
      return false;
    }

    final raw = board['state'];
    if (raw is! Map) {
      session.markAuthoritativeUnknown();
      return false;
    }
    late final GameState authoritative;
    try {
      authoritative = parseRankedBoardState(raw).board;
    } catch (_) {
      session.markAuthoritativeUnknown();
      return false;
    }

    if (authoritative != command.predictedPostState) {
      _commandQueue.failHeadAndInvalidateDependents(
        command.idempotencyKey,
        token,
      );
      try {
        await _commandJournal.clear(command.accountScopeKey);
      } catch (_) {}
      if (!_ownsDispatch(
        token: token,
        accountEpoch: accountEpoch,
        tournamentEpoch: tournamentEpoch,
        accountScopeKey: scopeKey,
        seriesId: id,
      )) {
        return false;
      }
      // Authoritative board won; unlock only after applying it.
      session.showAuthoritative(authoritative);
      if (command.moveTraceId != null && command.moveClock != null) {
        _movePhase(
          'move_reconciliation_mismatch',
          command.moveTraceId!,
          command.moveClock!,
        );
      }
      return false;
    }

    // Match: confirmed board metadata already applied; presentation untouched.
    session.acknowledgePredictedMatch();
    return true;
  }

  /// Terminal / await-advance navigation only after the queue is drained.
  void _armPostMoveNavigationIfNeeded() {
    if (!_commandQueue.isEmpty) return;
    final phase = day?.phase ?? DayPhase.unknown;
    if (phase == DayPhase.completed) {
      final epoch = _resolutionNavEpoch;
      final tournamentEpoch = _tournamentEpoch;
      final currentSeries = seriesId;
      final accountEpoch = accountStateEpoch;
      final scopeKey = identity.activeScope.storageKey;
      unawaited(() async {
        await _loadResults(
          stillCurrent: () =>
              epoch == _resolutionNavEpoch &&
              tournamentEpoch == _tournamentEpoch &&
              currentSeries == seriesId &&
              route.place == TournamentPlace.playing,
        );
        if (!_predictionOwns(
              accountEpoch: accountEpoch,
              tournamentEpoch: tournamentEpoch,
              accountScopeKey: scopeKey,
              seriesId: currentSeries ?? '',
            ) ||
            epoch != _resolutionNavEpoch ||
            route.place != TournamentPlace.playing ||
            !_commandQueue.isEmpty) {
          return;
        }
        _armPendingResolutionNav(TournamentPlace.results);
      }());
    } else if (day?.awaitAdvance == true) {
      _armPendingResolutionNav(TournamentPlace.transition);
    } else {
      _cancelPendingResolutionNav();
    }
  }

  Future<void> _submitTap(int offerIndex, Coordinate tap) async {
    if (!tournamentReady ||
        rankedWriterLocked ||
        _renewingWriter ||
        moveInFlight ||
        hasPendingCommand ||
        session.authoritativeOutcomeUnknown) {
      return;
    }
    if (route.place != TournamentPlace.playing) return;
    final id = seriesId;
    if (id == null) return;
    final tracing = DiagnosticRuntime.policy.captureMemory;
    final moveTraceId = tracing ? _newMoveTraceId() : null;
    final moveClock = tracing ? (Stopwatch()..start()) : null;
    if (moveTraceId != null && moveClock != null) {
      _movePhase('move_tap_accepted', moveTraceId, moveClock);
      if (session.view.pendingRankedPlacement != null) {
        _movePhase('move_placement_preview_armed', moveTraceId, moveClock);
      }
    }
    // Do not submit a move with an expired session or stale writer generation.
    // Renewal happens BEFORE constructing the command and does not replay it.
    final originalRevision = board['boardRevision'];
    final originalOrdinal = board['ordinal'];
    final originalAccount = accountStateEpoch;
    final originalScope = identity.activeScope.storageKey;
    final writerReady = await _ensureLiveWriterSession();
    if (moveTraceId != null && moveClock != null) {
      _movePhase('move_writer_checked', moveTraceId, moveClock);
    }
    if (!writerReady ||
        originalAccount != accountStateEpoch ||
        originalScope != identity.activeScope.storageKey ||
        _disposed) {
      return;
    }
    if (!tournamentReady ||
        rankedWriterLocked ||
        seriesId != id ||
        board['boardRevision'] != originalRevision ||
        board['ordinal'] != originalOrdinal ||
        route.place != TournamentPlace.playing) {
      session.showServerRejection('STATE_CONFLICT');
      return;
    }
    // Canonical is still the pre-move board while the authoritative request runs.
    final preState = session.view.canonicalState;
    final preEnvelope = _rankedEnvelope;
    final preCelestial = _rankedPublicBoard;
    if (preCelestial != null &&
        (preCelestial.board != preState ||
            preCelestial.stateHash != board['stateHash'])) {
      session.showServerRejection('STATE_CONFLICT');
      return;
    }
    final revision = board['boardRevision'];
    final writer = board['writerGeneration'];
    final key =
        _pendingKey ??
        'tap-$id-${board['ordinal']}-$revision-$offerIndex-${tap.row}-${tap.column}';
    final body = {
      'commandType': 'move',
      'idempotencyKey': key,
      'move': {
        'offerIndex': offerIndex,
        'tap': [tap.row, tap.column],
        'expectedBoardRevision': revision,
        'writerGeneration': writer,
      },
    };
    await _sendCommand(
      body,
      key: key,
      fromPlay: true,
      retryTimedOutMove: true,
      preState: preState,
      preEnvelope: preEnvelope,
      preCelestial: preCelestial,
      offerIndex: offerIndex,
      tap: tap,
      moveTraceId: moveTraceId,
      moveClock: moveClock,
    );
  }

  /// Called by the host app on foreground/background transitions.
  ///
  /// Resumed is foreground. Inactive, hidden, paused and detached cancel the
  /// renewal timer. A resumed app with an expired session recovers it here;
  /// the next protected read recovers independently if this callback is missed.
  void setAppForeground(bool foreground) {
    _appForeground = foreground;
    if (foreground) {
      _rankedCelestial?.leaveBackground();
    } else {
      _womboRetryTimer?.cancel();
      _rankedCelestial?.enterBackground();
      session.reconcileScorePresentation();
    }
    _sessionRenewalTimer?.cancel();
    if (foreground) {
      unawaited(_onForegroundSession());
      _kickPersonalRecordsSync();
    }
  }

  Future<void> _onForegroundSession() async {
    _logSession('foreground_session_check');
    if (_disposed || !_appForeground) return;
    final refresh = _refreshInFlight;
    if (refresh != null) {
      await refresh;
      if (_disposed || !_appForeground) return;
    }
    if (!_sessionReadableNow()) {
      if (_activeWriterMustBePreserved) {
        await _renewActiveSession();
        return;
      }
      await _recoverReadableSession();
      return;
    }
    await _renewActiveSession();
  }

  /// A secret without identity and a future expiry is not a readable session.
  bool _sessionReadableNow() {
    final secret = api.sessionSecret;
    final expiry = _sessionExpiresAtMs;
    if (secret == null || secret.isEmpty) return false;
    if (!_isSessionUuid(_verifiedSessionPlayerId) ||
        !_isSessionUuid(_verifiedSessionId)) {
      return false;
    }
    if (expiry == null) return false;
    return _nowMs < expiry - 1500;
  }

  /// Active gameplay keeps its writer. A readable replacement session must
  /// not be minted underneath an in-progress series or an in-flight claim.
  bool get _activeWriterMustBePreserved =>
      _writerFence > 0 ||
      _renewingWriter ||
      moveInFlight ||
      (seriesId != null &&
          (route.place == TournamentPlace.playing ||
              route.place == TournamentPlace.transition));

  /// Schedule before expiry, independently of any player input. An in-place
  /// extension cannot change session, device, writer binding or generation.
  void _scheduleSessionRenewal() {
    _sessionRenewalTimer?.cancel();
    final expiry = _sessionExpiresAtMs;
    if (!_appForeground ||
        _disposed ||
        expiry == null ||
        api.sessionSecret == null) {
      return;
    }
    final now = _nowMs;
    final remaining = expiry - now;
    if (remaining <= 1500) return;
    // Refresh with enough time for a normal network round-trip; the 45s UAT
    // profile renews about 12s before expiration.
    final lead = remaining > 24000
        ? 12000
        : (remaining ~/ 3).clamp(1000, 12000);
    final wait = (remaining - lead).clamp(0, 1800000).toInt();
    _sessionRenewalTimer = Timer(Duration(milliseconds: wait), () {
      unawaited(_renewActiveSession());
    });
  }

  Future<bool> _renewActiveSession({bool allowReplacement = true}) {
    if (_sessionRenewalInFlight != null) return _sessionRenewalInFlight!;
    final generation = _sessionRenewalGeneration;
    final operation = _renewActiveSessionBody(generation, allowReplacement);
    _sessionRenewalInFlight = operation;
    // Only clear the slot if this Future is still the current in-flight work.
    // A bare `= null` in whenComplete would wipe a newer renewal started after
    // invalidateTournamentGameplaySession nullled the previous pointer.
    operation.whenComplete(() {
      if (identical(_sessionRenewalInFlight, operation) &&
          generation == _sessionRenewalGeneration) {
        _sessionRenewalInFlight = null;
      }
    });
    return operation;
  }

  Future<bool> _renewActiveSessionBody(
    int generation,
    bool allowReplacement,
  ) async {
    if (_disposed ||
        generation != _sessionRenewalGeneration ||
        !_appForeground ||
        api.sessionSecret == null) {
      return false;
    }
    if (_refreshInFlight != null || moveInFlight || _renewingWriter) {
      _sessionRenewalTimer?.cancel();
      _sessionRenewalTimer = Timer(const Duration(milliseconds: 500), () {
        unawaited(_renewActiveSession());
      });
      return false;
    }
    final originalSecret = api.sessionSecret;
    final originalSessionId = _verifiedSessionId;
    final originalPlayerId = _verifiedSessionPlayerId;
    if (originalSessionId == null || originalPlayerId == null) return false;
    InteractionPerf.mark('tournament.session.renew.proactive');
    final response = await api.patch('/v1/tournament/session');
    if (_disposed ||
        generation != _sessionRenewalGeneration ||
        originalSecret != api.sessionSecret ||
        originalSessionId != _verifiedSessionId ||
        originalPlayerId != _verifiedSessionPlayerId) {
      unawaited(
        DiagnosticRuntime.logger.log(
          LogEvent(
            level: LogLevel.info,
            code: LogCode.sessionRestoreFailed,
            operation: 'tournament_session_stale_response_discarded',
            errorCode: 'STALE_RENEWAL',
          ),
        ),
      );
      return false;
    }
    if (response.status == 200 &&
        response.map['sessionId'] == originalSessionId &&
        response.map['playerId'] == originalPlayerId) {
      final nextExpiry = tournamentInt(response.map['expiresAtMs']);
      if (nextExpiry == null || nextExpiry <= _nowMs) {
        return false;
      }
      _sessionExpiresAtMs = nextExpiry;
      InteractionPerf.mark('tournament.session.renew.proactive.ready');
      _scheduleSessionRenewal();
      return true;
    }
    // Do not create a second writer or replay a command from a timer.
    // An expired/revoked session is handled by explicit signed recovery.
    if (response.status == 401) {
      // Keep the expired timestamp so the next command enters signed recovery.
      // Do not mint a replacement writer from the timer. Readable recovery
      // runs only when no active writer would be displaced.
      if (generation == _sessionRenewalGeneration &&
          originalSecret == api.sessionSecret) {
        _sessionExpiresAtMs = _nowMs - 1;
        if (allowReplacement && !_activeWriterMustBePreserved) {
          unawaited(_recoverReadableSession(replaceRejectedSecret: true));
        }
      }
    }
    _sessionRenewalTimer?.cancel();
    if (response.status != 401 &&
        _appForeground &&
        generation == _sessionRenewalGeneration) {
      _sessionRenewalTimer = Timer(const Duration(seconds: 2), () {
        unawaited(_renewActiveSession());
      });
    }
    return false;
  }

  /// Last-resort recovery if the proactive timer could not run (suspended
  /// background app, lost connectivity or device-clock drift).
  Future<bool> _ensureLiveWriterSession() async {
    if (_sessionReadableNow()) return true;
    if (_renewingWriter) return false;
    _writerFence++;
    _renewingWriter = true;
    notifyListeners();
    try {
      final renewed = await _renewActiveSession(allowReplacement: false);
      if (renewed && _sessionReadableNow()) return true;
      // The backend forbids writer handoff before the old session expires.
      final expiry = _sessionExpiresAtMs;
      if (expiry != null) {
        final remaining = expiry + 150 - _nowMs;
        if (remaining > 0) {
          await Future<void>.delayed(Duration(milliseconds: remaining));
        }
      }
      InteractionPerf.mark('tournament.session.renew.before_command');
      await refreshTournament(preserveRoute: true);
      // After session rotation, re-bind the selected/active manifest writer.
      // Never invent client `_today()` — only explicit selected or active date.
      final reclaimDate =
          selectedWeeklyDay != null &&
              (selectedWeeklyDay!.canStart || selectedWeeklyDay!.canResume)
          ? selectedWeeklyDay!.date
          : activeManifestUtcDate;
      if (reclaimDate != null &&
          RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(reclaimDate) &&
          !rankedAuthRequired) {
        await loadDay(presentHome: false, originalUtcDate: reclaimDate);
      }
      final ready =
          tournamentReady && !rankedWriterLocked && api.sessionSecret != null;
      if (!ready && route.place == TournamentPlace.playing) {
        session.showServerRejection(tournamentNoticeCode ?? 'UNAUTHENTICATED');
      }
      return ready;
    } finally {
      _writerFence--;
      _renewingWriter = false;
      notifyListeners();
    }
  }

  Future<void> _sendCommand(
    Object body, {
    required String key,
    required bool fromPlay,
    bool deferTimeoutNotice = false,
    bool retryTimedOutMove = false,
    GameState? preState,
    TournamentDynamicFunState? preEnvelope,
    CelestialRankedPublicBoard? preCelestial,
    int? offerIndex,
    Coordinate? tap,
    String? moveTraceId,
    Stopwatch? moveClock,
  }) async {
    final id = seriesId;
    if (id == null) return;
    final commandNavEpoch = _resolutionNavEpoch;
    final commandOrdinal = board['ordinal'];
    final commandRevision = board['boardRevision'];
    final commandWriter = board['writerGeneration'];
    final commandSessionId = _verifiedSessionId;
    final commandSecret = api.sessionSecret;
    final accountEpoch = accountStateEpoch;
    final tournamentEpoch = _tournamentEpoch;
    final scopeKey = identity.activeScope.storageKey;
    final commandToken = Object();
    _activeAuthoritativeCommand = commandToken;
    bool stillOwns() =>
        !_disposed &&
        identical(_activeAuthoritativeCommand, commandToken) &&
        id == seriesId &&
        _ownsAccountPresentation(
          tournamentEpoch: tournamentEpoch,
          accountEpoch: accountEpoch,
          scopeKey: scopeKey,
        );
    moveInFlight = true;
    _writerFence++;
    scoreDelta = null;
    noticeCode = null;
    notifyListeners();
    try {
      Future<UatHttpResult> send() =>
          moveTraceId == null || !DiagnosticRuntime.policy.captureMemory
          ? api.post('/v1/tournament/series/$id/commands', body)
          : api.postTraced(
              '/v1/tournament/series/$id/commands',
              body,
              traceId: moveTraceId,
            );
      var response = await send();
      // A timeout is an unknown outcome, not a rejection. Retry exactly once
      // with the identical command while the original writer still owns this
      // board. The durable server journal deduplicates it even if the first
      // response was lost after commit. Never replay a definitive rejection.
      if (retryTimedOutMove &&
          fromPlay &&
          response.status == 0 &&
          response.isTimeout &&
          key.isNotEmpty &&
          stillOwns() &&
          _appForeground &&
          commandNavEpoch == _resolutionNavEpoch &&
          route.place == TournamentPlace.playing &&
          board['ordinal'] == commandOrdinal &&
          board['boardRevision'] == commandRevision &&
          board['writerGeneration'] == commandWriter &&
          commandSessionId != null &&
          commandSessionId == _verifiedSessionId &&
          commandSecret != null &&
          commandSecret == api.sessionSecret &&
          !rankedWriterLocked &&
          !_renewingWriter &&
          _sessionReadableNow()) {
        response = await send();
      }
      _lastAdvanceAdmission = _parseAdvanceAdmission(response.map);
      if (moveTraceId != null && moveClock != null) {
        _movePhase('move_command_returned', moveTraceId, moveClock);
      }
      if (!stillOwns()) return;
      if (response.status == 0) {
        _pending = body;
        _pendingKey = key;
        _pendingPreState = preState;
        _pendingPreEnvelope = preEnvelope;
        _pendingPreCelestial = preCelestial;
        _pendingOfferIndex = offerIndex;
        _pendingTap = tap;
        if (!deferTimeoutNotice || !response.isTimeout) {
          noticeCode = 'outcome_unknown';
        }
        if (fromPlay) session.markAuthoritativeUnknown();
        return;
      }
      _clearPendingCommand();
      session.clearAuthoritativeUnknown();
      if (response.status == 200) {
        rankedWriterLocked = false;
        if (fromPlay && preState != null && offerIndex != null && tap != null) {
          // The server can attach a post-admission authoritative snapshot
          // to the command response. Trust it ONLY when its series, revision,
          // hash and game-state shape match the committed decision. Otherwise
          // keep the unchanged GET /board recovery path (no speculative play).
          final attached = response.map['authoritativeBoard'];
          Map<String, Object?>? attachedBoard;
          if (attached is Map) {
            try {
              final candidate = Map<String, Object?>.from(attached);
              if (candidate['seriesId'] == id &&
                  candidate['boardRevision'] == response.map['boardRevision'] &&
                  candidate['stateHash'] == response.map['stateHash'] &&
                  candidate['state'] is Map &&
                  candidate['writerGeneration'] != null) {
                final parsed = parseRankedBoardState(
                  candidate['state'],
                  allowCelestial: TournamentCelestialConfig.enabled,
                );
                if (parsed.celestial != null &&
                    (parsed.celestial!.stateHash != candidate['stateHash'] ||
                        candidate['ordinal'] != commandOrdinal)) {
                  throw const FormatException('celestial_board_binding');
                }
                attachedBoard = candidate;
              }
            } catch (_) {
              // Malformed/mismatched attached board must never be rendered.
            }
          }
          final bool ok;
          if (attachedBoard != null) {
            _applyBoard(attachedBoard, reveal: false);
            if (moveTraceId != null && moveClock != null) {
              _movePhase('move_board_embedded', moveTraceId, moveClock);
            }
            ok = true;
          } else {
            ok = await _reload(
              reveal: false,
              followGameplay: false,
              moveTraceId: moveTraceId,
            );
          }
          if (moveTraceId != null && moveClock != null) {
            _movePhase('move_board_reloaded', moveTraceId, moveClock);
          }
          if (!ok ||
              !stillOwns() ||
              commandNavEpoch != _resolutionNavEpoch ||
              route.place != TournamentPlace.playing ||
              id != seriesId) {
            return;
          }
          await _presentAuthoritativeMove(
            preState: preState,
            preEnvelope: preEnvelope,
            preCelestial: preCelestial,
            commandResponse: response.map,
            offerIndex: offerIndex,
            tap: tap,
            moveTraceId: moveTraceId,
            moveClock: moveClock,
          );
          return;
        }
        final ok = await _reload(reveal: true, followGameplay: true);
        if (!ok) return;
        if (route.place == TournamentPlace.results ||
            route.place == TournamentPlace.transition) {
          _subgameEndCue(route.place);
        }
        return;
      }
      _rejectCue();
      _cancelPendingResolutionNav();
      if (response.status == 401) {
        // Auth rejected this command. Re-establish a verified session and
        // server-owned writer binding, but NEVER replay the command here.
        session.showServerRejection('UNAUTHENTICATED');
        _sessionExpiresAtMs = null;
        await refreshTournament(preserveRoute: true);
        if (tournamentReady &&
            seriesId == id &&
            route.place == TournamentPlace.playing) {
          await _reload(reveal: true, followGameplay: false);
        }
        _haptic((feel) => feel.rejected());
        return;
      }
      if (response.error == 'WRITER_NOT_AUTHORIZED') {
        // Do not replay the rejected move or weaken the server writer fence.
        _clearPendingCommand();
        session.clearAuthoritativeUnknown();
        session.showServerRejection('WRITER_NOT_AUTHORIZED');
        rankedWriterLocked = true;
        noticeCode = 'WRITER_NOT_AUTHORIZED';
        tournamentNoticeCode = 'WRITER_NOT_AUTHORIZED';
        errorCode = null;
        // Once only: ask the server to restore/verify this session and the
        // writer binding, then explicitly re-read writerSessionMatches.
        // Never treat readable board/claim as writer authorization.
        if (_verifiedSessionId != null && api.sessionSecret != null) {
          await refreshTournament(preserveRoute: true);
          if (id == seriesId &&
              route.place == TournamentPlace.playing &&
              api.sessionSecret != null &&
              !session.authoritativeOutcomeUnknown) {
            final verified = await _tournamentRead(
              '/v1/tournament/series/$id/board',
              preserveWriter: true,
            );
            if (verified.status == 200 &&
                verified.map['writerSessionMatches'] == true) {
              _applyBoard(verified.map, reveal: false);
              rankedWriterLocked = false;
              tournamentNoticeCode = null;
              tournamentSync = TournamentSyncState.ready;
              noticeCode = null;
              notifyListeners();
            } else {
              rankedWriterLocked = true;
              noticeCode = 'WRITER_NOT_AUTHORIZED';
              tournamentNoticeCode = 'WRITER_NOT_AUTHORIZED';
              notifyListeners();
            }
          }
        }
        // Existing rejection copy / haptics; no speculative score or move.
        _haptic((feel) => feel.rejected());
        return;
      }
      final ok = await _reload(reveal: true, followGameplay: false);
      noticeCode = response.error;
      if (ok && route.place == TournamentPlace.playing) {
        session.showServerRejection(response.error);
      }
      _haptic((feel) => feel.rejected());
    } finally {
      if (moveTraceId != null && moveClock != null) {
        _movePhase('move_pipeline_returned', moveTraceId, moveClock);
      }
      _writerFence--;
      if (identical(_activeAuthoritativeCommand, commandToken)) {
        _activeAuthoritativeCommand = null;
        if (!_disposed) {
          moveInFlight = false;
          notifyListeners();
        }
      }
    }
  }

  /// Reloads board metadata, then arms Practice-parity animation before any
  /// Transition / Results navigation.
  Future<void> _presentAuthoritativeMove({
    required GameState preState,
    TournamentDynamicFunState? preEnvelope,
    CelestialRankedPublicBoard? preCelestial,
    Map<String, Object?>? commandResponse,
    required int offerIndex,
    required Coordinate tap,
    String? moveTraceId,
    Stopwatch? moveClock,
  }) async {
    _cancelPendingResolutionNav();
    final epoch = _resolutionNavEpoch;
    final tournamentEpoch = _tournamentEpoch;
    final currentSeries = seriesId;
    final raw = board['state'];
    if (raw is! Map) {
      noticeCode = 'BOARD_UNREADABLE';
      session.showServerRejection('BOARD_UNREADABLE');
      notifyListeners();
      return;
    }
    late final RankedBoardSnapshot authoritative;
    try {
      authoritative = parseRankedBoardState(
        raw,
        allowCelestial: TournamentCelestialConfig.enabled,
      );
      if (authoritative.celestial != null &&
          authoritative.celestial!.stateHash != board['stateHash']) {
        throw const FormatException('celestial_board_hash');
      }
    } catch (_) {
      if (preCelestial != null || (raw['contract'] == kCelestialRankedRules || raw['contract'] == kFinalCelestialRankedRules)) {
        session.returnToMenu();
      }
      noticeCode = 'BOARD_UNREADABLE';
      session.showServerRejection('BOARD_UNREADABLE');
      notifyListeners();
      return;
    }

    // Stay on the play screen while AccessibleBoard runs AnimationScript.
    route = const TournamentRoute(place: TournamentPlace.playing);
    errorCode = null;

    if (moveTraceId != null && moveClock != null) {
      _movePhase('move_animation_arming', moveTraceId, moveClock);
    }
    MoveApplied? applied;
    if (preCelestial != null || authoritative.celestial != null) {
      final post = authoritative.celestial;
      if (post == null) {
        session.returnToMenu();
        noticeCode = 'BOARD_UNREADABLE';
        notifyListeners();
        return;
      }
      try {
        final receipt = commandResponse?['admissionResult'];
        if (preCelestial == null ||
            receipt is! Map ||
            receipt['seriesKey'] != currentSeries ||
            receipt['playerId'] != _verifiedSessionPlayerId ||
            receipt['decision'] != 'apply' ||
            receipt['stateHash'] != post.stateHash ||
            receipt['subgameOrdinal'] != board['ordinal'] ||
            receipt['boardRevision'] != board['boardRevision'] ||
            commandResponse?['boardRevision'] != board['boardRevision'] ||
            commandResponse?['stateHash'] != post.stateHash ||
            board['stateHash'] != post.stateHash) {
          throw const FormatException('celestial_receipt_binding');
        }
        final presentation = parseCelestialRankedPresentation(
          receipt['celestialPresentation'],
          pre: preCelestial,
          move: Move(offerIndex: offerIndex, tap: tap),
          expectedAfterHash: post.stateHash,
        );
        if (presentation.snapshot.board != post.board ||
            presentation.snapshot.cursor != post.cursor ||
            canonicalJsonV3(
                  presentation.snapshot.preview
                      .map((r) => r.map((p) => p?.toJson()).toList())
                      .toList(),
                ) !=
                canonicalJsonV3(
                  post.preview
                      .map((r) => r.map((p) => p?.toJson()).toList())
                      .toList(),
                )) {
          throw const FormatException('celestial_receipt_snapshot');
        }
        applied = session.applyRankedCelestialPresentation(presentation);
      } catch (_) {
        // Verified current board wins; never invent animation or award.
      }
      if (applied == null) {
        session.showAuthoritative(post.board, celestial: post);
      }
    } else {
      applied = session.applyAuthoritativeResolution(
        preState: preState,
        offerIndex: offerIndex,
        tap: tap,
        authoritative: authoritative.board,
        resolve: rankedPresentationResolver(
          preEnvelope: preEnvelope,
          authoritativeEnvelope: authoritative.dynamicFun,
        ),
      );
    }
    if (moveTraceId != null && moveClock != null) {
      _movePhase('move_resolution_applied', moveTraceId, moveClock);
    }
    final delta = applied?.scoreDelta ?? 0;
    scoreDelta = delta > 0 ? delta : null;
    // Celestial owns placement/clear audio and haptics for Dynamic Fun.
    if (applied != null && rankedCelestial == null) {
      if (delta > 0) {
        sfx.play(GameSfxEvent.clear);
        _haptic((feel) => feel.cleared());
      } else {
        sfx.play(GameSfxEvent.place);
        _haptic((feel) => feel.accepted());
      }
    }

    final phase = day?.phase ?? DayPhase.unknown;
    if (day?.verificationState != null) {
      results = const {};
      resultsError = null;
      resultsVerificationState = day!.verificationState;
      _armPendingResolutionNav(TournamentPlace.results);
      unawaited(_persistHomeSnapshot());
    } else if (phase == DayPhase.completed) {
      await _loadResults(
        stillCurrent: () =>
            epoch == _resolutionNavEpoch &&
            tournamentEpoch == _tournamentEpoch &&
            currentSeries == seriesId &&
            route.place == TournamentPlace.playing,
      );
      if (epoch != _resolutionNavEpoch ||
          tournamentEpoch != _tournamentEpoch ||
          currentSeries != seriesId ||
          route.place != TournamentPlace.playing) {
        return;
      }
      _armPendingResolutionNav(TournamentPlace.results);
    } else if (day?.awaitAdvance == true) {
      _armPendingResolutionNav(TournamentPlace.transition);
    } else {
      _cancelPendingResolutionNav();
    }
    notifyListeners();
  }

  void _armPendingResolutionNav(TournamentPlace place) {
    // Called only by an accepted authoritative move path, not by restoring or
    // opening an already completed result. Never count a predicted state.
    final id = seriesId;
    final ordinal = day?.ordinal;
    final raw = board['state'];
    if (ads != null && id != null && ordinal != null && raw is Map) {
      try {
        if (parseRankedBoardState(
              raw,
              allowCelestial: TournamentCelestialConfig.enabled,
            ).board.status ==
            GameStatus.ended) {
          final manager = ads!;
          final epoch = _adCompletionEpoch;
          unawaited(
            manager.recordCompletion('tournament', '$id:$ordinal').then((
              boundary,
            ) {
              if (!_disposed &&
                  _adCompletionEpoch == epoch &&
                  seriesId == id &&
                  day?.ordinal == ordinal &&
                  boundary != null) {
                adCompletionBoundary = boundary;
              }
            }),
          );
        }
      } catch (_) {
        // Advertising is not authoritative game state and must fail open.
      }
    }
    _resolutionHold?.cancel();
    final script = session.view.activeScript;
    _pendingResolutionId = script?.resolutionId;
    _pendingAfterResolution = place;
    _awaitingResolutionNav = false;
    // If resolution already settled (no script / reduce-motion settle), navigate.
    _onSessionResolution();
  }

  void _cancelPendingResolutionNav() {
    _adCompletionEpoch++;
    adCompletionBoundary = null;
    _resolutionNavEpoch += 1;
    _pendingResolutionId = null;
    _resolutionHold?.cancel();
    _resolutionHold = null;
    _pendingAfterResolution = null;
    _awaitingResolutionNav = false;
  }

  bool get _platformReduceMotion {
    final override = _reduceMotion;
    if (override != null) return override();
    return PlatformDispatcher.instance.accessibilityFeatures.reduceMotion;
  }

  void _onSessionResolution() {
    final pending = _pendingAfterResolution;
    if (pending == null) return;

    final view = session.view;
    final script = view.activeScript;
    if (script != null && script.resolutionId != _pendingResolutionId) return;

    // Keep the board mounted until AccessibleBoard completes the script.
    if (view.phase == GameScreenPhase.resolving) return;
    if (_awaitingResolutionNav) return;
    _awaitingResolutionNav = true;
    final epoch = _resolutionNavEpoch;
    final resolutionId = _pendingResolutionId;

    if (_platformReduceMotion) {
      unawaited(_commitPendingResolutionNav(epoch, resolutionId));
      return;
    }

    _resolutionHold?.cancel();
    final expected = pending;
    _resolutionHold = Timer(kResolutionCompletionBeat, () {
      if (_resolutionNavEpoch != epoch ||
          _pendingAfterResolution != expected ||
          _pendingResolutionId != resolutionId ||
          route.place != TournamentPlace.playing) {
        return;
      }
      final currentScript = session.view.activeScript;
      if (currentScript != null && currentScript.resolutionId != resolutionId) {
        return;
      }
      if (session.view.phase == GameScreenPhase.resolving) {
        _awaitingResolutionNav = false;
        _onSessionResolution();
        return;
      }
      unawaited(_commitPendingResolutionNav(epoch, resolutionId));
    });
  }

  Future<void> _commitPendingResolutionNav(int epoch, int? resolutionId) async {
    if (_resolutionNavEpoch != epoch ||
        _pendingResolutionId != resolutionId ||
        route.place != TournamentPlace.playing) {
      return;
    }
    final pending = _pendingAfterResolution;
    _pendingAfterResolution = null;
    _pendingResolutionId = null;
    _resolutionNavEpoch += 1;
    _awaitingResolutionNav = false;
    _resolutionHold?.cancel();
    _resolutionHold = null;
    if (pending == null) return;

    if (pending == TournamentPlace.results) {
      route = const TournamentRoute(place: TournamentPlace.results);
      _subgameEndCue(TournamentPlace.results);
    } else if (pending == TournamentPlace.transition) {
      scoreDelta = null;
      route = const TournamentRoute(place: TournamentPlace.transition);
      _subgameEndCue(TournamentPlace.transition);
    }
    notifyListeners();
  }

  Future<bool> _reload({
    required bool reveal,
    required bool followGameplay,
    String? moveTraceId,
  }) async {
    final id = seriesId;
    if (id == null) return false;
    final tournamentEpoch = _tournamentEpoch;
    final accountEpoch = accountStateEpoch;
    final view = await _tournamentRead(
      '/v1/tournament/series/$id/board',
      preserveWriter: true,
      traceId: moveTraceId,
    );
    if (!_ownsAccountPresentation(
          tournamentEpoch: tournamentEpoch,
          accountEpoch: accountEpoch,
        ) ||
        id != seriesId) {
      return false;
    }
    if (!_accepted(view, const {200}, degradedOnFailure: localReady)) {
      return false;
    }
    _applyBoard(view.map, reveal: reveal);
    final phase = day?.phase ?? DayPhase.unknown;
    if (day?.verificationState != null) {
      results = const {};
      resultsError = null;
      resultsVerificationState = day!.verificationState;
      if (followGameplay) {
        route = const TournamentRoute(place: TournamentPlace.results);
      }
    } else if (phase == DayPhase.completed) {
      if (followGameplay) {
        await _loadResults();
        route = const TournamentRoute(place: TournamentPlace.results);
      } else if (!reveal) {
        // Caller presents animation then navigates after the completion beat.
      } else {
        route = const TournamentRoute();
      }
    } else if (day?.awaitAdvance == true) {
      if (followGameplay) {
        scoreDelta = null;
        route = const TournamentRoute(place: TournamentPlace.transition);
      }
    } else if (reveal) {
      route = const TournamentRoute(place: TournamentPlace.playing);
    }
    errorCode = null;
    notifyListeners();
    if (TournamentPredictionConfig.enabled &&
        route.place == TournamentPlace.playing) {
      unawaited(_tryBindCommandJournal());
    }
    return true;
  }

  Future<void> _openLeagueStandings() async {
    final request = ++_leaderboardRequest;
    final tournamentEpoch = _tournamentEpoch;
    final accountEpoch = accountStateEpoch;
    bool stillCurrent() =>
        request == _leaderboardRequest &&
        _ownsAccountPresentation(
          tournamentEpoch: tournamentEpoch,
          accountEpoch: accountEpoch,
        );
    void abandonIfCurrent() {
      if (request != _leaderboardRequest) return;
      if (stillCurrent()) return;
      busy = false;
      notifyListeners();
    }

    _cancelPendingResolutionNav();
    await _openLeagueBoard(
      preserveReturn: false,
      stillCurrent: stillCurrent,
      abandonIfCurrent: abandonIfCurrent,
    );
  }

  Future<void> _readHistoricalRanking({
    required bool weekly,
    String? week,
    bool fromHome = false,
  }) async {
    final request = ++_leaderboardRequest;
    final preserveWriter = _activeWriterMustBePreserved;
    final tournamentEpoch = _tournamentEpoch;
    final accountEpoch = accountStateEpoch;
    bool stillCurrent() =>
        request == _leaderboardRequest &&
        _ownsAccountPresentation(
          tournamentEpoch: tournamentEpoch,
          accountEpoch: accountEpoch,
        );
    void abandonIfCurrent() {
      if (request != _leaderboardRequest) return;
      if (stillCurrent()) return;
      busy = false;
      notifyListeners();
    }

    _cancelPendingResolutionNav();
    if (fromHome) category = 'ALL';
    final opened = route.open(
      weekly ? TournamentPlace.weekly : TournamentPlace.daily,
    );
    // Commit tab/place before any await so the first painted frame matches
    // the requested board (Home → Weekly must not flash Daily).
    final switching = route.place != opened.place;
    route = opened;
    if (switching || fromHome) {
      leaderboard = const {};
      nextCursor = null;
      weeklyFinal = false;
    }
    busy = true;
    errorCode = null;
    notifyListeners();

    if (weekly && weeks.isEmpty) {
      final listed = await _tournamentRead(
        '/v1/tournament/leaderboards/weeks',
        preserveWriter: preserveWriter,
      );
      if (!stillCurrent()) {
        abandonIfCurrent();
        return;
      }
      if (!_accepted(listed, const {200}, degradedOnFailure: true)) {
        busy = false;
        notifyListeners();
        return;
      }
      weeks = [
        for (final item in (listed.map['weeks'] as List? ?? const []))
          item.toString(),
      ];
      weekStart ??= weeks.isEmpty ? null : weeks.first;
    }
    if (!stillCurrent()) {
      abandonIfCurrent();
      return;
    }
    if (weekly && fromHome && weeks.isNotEmpty) weekStart = weeks.first;
    final selectedWeek = week ?? weekStart;
    if (weekly) weekStart = selectedWeek;
    if (weekly && (selectedWeek == null || selectedWeek.isEmpty)) {
      leaderboard = const {'rows': []};
      weeklyFinal = false;
      busy = false;
      notifyListeners();
      return;
    }
    final path = _leaderboardPath(weekly: weekly, week: selectedWeek);
    final response = await _tournamentRead(
      path,
      preserveWriter: preserveWriter,
    );
    if (!stillCurrent()) {
      abandonIfCurrent();
      return;
    }
    if (!_accepted(response, const {200}, degradedOnFailure: true)) {
      busy = false;
      notifyListeners();
      return;
    }
    leaderboard = fenceLeaderboardPayload(
      response.map,
      locallyBlockedPublicIds,
    );
    nextCursor = _cursor(response.map['nextCursor']);
    weeklyFinal = response.map['state'] == 'FINAL';
    tournamentNoticeCode = null;
    busy = false;
    notifyListeners();
  }

  Future<void> _openLeagueBoard({
    required bool preserveReturn,
    required bool Function() stillCurrent,
    required void Function() abandonIfCurrent,
  }) async {
    category = 'ALL';
    final opened = preserveReturn
        ? TournamentRoute(
            place: TournamentPlace.weekly,
            leaderboardReturn: route.leaderboardReturn ?? TournamentPlace.home,
          )
        : route.open(TournamentPlace.weekly);
    route = opened;
    leagueStandings = const {};
    leagueSummit = const {};
    ++_leagueSummitRequest;
    leagueSummitInFlight = false;
    busy = true;
    errorCode = null;
    notifyListeners();

    final verified = sessionAuth?.cachedAccess?.isVerified == true;
    if (!verified) {
      busy = false;
      errorCode = 'RANKED_AUTH_REQUIRED';
      notifyListeners();
      return;
    }

    final standings = await api.get('/v1/tournament/league/standings');
    if (!stillCurrent()) {
      abandonIfCurrent();
      return;
    }
    if (!_accepted(standings, const {200}, degradedOnFailure: true)) {
      busy = false;
      notifyListeners();
      return;
    }
    leagueStandings = standings.map;
    weeklyFinal = standings.map['state'] == 'FINAL';
    tournamentNoticeCode = null;
    busy = false;
    notifyListeners();
  }

  /// Lazy Zirve read. Does not accept a league/tier selector.
  Future<void> loadLeagueSummit({
    bool more = false,
    bool refresh = false,
  }) async {
    if (leagueSummitInFlight) return;
    if (!more && !refresh && leagueSummit.isNotEmpty) return;
    final verified = sessionAuth?.cachedAccess?.isVerified == true;
    if (!verified) {
      errorCode = 'RANKED_AUTH_REQUIRED';
      notifyListeners();
      return;
    }
    final cursor = more ? leagueSummit['nextCursor']?.toString() : null;
    if (more && (cursor == null || cursor.isEmpty)) return;
    final tournamentEpoch = _tournamentEpoch;
    final accountEpoch = accountStateEpoch;
    final request = ++_leagueSummitRequest;
    leagueSummitInFlight = true;
    errorCode = null;
    notifyListeners();
    final path = cursor == null || cursor.isEmpty
        ? '/v1/tournament/league/summit'
        : '/v1/tournament/league/summit?cursor=${Uri.encodeQueryComponent(cursor)}';
    final response = await api.get(path);
    if (_disposed ||
        request != _leagueSummitRequest ||
        tournamentEpoch != _tournamentEpoch ||
        accountEpoch != accountStateEpoch) {
      return;
    }
    leagueSummitInFlight = false;
    if (!_accepted(response, const {200}, degradedOnFailure: true)) {
      notifyListeners();
      return;
    }
    if (more) {
      final previous = [
        for (final row
            in leagueSummit['rows'] is List
                ? leagueSummit['rows'] as List
                : const [])
          if (row is Map) row,
      ];
      final incoming = [
        for (final row
            in response.map['rows'] is List
                ? response.map['rows'] as List
                : const [])
          if (row is Map) row,
      ];
      leagueSummit = {
        ...response.map,
        'rows': [...previous, ...incoming],
      };
    } else {
      leagueSummit = response.map;
    }
    notifyListeners();
  }

  // Old UI callers cannot request global pagination.
  Future<void> loadMoreLeaderboard() => Future<void>.value();

  /// Historical pagination contract exercised only by compatibility tests.
  @visibleForTesting
  Future<void> loadMoreHistoricalRankingForTest() async {
    final cursor = nextCursor;
    if (cursor == null || busy) return;
    final request = ++_leaderboardRequest;
    final preserveWriter = _activeWriterMustBePreserved;
    final tournamentEpoch = _tournamentEpoch;
    final accountEpoch = accountStateEpoch;
    final weekly = route.place == TournamentPlace.weekly;
    final week = weekStart;
    busy = true;
    notifyListeners();
    final response = await _tournamentRead(
      _leaderboardPath(weekly: weekly, week: week, cursor: cursor),
      preserveWriter: preserveWriter,
    );
    if (request != _leaderboardRequest) return;
    if (!_ownsAccountPresentation(
      tournamentEpoch: tournamentEpoch,
      accountEpoch: accountEpoch,
    )) {
      busy = false;
      notifyListeners();
      return;
    }
    if (!_accepted(response, const {200}, degradedOnFailure: true)) return;
    final existing = leaderboard['rows'];
    final more = response.map['rows'];
    leaderboard = fenceLeaderboardPayload({
      ...response.map,
      'rows': [if (existing is List) ...existing, if (more is List) ...more],
    }, locallyBlockedPublicIds);
    nextCursor = _cursor(response.map['nextCursor']);
    weeklyFinal = response.map['state'] == 'FINAL';
    busy = false;
    notifyListeners();
  }

  String _leaderboardPath({
    required bool weekly,
    String? week,
    String? cursor,
  }) {
    final base = weekly
        ? '/v1/tournament/leaderboards/weekly?weekStart=$week&category=$category&pageSize=50'
        : '/v1/tournament/leaderboards/daily?date=${_today()}&category=$category&pageSize=50';
    if (cursor == null || cursor.isEmpty) return base;
    return '$base&cursor=${Uri.encodeQueryComponent(cursor)}';
  }

  String? _cursor(Object? value) {
    final text = value?.toString();
    if (text == null || text.isEmpty || text == 'null') return null;
    return text;
  }

  Future<void> _loadResults({bool Function()? stillCurrent}) async {
    final id = seriesId;
    if (id == null) return;
    final tournamentEpoch = _tournamentEpoch;
    final accountEpoch = accountStateEpoch;
    final response = await _tournamentRead('/v1/tournament/series/$id/results');
    if (stillCurrent != null && !stillCurrent()) return;
    if (!_ownsAccountPresentation(
      tournamentEpoch: tournamentEpoch,
      accountEpoch: accountEpoch,
    )) {
      return;
    }
    if (id != seriesId) return;
    final verification = response.map['seriesId'] == id
        ? parseTournamentVerificationState(response.map['verificationState'])
        : null;
    if (response.status == 200) {
      results = response.map;
      resultsError = null;
      resultsVerificationState = null;
    } else if ((response.status == 202 &&
            verification == TournamentVerificationState.pending) ||
        (response.status == 409 &&
            (verification == TournamentVerificationState.delayed ||
                verification == TournamentVerificationState.rejected))) {
      results = const {};
      resultsError = null;
      resultsVerificationState = verification;
    } else {
      results = const {};
      resultsError = response.error;
    }
  }

  void _applyBoard(Map<String, Object?> view, {required bool reveal}) {
    board = view;
    deadlineMs = tournamentInt(view['idleDeadlineAtMs']);
    serverNowMs = tournamentInt(view['serverNowMs']);
    syncedAt = DateTime.now();
    final claim = _claim;
    if (claim != null) day = dayFromPayload(claim: claim, board: view);
    RankedBoardSnapshot? snapshot;
    final state = view['state'];
    if (state is Map) {
      try {
        snapshot = parseRankedBoardState(
          state,
          allowCelestial: TournamentCelestialConfig.enabled,
        );
        if (snapshot.celestial != null &&
            snapshot.celestial!.stateHash != view['stateHash']) {
          snapshot = null;
        }
      } catch (_) {}
    }
    if (state is Map &&
        (state['contract'] == kCelestialRankedRules || state['contract'] == kFinalCelestialRankedRules) &&
        snapshot == null) {
      _rankedEnvelope = null;
      _rankedPublicBoard = null;
      session.returnToMenu();
      noticeCode = 'BOARD_UNREADABLE';
      return;
    }
    _rankedEnvelope = snapshot?.dynamicFun;
    _rankedPublicBoard = snapshot?.celestial;
    _wireMoveSubmissionPath();
    _syncRankedCelestial();
    if (!reveal) return;
    if (snapshot == null) {
      noticeCode = 'BOARD_UNREADABLE';
      return;
    }
    session.showAuthoritative(snapshot.board, celestial: snapshot.celestial);
  }

  bool _accepted(
    UatHttpResult response,
    Set<int> ok, {
    bool degradedOnFailure = false,
  }) {
    if (ok.contains(response.status)) return true;
    if (response.status == 0) {
      _fail(
        response.isTimeout ? 'TIMEOUT' : 'OFFLINE',
        degradedOnFailure: degradedOnFailure,
      );
      return false;
    }
    if (response.status == 401) {
      _fail('UNAUTHENTICATED', degradedOnFailure: degradedOnFailure);
      return false;
    }
    _fail(response.error, degradedOnFailure: degradedOnFailure);
    return false;
  }

  void _fail(String code, {bool degradedOnFailure = false}) {
    busy = false;
    booting = false;
    moveInFlight = false;
    final soft = degradedOnFailure && localReady;
    if (soft) {
      errorCode = null;
      tournamentNoticeCode = code;
      tournamentSync = TournamentSyncState.degraded;
      if (route.place == TournamentPlace.recovery) {
        route = const TournamentRoute();
      }
      notifyListeners();
      return;
    }
    errorCode = code;
    tournamentNoticeCode = code;
    tournamentSync = TournamentSyncState.degraded;
    route = const TournamentRoute(place: TournamentPlace.recovery);
    notifyListeners();
  }

  /// Safe session-restore diagnostics: endpoint/status/operation/category only.
  void _diagSession({
    required String operation,
    required String endpoint,
    required int status,
    required UatFailureCategory category,
    required String step,
  }) {
    if (!InteractionPerf.enabled) return;
    // Never log bearer, session secret, Authorization, or binding material.
    debugPrint(
      'PZD_PERF tournament.session.$step operation=$operation '
      'endpoint=$endpoint status=$status category=${category.name}',
    );
  }

  void _logSession(
    String operation, {
    bool failure = false,
    String? errorCode,
    String? traceId,
    int? httpStatus,
  }) {
    final safeError = _logSafeCode(errorCode);
    final event = LogEvent(
      level: failure ? LogLevel.warning : LogLevel.info,
      code: failure ? LogCode.sessionRestoreFailed : LogCode.sessionRestored,
      operation: operation,
      errorCode: safeError,
      traceId: traceId,
      httpStatus: httpStatus,
    );
    debugSessionEvents?.add(event);
    unawaited(DiagnosticRuntime.logger.log(event));
  }

  bool _recoveryCurrent({
    required int generation,
    required int accountEpoch,
    required int attempt,
  }) =>
      !_disposed &&
      generation == _sessionRenewalGeneration &&
      accountEpoch == accountStateEpoch &&
      attempt == _recoveryAttempt;

  bool _isSessionUuid(String? value) {
    if (value == null) return false;
    return RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(value);
  }

  String? _logSafeCode(String? code) {
    if (code == null) return null;
    return RegExp(r'^[A-Z][A-Z0-9_]{0,63}$').hasMatch(code) ? code : null;
  }

  int? _finiteFutureExpiry(Object? value) {
    if (value is! num) return null;
    if (value is double && !value.isFinite) return null;
    final parsed = value.toInt();
    if (parsed <= _nowMs) return null;
    return parsed;
  }

  ({String playerId, String sessionId, int expiresAtMs, String secret})?
  _validatedSessionFields(
    Map<String, Object?> map, {
    required bool requireNewSecret,
    required String? boundSecret,
  }) {
    final playerId = map['playerId']?.toString() ?? '';
    final sessionId = map['sessionId']?.toString() ?? '';
    final expiry = _finiteFutureExpiry(map['expiresAtMs']);
    if (!_isSessionUuid(playerId) || !_isSessionUuid(sessionId)) return null;
    if (expiry == null) return null;
    final secret = requireNewSecret
        ? map['sessionSecret']?.toString()
        : boundSecret;
    if (secret == null || secret.isEmpty) return null;
    return (
      playerId: playerId,
      sessionId: sessionId,
      expiresAtMs: expiry,
      secret: secret,
    );
  }

  void _restoreSessionCredentials({
    required String? secret,
    required String? playerId,
    required String? sessionId,
    required int? expiresAtMs,
    required bool openedFresh,
    required bool sameDeviceRegistered,
    required String? deviceRegistrationDenial,
  }) {
    api.sessionSecret = secret;
    _verifiedSessionPlayerId = playerId;
    _verifiedSessionId = sessionId;
    _sessionExpiresAtMs = expiresAtMs;
    _openedFreshSession = openedFresh;
    _sameDeviceRegistered = sameDeviceRegistered;
    _deviceRegistrationDenial = deviceRegistrationDenial;
    _scheduleSessionRenewal();
  }

  bool _blocksAutomaticReplacement(_ReadableRecoveryFlight flight) =>
      !flight.revalidate && _activeWriterMustBePreserved;

  TournamentSessionAvailability _keptProbe(UatHttpResult probed) {
    if (probed.status == 0) {
      _logSession('tournament_session_recovery_failed', failure: true);
      return TournamentSessionAvailability(
        readiness: TournamentSessionReadiness.offline,
        failureCode: probed.isTimeout ? 'TIMEOUT' : 'OFFLINE',
        httpStatus: 0,
        timedOut: probed.isTimeout,
      );
    }
    final reported = _logSafeCode(probed.error);
    final code = reported != null && reported != 'REQUEST_FAILED'
        ? reported
        : switch (probed.status) {
            400 => 'MALFORMED_REQUEST',
            403 => 'FORBIDDEN',
            404 => 'NOT_FOUND',
            429 => 'RATE_LIMITED',
            >= 500 => 'TOURNAMENT_UNAVAILABLE',
            _ => 'UNAUTHENTICATED',
          };
    _logSession(
      'tournament_session_recovery_failed',
      failure: true,
      errorCode: code,
    );
    return TournamentSessionAvailability(
      readiness: TournamentSessionReadiness.rejected,
      failureCode: code,
      httpStatus: probed.status,
    );
  }

  /// One shared recovery for the current account epoch and session generation.
  Future<TournamentSessionAvailability> _recoverReadableSession({
    bool revalidate = false,
    bool replaceRejectedSecret = false,
    String? traceId,
  }) {
    final generation = _sessionRenewalGeneration;
    final accountEpoch = accountStateEpoch;
    final existing = _readableRecovery;
    if (existing != null &&
        existing.generation == generation &&
        existing.accountEpoch == accountEpoch) {
      // Only an explicit refresh sets revalidate. A joined protected read
      // cannot upgrade the flight, so it cannot publish under a writer fence.
      // The body rechecks allowPublish() immediately before commit.
      if (revalidate) existing.revalidate = true;
      if (replaceRejectedSecret) existing.replaceRejectedSecret = true;
      _logSession(
        'tournament_session_recovery_joined',
        traceId: existing.traceId,
      );
      // The joiner keeps its own trace on its protected GET. This second
      // event links that trace to the flight without claiming they are one id.
      if (traceId != null && traceId != existing.traceId) {
        _logSession('tournament_session_recovery_joined', traceId: traceId);
      }
      return existing.future;
    }
    final flight = _ReadableRecoveryFlight(
      generation: generation,
      accountEpoch: accountEpoch,
      attempt: ++_recoveryAttempt,
      revalidate: revalidate,
      replaceRejectedSecret: replaceRejectedSecret,
      traceId: traceId,
    );
    flight.future = _recoverReadableSessionBody(flight);
    _readableRecovery = flight;
    flight.future.whenComplete(() {
      if (identical(_readableRecovery, flight) &&
          flight.generation == _sessionRenewalGeneration &&
          flight.accountEpoch == accountStateEpoch) {
        _readableRecovery = null;
      }
    });
    return flight.future;
  }

  Future<TournamentSessionAvailability> _recoverReadableSessionBody(
    _ReadableRecoveryFlight flight,
  ) async {
    bool current() => _recoveryCurrent(
      generation: flight.generation,
      accountEpoch: flight.accountEpoch,
      attempt: flight.attempt,
    );
    bool allowPublish() =>
        current() && (flight.revalidate || !_activeWriterMustBePreserved);
    if (!current()) return TournamentSessionAvailability.stale;

    if (_blocksAutomaticReplacement(flight)) {
      if (_sessionReadableNow()) return TournamentSessionAvailability.ready;
      final renewed = await _renewActiveSession(allowReplacement: false);
      if (!current()) return TournamentSessionAvailability.stale;
      if (renewed || _sessionReadableNow()) {
        return TournamentSessionAvailability.ready;
      }
      if (_blocksAutomaticReplacement(flight)) {
        _logSession(
          'tournament_session_recovery_failed',
          failure: true,
          errorCode: 'WRITER_STILL_ACTIVE',
          traceId: flight.traceId,
        );
        return const TournamentSessionAvailability(
          readiness: TournamentSessionReadiness.rejected,
          failureCode: 'WRITER_STILL_ACTIVE',
          httpStatus: 409,
        );
      }
    }

    final binding =
        config.stagingSessionBinding ?? UatApi.authBinding(config.bearer);
    final origin = UatApi.apiOrigin(config.baseUrl);
    final expectedPlayer = _verifiedSessionPlayerId;
    _logSession('tournament_session_recovery_started', traceId: flight.traceId);
    if (!flight.replaceRejectedSecret &&
        !flight.revalidate &&
        _sessionReadableNow()) {
      return TournamentSessionAvailability.ready;
    }

    if (!flight.replaceRejectedSecret) {
      final saved =
          api.sessionSecret ??
          _readBoundSession(binding: binding, origin: origin);
      if (saved != null) {
        if (api.sessionSecret != saved) api.sessionSecret = saved;
        final probed = await api.get(
          '/v1/tournament/session',
          traceId: flight.traceId,
        );
        if (!current()) return TournamentSessionAvailability.stale;
        _diagSession(
          operation: 'GET',
          endpoint: '/v1/tournament/session',
          status: probed.status,
          category: probed.category,
          step: 'validate_bound',
        );
        if (_blocksAutomaticReplacement(flight)) {
          _logSession(
            'tournament_session_recovery_failed',
            failure: true,
            errorCode: 'WRITER_STILL_ACTIVE',
            traceId: flight.traceId,
          );
          return const TournamentSessionAvailability(
            readiness: TournamentSessionReadiness.rejected,
            failureCode: 'WRITER_STILL_ACTIVE',
            httpStatus: 409,
          );
        }
        if (probed.status == 200) {
          final validated = _validatedSessionFields(
            probed.map,
            requireNewSecret: false,
            boundSecret: saved,
          );
          final mismatch =
              validated != null &&
              expectedPlayer != null &&
              validated.playerId != expectedPlayer;
          if (validated == null || mismatch) {
            _logSession(
              'tournament_session_recovery_failed',
              failure: true,
              errorCode: mismatch ? 'PLAYER_MISMATCH' : 'MALFORMED_REQUEST',
              traceId: flight.traceId,
              httpStatus: probed.status,
            );
            return TournamentSessionAvailability(
              readiness: TournamentSessionReadiness.rejected,
              failureCode: mismatch ? 'PLAYER_MISMATCH' : 'MALFORMED_REQUEST',
              httpStatus: 400,
              observedHttpStatus: probed.status,
            );
          }
          final adopted = await _adoptVerifiedSession(
            map: probed.map,
            current: current,
            allowPublish: allowPublish,
            binding: binding,
            origin: origin,
            openedFresh: false,
            requireNewSecret: false,
            boundSecret: saved,
            expectedPlayer: expectedPlayer,
          );
          if (!adopted || !current()) {
            return TournamentSessionAvailability.stale;
          }
          InteractionPerf.mark('tournament.session.restore.hit');
          _logSession(
            'tournament_session_recovery_succeeded',
            traceId: flight.traceId,
          );
          return TournamentSessionAvailability.ready;
        }
        if (probed.status != 401) return _keptProbe(probed);
        InteractionPerf.mark('tournament.session.restore.rejected');
      } else {
        InteractionPerf.mark('tournament.session.restore.unbound');
      }
    }

    if (!current()) return TournamentSessionAvailability.stale;
    if (_blocksAutomaticReplacement(flight)) {
      _logSession(
        'tournament_session_recovery_failed',
        failure: true,
        errorCode: 'WRITER_STILL_ACTIVE',
        traceId: flight.traceId,
      );
      return const TournamentSessionAvailability(
        readiness: TournamentSessionReadiness.rejected,
        failureCode: 'WRITER_STILL_ACTIVE',
        httpStatus: 409,
      );
    }
    if (flight.revalidate) {
      final beforeLoad = debugBeforeHomeSnapshotLoad;
      if (beforeLoad != null) await beforeLoad();
      if (!current() || _blocksAutomaticReplacement(flight)) {
        return !current()
            ? TournamentSessionAvailability.stale
            : const TournamentSessionAvailability(
                readiness: TournamentSessionReadiness.rejected,
                failureCode: 'WRITER_STILL_ACTIVE',
                httpStatus: 409,
              );
      }
    }
    final retainedSecret = api.sessionSecret;
    final retainedExpiry = _sessionExpiresAtMs;
    api.sessionSecret = null;
    _sessionExpiresAtMs = _nowMs - 1;
    final opened = flight.traceId == null
        ? await api.post('/v1/tournament/session')
        : await api.postTraced(
            '/v1/tournament/session',
            null,
            traceId: flight.traceId!,
          );
    if (current() && api.sessionSecret == null) {
      api.sessionSecret = retainedSecret;
      _sessionExpiresAtMs = retainedExpiry;
    }
    if (!current() || _blocksAutomaticReplacement(flight)) {
      if (_blocksAutomaticReplacement(flight)) {
        _logSession(
          'tournament_session_recovery_failed',
          failure: true,
          errorCode: 'WRITER_STILL_ACTIVE',
          traceId: flight.traceId,
        );
        return const TournamentSessionAvailability(
          readiness: TournamentSessionReadiness.rejected,
          failureCode: 'WRITER_STILL_ACTIVE',
          httpStatus: 409,
        );
      }
      return TournamentSessionAvailability.stale;
    }
    _diagSession(
      operation: 'POST',
      endpoint: '/v1/tournament/session',
      status: opened.status,
      category: opened.category,
      step: 'open',
    );
    if (opened.status != 201) {
      if (opened.status == 401) {
        if (!current()) return TournamentSessionAvailability.stale;
        api.sessionSecret = null;
        _sessionExpiresAtMs = _nowMs - 1;
        await identity.clearAuthenticatedPlayer();
        if (!current()) return TournamentSessionAvailability.stale;
        _logSession(
          'tournament_session_recovery_failed',
          failure: true,
          errorCode: 'UNAUTHENTICATED',
          traceId: flight.traceId,
        );
        return const TournamentSessionAvailability(
          readiness: TournamentSessionReadiness.rejected,
          accountRejected: true,
        );
      }
      if (opened.status == 0) {
        _logSession(
          'tournament_session_recovery_failed',
          failure: true,
          traceId: flight.traceId,
        );
        return TournamentSessionAvailability(
          readiness: TournamentSessionReadiness.offline,
          failureCode: opened.isTimeout ? 'TIMEOUT' : 'OFFLINE',
          httpStatus: 0,
          timedOut: opened.isTimeout,
        );
      }
      return _keptProbe(opened);
    }
    final validated = _validatedSessionFields(
      opened.map,
      requireNewSecret: true,
      boundSecret: null,
    );
    final mismatch =
        validated != null &&
        expectedPlayer != null &&
        validated.playerId != expectedPlayer;
    if (validated == null || mismatch) {
      _logSession(
        'tournament_session_recovery_failed',
        failure: true,
        errorCode: mismatch ? 'PLAYER_MISMATCH' : 'MALFORMED_REQUEST',
        traceId: flight.traceId,
        httpStatus: opened.status,
      );
      return TournamentSessionAvailability(
        readiness: TournamentSessionReadiness.rejected,
        failureCode: mismatch ? 'PLAYER_MISMATCH' : 'MALFORMED_REQUEST',
        httpStatus: 400,
        observedHttpStatus: opened.status,
      );
    }
    final adopted = await _adoptVerifiedSession(
      map: opened.map,
      current: current,
      allowPublish: allowPublish,
      binding: binding,
      origin: origin,
      openedFresh: true,
      requireNewSecret: true,
      boundSecret: null,
      expectedPlayer: expectedPlayer,
    );
    if (!adopted || !current()) return TournamentSessionAvailability.stale;
    InteractionPerf.mark('tournament.session.restore.opened');
    _logSession(
      'tournament_session_recovery_succeeded',
      traceId: flight.traceId,
    );
    return TournamentSessionAvailability.ready;
  }

  Future<bool> _adoptVerifiedSession({
    required Map<String, Object?> map,
    required bool Function() current,
    required bool Function() allowPublish,
    required String binding,
    required String origin,
    required bool openedFresh,
    required bool requireNewSecret,
    required String? boundSecret,
    required String? expectedPlayer,
  }) async {
    if (!current() || !allowPublish()) return false;
    final validated = _validatedSessionFields(
      map,
      requireNewSecret: requireNewSecret,
      boundSecret: boundSecret,
    );
    if (validated == null) return false;
    if (expectedPlayer != null && validated.playerId != expectedPlayer) {
      return false;
    }
    final previousSecret = api.sessionSecret;
    final previousPlayer = _verifiedSessionPlayerId;
    final previousSession = _verifiedSessionId;
    final previousExpiry = _sessionExpiresAtMs;
    final previousFresh = _openedFreshSession;
    final previousRegistered = _sameDeviceRegistered;
    final previousDenial = _deviceRegistrationDenial;
    // Registration needs the candidate secret on its own request. Shared
    // credentials stay unchanged until this operation still owns publication.
    final registration = await _deviceRecovery.registerDetailed(
      api: api,
      playerId: validated.playerId,
      sessionId: validated.sessionId,
      origin: origin,
      sessionSecret: validated.secret,
    );
    if (!current()) return false;
    if (!_credentialsMatch(
      secret: previousSecret,
      playerId: previousPlayer,
      sessionId: previousSession,
      expiresAtMs: previousExpiry,
    )) {
      return false;
    }
    if (!allowPublish()) return false;
    api.sessionSecret = validated.secret;
    _verifiedSessionPlayerId = validated.playerId;
    _verifiedSessionId = validated.sessionId;
    _sessionExpiresAtMs = validated.expiresAtMs;
    _openedFreshSession = openedFresh;
    _sameDeviceRegistered = registration.succeeded;
    _deviceRegistrationDenial = registration.succeeded
        ? null
        : UatApi.diagnosticErrorCode(registration.errorCode);
    _scheduleSessionRenewal();
    _diagRecovery(
      operation: registration.succeeded
          ? 'device_registration'
          : 'device_registration_denied',
      errorCode: _deviceRegistrationDenial,
    );
    final bound = await _bindPlayerId(validated.playerId);
    if (!current()) return false;
    final stillOurs = _credentialsMatch(
      secret: validated.secret,
      playerId: validated.playerId,
      sessionId: validated.sessionId,
      expiresAtMs: validated.expiresAtMs,
    );
    if (!stillOurs) return false;
    if (!allowPublish() || !bound) {
      _restoreSessionCredentials(
        secret: previousSecret,
        playerId: previousPlayer,
        sessionId: previousSession,
        expiresAtMs: previousExpiry,
        openedFresh: previousFresh,
        sameDeviceRegistered: previousRegistered,
        deviceRegistrationDenial: previousDenial,
      );
      return false;
    }
    if (requireNewSecret) {
      _persistBoundSession(
        secret: validated.secret,
        binding: binding,
        origin: origin,
      );
    }
    return current();
  }

  bool _credentialsMatch({
    required String? secret,
    required String? playerId,
    required String? sessionId,
    required int? expiresAtMs,
  }) =>
      api.sessionSecret == secret &&
      _verifiedSessionPlayerId == playerId &&
      _verifiedSessionId == sessionId &&
      _sessionExpiresAtMs == expiresAtMs;

  Future<UatHttpResult> _tournamentRead(
    String path, {
    bool? preserveWriter,
    String? traceId,
  }) async {
    final logicalTrace = traceId ?? UatApi.newCorrelationId();
    final generation = _sessionRenewalGeneration;
    final accountEpoch = accountStateEpoch;
    bool ownsRequest() =>
        !_disposed &&
        generation == _sessionRenewalGeneration &&
        accountEpoch == accountStateEpoch;
    if (policyForTournamentRequest('GET', path) !=
        TournamentRequestPolicy.tournamentRead) {
      return api.get(path, traceId: logicalTrace);
    }
    final preserve = preserveWriter ?? _activeWriterMustBePreserved;
    if (preserve) {
      if (!_sessionReadableNow()) {
        await _renewActiveSession(allowReplacement: false);
      }
      if (!ownsRequest()) {
        return const UatHttpResult(401, {
          'error': 'UNAUTHENTICATED',
        }, category: UatFailureCategory.unauthenticated);
      }
      return api.get(path, traceId: logicalTrace);
    }
    var recovered = false;
    final secret = api.sessionSecret;
    final expiredSecret =
        secret != null && secret.isNotEmpty && !_sessionReadableNow();
    final flight = _readableRecovery;
    final joinRecovery =
        expiredSecret ||
        (flight != null &&
            flight.generation == generation &&
            flight.accountEpoch == accountEpoch);
    if (joinRecovery) {
      final availability = await _recoverReadableSession(traceId: logicalTrace);
      recovered = true;
      if (!ownsRequest()) {
        return const UatHttpResult(401, {
          'error': 'UNAUTHENTICATED',
        }, category: UatFailureCategory.unauthenticated);
      }
      if (!availability.usable) return _availabilityHttp(availability);
    }
    if (!ownsRequest()) {
      return const UatHttpResult(401, {
        'error': 'UNAUTHENTICATED',
      }, category: UatFailureCategory.unauthenticated);
    }
    final secretUsed = api.sessionSecret;
    final response = await api.get(path, traceId: logicalTrace);
    if (!ownsRequest()) {
      return const UatHttpResult(401, {
        'error': 'UNAUTHENTICATED',
      }, category: UatFailureCategory.unauthenticated);
    }
    if (response.status != 401 || recovered) return response;
    _logSession('protected_read_retry_started', traceId: logicalTrace);
    if (api.sessionSecret != null &&
        api.sessionSecret != secretUsed &&
        _sessionReadableNow()) {
      final retried = await api.get(path, traceId: logicalTrace);
      if (!ownsRequest()) {
        return const UatHttpResult(401, {
          'error': 'UNAUTHENTICATED',
        }, category: UatFailureCategory.unauthenticated);
      }
      _logSession(
        retried.status == 200
            ? 'protected_read_retry_succeeded'
            : 'protected_read_retry_failed',
        failure: retried.status != 200,
        errorCode: retried.status == 200 ? null : 'UNAUTHENTICATED',
        traceId: logicalTrace,
      );
      return retried;
    }
    final availability = await _recoverReadableSession(
      replaceRejectedSecret: true,
      traceId: logicalTrace,
    );
    if (!ownsRequest() || !availability.usable) {
      _logSession(
        'protected_read_retry_failed',
        failure: true,
        errorCode: 'UNAUTHENTICATED',
        traceId: logicalTrace,
      );
      return ownsRequest()
          ? response
          : const UatHttpResult(401, {
              'error': 'UNAUTHENTICATED',
            }, category: UatFailureCategory.unauthenticated);
    }
    final retried = await api.get(path, traceId: logicalTrace);
    if (!ownsRequest()) {
      return const UatHttpResult(401, {
        'error': 'UNAUTHENTICATED',
      }, category: UatFailureCategory.unauthenticated);
    }
    _logSession(
      retried.status == 200
          ? 'protected_read_retry_succeeded'
          : 'protected_read_retry_failed',
      failure: retried.status != 200,
      errorCode: retried.status == 200 ? null : 'UNAUTHENTICATED',
      traceId: logicalTrace,
    );
    return retried;
  }

  UatHttpResult _availabilityHttp(TournamentSessionAvailability availability) {
    if (availability.readiness == TournamentSessionReadiness.offline ||
        availability.httpStatus == 0) {
      return UatHttpResult(
        0,
        {'error': availability.timedOut ? 'TIMEOUT' : 'OFFLINE'},
        category: availability.timedOut
            ? UatFailureCategory.responseTimeout
            : UatFailureCategory.offline,
      );
    }
    final code = availability.failureCode.isEmpty
        ? 'UNAUTHENTICATED'
        : availability.failureCode;
    var status = availability.httpStatus;
    // A rejected recovery must not be readable as a successful protected GET.
    if (status >= 200 && status < 300) status = 400;
    if (status == 0) status = 401;
    return UatHttpResult(
      status,
      {'error': code},
      category: status == 401
          ? UatFailureCategory.unauthenticated
          : status >= 500
          ? UatFailureCategory.server
          : UatFailureCategory.client,
    );
  }

  /// Returns true only when a usable session secret is ready for ranked calls.
  ///
  /// Session rejection does not clear the verified practice binding. Only a
  /// rejected account token (POST session HTTP 401) does.
  Future<bool> _restoreSession({bool degradedOnFailure = false}) async {
    final tournamentEpoch = _tournamentEpoch;
    final accountEpoch = accountStateEpoch;
    bool stillOwns() => _ownsAccountPresentation(
      tournamentEpoch: tournamentEpoch,
      accountEpoch: accountEpoch,
    );
    final origin = UatApi.apiOrigin(config.baseUrl);
    InteractionPerf.mark('tournament.session.restore.start');
    if (InteractionPerf.enabled) {
      debugPrint('PZD_PERF tournament.api.origin=$origin');
    }
    final availability = await _recoverReadableSession(revalidate: true);
    if (!stillOwns()) return false;
    if (availability.accountRejected) {
      await _hydrateHomeSnapshot();
      if (!stillOwns()) return false;
    }
    if (!availability.usable) {
      if (availability.readiness == TournamentSessionReadiness.stale) {
        return false;
      }
      _fail(availability.failureCode, degradedOnFailure: degradedOnFailure);
      return false;
    }
    await _hydrateHomeSnapshot();
    return stillOwns() &&
        api.sessionSecret != null &&
        api.sessionSecret!.isNotEmpty;
  }

  /// Returns a secret only when the vault proves same auth + API origin.
  ///
  /// Secrets are keyed by [authBinding] so Player A → B → A on one device
  /// restores each player's writer session instead of POSTing a new device
  /// binding that would hit WRITER_NOT_AUTHORIZED on an existing claim.
  String? _readBoundSession({required String binding, required String origin}) {
    final vault = _loadSessionVault();
    final entry = vault[binding];
    if (entry == null) return null;
    if (entry.origin != origin) return null;
    if (entry.secret.isEmpty) return null;
    return entry.secret;
  }

  void _persistBoundSession({
    required String? secret,
    required String binding,
    required String origin,
  }) {
    if (secret == null || secret.isEmpty) return;
    final vault = _loadSessionVault();
    vault[binding] = (secret: secret, origin: origin);
    _writeSessionVault(vault);
  }

  Map<String, ({String secret, String origin})> _loadSessionVault() {
    final out = <String, ({String secret, String origin})>{};
    if (!_stateFile.existsSync()) return out;
    try {
      final saved = jsonDecode(_stateFile.readAsStringSync());
      if (saved is! Map) return out;
      final sessions = saved['sessions'];
      if (sessions is Map) {
        for (final entry in sessions.entries) {
          final key = entry.key.toString();
          final value = entry.value;
          if (value is! Map) continue;
          final secret = value['secret']?.toString();
          final origin = value['apiOrigin']?.toString();
          if (secret == null ||
              secret.isEmpty ||
              origin == null ||
              origin.isEmpty) {
            continue;
          }
          out[key] = (secret: secret, origin: origin);
        }
      }
      // Migrate legacy single-binding files without wiping other identities.
      final legacySecret = saved['secret']?.toString();
      final legacyBinding = saved['authBinding']?.toString();
      final legacyOrigin = saved['apiOrigin']?.toString();
      if (legacySecret != null &&
          legacySecret.isNotEmpty &&
          legacyBinding != null &&
          legacyBinding.isNotEmpty &&
          legacyOrigin != null &&
          legacyOrigin.isNotEmpty &&
          !out.containsKey(legacyBinding)) {
        out[legacyBinding] = (secret: legacySecret, origin: legacyOrigin);
      }
    } catch (_) {
      return out;
    }
    return out;
  }

  void _writeSessionVault(Map<String, ({String secret, String origin})> vault) {
    _stateFile.parent.createSync(recursive: true);
    final sessions = <String, Object?>{
      for (final entry in vault.entries)
        entry.key: {
          'secret': entry.value.secret,
          'apiOrigin': entry.value.origin,
        },
    };
    final tmp = File('${_stateFile.path}.tmp');
    tmp.writeAsStringSync(
      jsonEncode({'version': 2, 'sessions': sessions}),
      flush: true,
    );
    // Preserve the last valid vault until its replacement is durable.
    tmp.renameSync(_stateFile.path);
  }

  Future<void> _hydrateHomeSnapshot() async {
    final scope = identity.activeScope;
    final scopeKey = scope.storageKey;
    final tournamentEpoch = _tournamentEpoch;
    final accountEpoch = accountStateEpoch;
    final beforeLoad = debugBeforeHomeSnapshotLoad;
    if (beforeLoad != null) await beforeLoad();
    final snap = await _homeSnapshots.load(scope);
    // Scope equality alone is insufficient for A → Guest → A; fence generation.
    if (!_ownsAccountPresentation(
      tournamentEpoch: tournamentEpoch,
      accountEpoch: accountEpoch,
      scopeKey: scopeKey,
    )) {
      return;
    }
    homeSnapshot = snap;
    if (snap == null) {
      homeSnapshotStale = false;
      return;
    }
    // Never apply another identity's cache.
    if (snap.scopeKey != identity.activeScope.storageKey) {
      homeSnapshot = null;
      homeSnapshotStale = false;
      return;
    }
    if (day == null) {
      day = snap.toDay();
      seriesId = snap.seriesId;
      if (RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(snap.originalUtcDate)) {
        activeManifestUtcDate = snap.originalUtcDate;
      }
      if (snap.verifiedAll != null || snap.onTimeAwarded != null) {
        results = {
          if (snap.verifiedAll != null) 'all': snap.verifiedAll,
          if (snap.onTimeAwarded != null) 'onTimeAwarded': snap.onTimeAwarded,
        };
      }
      // Cached summaries are never live clocks.
      deadlineMs = null;
      serverNowMs = null;
      homeSnapshotStale = true;
    }
  }

  Future<void> _persistHomeSnapshot() async {
    final current = day;
    if (current == null) return;
    final tournamentEpoch = _tournamentEpoch;
    final accountEpoch = accountStateEpoch;
    final scope = identity.activeScope;
    final manifestDate =
        activeManifestUtcDate ??
        _claim?['originalUtcDate']?.toString() ??
        homeSnapshot?.originalUtcDate;
    if (manifestDate == null ||
        !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(manifestDate)) {
      return;
    }
    final snap = TournamentHomeSnapshot.fromLive(
      scope: scope,
      day: current,
      originalUtcDate: manifestDate,
      capturedAtMs: DateTime.now().toUtc().millisecondsSinceEpoch,
      results: results,
    );
    if (snap == null) return;
    if (!_ownsAccountPresentation(
      tournamentEpoch: tournamentEpoch,
      accountEpoch: accountEpoch,
      scopeKey: scope.storageKey,
    )) {
      return;
    }
    final previous = homeSnapshot;
    if (previous != null &&
        previous.scopeKey == snap.scopeKey &&
        previous.capturedAtMs > snap.capturedAtMs) {
      return;
    }
    homeSnapshot = snap;
    await _homeSnapshots.save(snap);
  }

  Future<bool> _bindPlayerId(String? playerId) async {
    final epoch = accountStateEpoch;
    final generation = _sessionRenewalGeneration;
    final hook = debugBeforeIdentityBind;
    if (hook != null) await hook();
    if (_disposed ||
        epoch != accountStateEpoch ||
        generation != _sessionRenewalGeneration) {
      return false;
    }
    if (playerId == null || playerId.isEmpty) {
      await identity.clearAuthenticatedPlayer();
      return false;
    }
    final bound = await identity.bindAuthenticatedPlayer(playerId);
    if (_disposed ||
        epoch != accountStateEpoch ||
        generation != _sessionRenewalGeneration) {
      return false;
    }
    if (!bound) {
      await identity.clearAuthenticatedPlayer();
      return false;
    }
    return true;
  }

  /// Clears authenticated practice binding after logout / identity switch.
  Future<void> clearAuthenticatedPracticeScope() {
    _cancelPendingResolutionNav();
    return identity.clearAuthenticatedPlayer();
  }

  String _today() => DateTime.now().toUtc().toIso8601String().substring(0, 10);
}

/// In-flight readable recovery. Explicit refresh may upgrade [revalidate]
/// while the body is awaiting the network.
final class _ReadableRecoveryFlight {
  _ReadableRecoveryFlight({
    required this.generation,
    required this.accountEpoch,
    required this.attempt,
    required this.revalidate,
    required this.replaceRejectedSecret,
    required this.traceId,
  });

  final int generation;
  final int accountEpoch;
  final int attempt;
  bool revalidate;
  bool replaceRejectedSecret;
  final String? traceId;
  late final Future<TournamentSessionAvailability> future;
}

enum _AdvanceConflictResolution { completed, retryNewKey, stop }
