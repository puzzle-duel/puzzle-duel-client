/// How an HTTP call authenticates. Bootstrap and diagnostics must not enter
/// tournament-session recovery, or a 401 would recurse.
enum TournamentRequestPolicy {
  /// No account token and no tournament session.
  public,

  /// Bearer access token only. Calendar, badges, personal records.
  accountAuthenticated,

  /// Bearer plus a live tournament session. Idempotent reads only.
  tournamentRead,

  /// Mutations that also require writer ownership. Never auto-retried.
  tournamentWriter,

  /// Access-token refresh and tournament session open/validate/renew.
  sessionBootstrap,

  /// Manual Log Gönder. Account-scoped; must not trigger session recovery.
  diagnostic,
}

/// Outcome of one shared tournament-session recovery attempt.
enum TournamentSessionReadiness { ready, offline, rejected, stale }

/// Credential availability for a protected read. No secrets are stored here.
final class TournamentSessionAvailability {
  const TournamentSessionAvailability({
    required this.readiness,
    this.failureCode = 'UNAUTHENTICATED',
    this.httpStatus = 401,
    this.timedOut = false,
    this.accountRejected = false,
    this.observedHttpStatus,
  });

  final TournamentSessionReadiness readiness;
  final String failureCode;
  final int httpStatus;
  final bool timedOut;

  /// POST /v1/tournament/session rejected the account token itself.
  final bool accountRejected;

  /// Bootstrap status that produced this outcome. A 200 or 201 here is the
  /// session response, not a successful protected read. [httpStatus] is the
  /// status surfaced to that read and is never a success code when [usable]
  /// is false.
  final int? observedHttpStatus;

  bool get usable => readiness == TournamentSessionReadiness.ready;

  static const ready = TournamentSessionAvailability(
    readiness: TournamentSessionReadiness.ready,
    failureCode: '',
    httpStatus: 200,
  );

  static const stale = TournamentSessionAvailability(
    readiness: TournamentSessionReadiness.stale,
  );
}

String tournamentPathname(String path) => path.split('?').first;

/// Account-scoped routes. Mirrors backend `isAccountScopedReadPath`.
bool isAccountAuthenticatedPath(String path) {
  final pathname = tournamentPathname(path);
  return pathname == '/v1/tournament/me/badges' ||
      pathname == '/v1/profile/me/badges' ||
      pathname == '/v1/profile/me/personal-records' ||
      pathname == '/v1/profile/me/personal-records/practice/sync' ||
      pathname == '/v1/profile/me/badges/practice/sync' ||
      pathname == '/v1/profile/me/public-settings' ||
      pathname == '/v1/profile/me/avatar' ||
      pathname == '/v1/profile/me/blocks' ||
      pathname == '/v1/profile/me/public-data' ||
      pathname == '/v1/profile/support' ||
      pathname == '/v1/moderation/reports' ||
      pathname == '/v1/moderation/avatars' ||
      _moderationResolvePath.hasMatch(pathname) ||
      _avatarReviewPath.hasMatch(pathname) ||
      _publicPlayerPath.hasMatch(pathname) ||
      pathname == '/v1/tournament/calendar' ||
      pathname == '/v1/tournament/league/standings' ||
      pathname == '/v1/tournament/league/today' ||
      pathname == '/v1/tournament/league/summit';
}

final _publicPlayerPath = RegExp(
  r'^/v1/players/[0-9a-fA-F-]{36}/(?:profile|reports|block|avatar)$',
);

final _moderationResolvePath = RegExp(
  r'^/v1/moderation/reports/[0-9a-fA-F-]{36}/resolve$',
);

final _avatarReviewPath = RegExp(
  r'^/v1/moderation/avatars/[0-9a-fA-F-]{36}(?:/resolve)?$',
);

bool isDiagnosticReportPath(String path) =>
    tournamentPathname(path) == '/v1/diagnostics/reports';

bool isSessionBootstrapPath(String path) {
  final pathname = tournamentPathname(path);
  return pathname == '/v1/tournament/session' ||
      pathname == '/v1/auth/refresh' ||
      pathname == '/v1/auth/guest' ||
      pathname.startsWith('/v1/auth/providers/');
}

/// Idempotent reads that require `x-pzd-session-secret` on the server.
bool isTournamentSessionReadPath(String path) {
  final pathname = tournamentPathname(path);
  if (pathname == '/v1/tournament/leaderboards/weeks' ||
      pathname == '/v1/tournament/leaderboards/daily' ||
      pathname == '/v1/tournament/leaderboards/weekly') {
    return true;
  }
  return RegExp(r'^/v1/tournament/series/[0-9a-fA-F-]{36}/(?:board|results)$')
      .hasMatch(pathname);
}

TournamentRequestPolicy policyForTournamentRequest(String method, String path) {
  if (isDiagnosticReportPath(path)) return TournamentRequestPolicy.diagnostic;
  if (isSessionBootstrapPath(path)) {
    return TournamentRequestPolicy.sessionBootstrap;
  }
  if (isAccountAuthenticatedPath(path)) {
    return TournamentRequestPolicy.accountAuthenticated;
  }
  if (method.toUpperCase() == 'GET' && isTournamentSessionReadPath(path)) {
    return TournamentRequestPolicy.tournamentRead;
  }
  final pathname = tournamentPathname(path);
  if (pathname.startsWith('/v1/tournament/')) {
    return TournamentRequestPolicy.tournamentWriter;
  }
  if (pathname.startsWith('/v1/auth/')) {
    return TournamentRequestPolicy.sessionBootstrap;
  }
  return TournamentRequestPolicy.public;
}

/// Call-site policy for tournament GETs. Board reads taken while a writer
/// fence is held use [TournamentRequestPolicy.tournamentRead] with writer
/// preservation: they may PATCH-renew, and they do not POST a replacement or
/// replay a command. Calendar stays account-authenticated. Session
/// GET/POST/PATCH and `/v1/diagnostics/reports` never enter read recovery.
///
/// `GET /v1/tournament/session` is recoverable only on HTTP 401. HTTP 403,
/// 404, 429 and 5xx keep the persisted secret. 404 is not session expiry:
/// the session route exists, and an unknown session is 401.
