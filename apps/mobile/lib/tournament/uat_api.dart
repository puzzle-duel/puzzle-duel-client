import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:puzzle_duel_mobile/diagnostics/diagnostic_runtime.dart';
import 'package:puzzle_duel_mobile/diagnostics/puzzle_duel_logger.dart';
import 'package:puzzle_duel_mobile/tournament/ranked_rules.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_request_policy.dart';

/// Authenticated Tournament UAT client. It never sends a score or a seal.
class UatApi {
  UatApi({
    required this.baseUrl,
    required String bearer,
    this.sessionSecret,
    this.accessTokenProvider,
    HttpClient Function()? httpClientFactory,
  }) : bearer = normalizeBearer(bearer),
       _httpClientFactory = httpClientFactory ?? HttpClient.new;

  /// Origin only (scheme/host/port). Never includes credentials.
  final String baseUrl;
  String bearer;
  String? sessionSecret;

  /// Optional staging token provider; UAT fixed-bearer mode remains unchanged.
  final Future<String> Function()? accessTokenProvider;
  final HttpClient Function() _httpClientFactory;
  HttpClient? _reusableClient;

  /// Keep HTTPS/TLS connections alive across requests. Creating and
  /// force-closing HttpClient on EVERY move added repeated connect/handshake
  /// latency. HttpClient itself manages an idle connection pool.
  HttpClient get _connectionClient =>
      _reusableClient ??= (_httpClientFactory()
        ..connectionTimeout = _connectTimeout);

  /// Optional explicit app teardown; a later request may reopen the pool.
  void close() {
    _reusableClient?.close(force: true);
    _reusableClient = null;
  }

  /// Ensures `Authorization` is `Bearer <token>` without double-prefixing.
  static String normalizeBearer(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return trimmed;
    if (trimmed.length >= 7 &&
        trimmed.substring(0, 7).toLowerCase() == 'bearer ') {
      return 'Bearer ${trimmed.substring(7).trim()}';
    }
    return 'Bearer $trimmed';
  }

  /// Non-secret fingerprint so persisted sessions bind to the current auth
  /// material without storing the bearer.
  static String authBinding(String bearer) {
    final normalized = normalizeBearer(bearer);
    var hash = 2166136261;
    for (final unit in utf8.encode(normalized)) {
      hash ^= unit;
      hash = (hash * 16777619) & 0xffffffff;
    }
    return hash.toRadixString(16).padLeft(8, '0');
  }

  /// Scheme://host:port with no path, query, or credentials.
  static String apiOrigin(String baseUrl) {
    final trimmed = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse(trimmed);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) return trimmed;
    final port = uri.hasPort
        ? uri.port
        : (uri.scheme == 'https'
              ? 443
              : uri.scheme == 'http'
              ? 80
              : uri.port);
    final showPort =
        !(uri.scheme == 'http' && port == 80) &&
        !(uri.scheme == 'https' && port == 443);
    return showPort
        ? '${uri.scheme}://${uri.host}:$port'
        : '${uri.scheme}://${uri.host}';
  }

  /// Explicit staging-only diagnostic report submission. Never automatic.
  /// The server validates the fixed event schema and returns a reportId.
  Future<UatHttpResult> sendDiagnosticReport() async {
    if (!DiagnosticRuntime.policy.manualReportEnabled) {
      return const UatHttpResult(403, {
        'error': 'DIAGNOSTICS_DISABLED',
      }, category: UatFailureCategory.client);
    }
    final events = diagnosticReportEvents(await DiagnosticRuntime.snapshot());
    return post('/v1/diagnostics/reports', {'events': events});
  }

  /// Project local breadcrumbs onto the deployed staging report contract.
  /// Local/Crashlytics events retain their original metadata.
  static List<Map<String, Object>> diagnosticReportEvents(
    Iterable<LogEvent> snapshot,
  ) {
    final events = snapshot
        .where(
          (event) =>
              event.code != LogCode.httpStarted &&
              event.code != LogCode.screenOpened,
        )
        .toList();
    final selected = events.length <= 64
        ? events
        : events.skip(events.length - 64);
    final correlationId = RegExp(r'^[a-f0-9]{32}$');
    final sqlState = RegExp(r'^AUTH_SQLSTATE_\d{5}$');
    return selected.map((event) {
      final json = event.toJson();
      // Keep deployed server event-code allowlist unchanged. Advertising
      // breadcrumbs retain operation and severity; only local code differs.
      if (event.code == LogCode.adLifecycle) {
        json['code'] = LogCode.diagnosticFailure.name;
      }
      final error = event.errorCode;
      if (error != null &&
          !_reportErrorCodes.contains(error) &&
          !sqlState.hasMatch(error)) {
        json.remove('errorCode');
      }
      for (final key in ['requestId', 'traceId']) {
        final value = json[key];
        if (value is String && !correlationId.hasMatch(value)) {
          json.remove(key);
        }
      }
      return json;
    }).toList();
  }

  // Mirrors backend src/diagnostics/http-correlation.mts SAFE_ERROR_CODES.
  // Never expand server validation to accept arbitrary local values.
  static const _reportErrorCodes = {
    'UNAUTHENTICATED',
    'NOT_FOUND',
    'MALFORMED_REQUEST',
    'RATE_LIMITED',
    'AUTH_UNAVAILABLE',
    'TOURNAMENT_UNAVAILABLE',
    'STALE_WRITER',
    'WRITER_NOT_AUTHORIZED',
    'WRITER_STILL_ACTIVE',
    'SERIES_NOT_OWNED',
    'SERIES_STATE_INCONSISTENT',
    'SERIES_STATE_CORRUPT',
    'SERIES_TERMINAL',
    'RECOVERY_NOT_ELIGIBLE',
    'RECOVERY_PROOF_INVALID',
    'PLAYER_MISMATCH',
    'IDLE_EXPIRED',
    'HARD_CUTOFF_EXPIRED',
    'SNAPSHOT_CHANGED',
    'INVALID_REFRESH',
    'REFRESH_REPLAY',
    'REFRESH_EXPIRED',
    'TOKEN_FORMAT_INVALID',
    'TOKEN_NOT_FOUND',
    'FAMILY_REVOKED',
    'FAMILY_MISSING',
    'GUEST_LOGOUT_REVOKED',
    'RANKED_AUTH_REQUIRED',
    'ACCOUNT_CONFLICT',
    'GUEST_PROOF_REQUIRED',
    'INVALID_PROVIDER_ASSERTION',
    'INVALID_PROVIDER_CHALLENGE',
    'PROVIDER_CONFIG_MISSING',
    'AUTH_CHALLENGE_ISSUED',
    'AUTH_LOGIN_SUCCESS',
    'AUTH_LINK_SUCCESS',
    'PROVIDER_KEYS_UNAVAILABLE',
    'ACCOUNT_SWITCH_CONFIRMATION_REQUIRED',
    'INVALID_CONTINUATION',
    'AUTH_CONTINUE_SUCCESS',
    'AUTH_CONTINUE_CONFIRMED',
    'RECOVERY_NOT_LINKED',
    'RECOVERY_OPERATION_INCOMPLETE',
    'SCHEMA_NOT_READY',
    'NICKNAME_INVALID',
    'NICKNAME_TAKEN',
    'NICKNAME_RESERVED',
    'NICKNAME_COOLDOWN',
    'REVISION_CONFLICT',
    'SHOWCASE_INVALID',
    'AVATAR_INVALID',
    'AVATAR_TOO_LARGE',
    'AVATAR_STORAGE_UNCONFIGURED',
    'AVATAR_RATE_LIMITED',
    'TERMS_REQUIRED',
    'ALREADY_REPORTED',
    'AVATAR_UGC_DISABLED',
    'MODERATION_FORBIDDEN',
    'SUPPORT_UNCONFIGURED',
    'AVATAR_RETIRED',
    'CLIENT_UPGRADE_REQUIRED',
    'VERIFICATION_QUEUE_BUSY',
    'WOMBO_QUEUE_BUSY',
    'PRACTICE_RECORD_REJECTED',
    'ADVANCE_NOT_ELIGIBLE',
    'IDEMPOTENCY_PAYLOAD_CONFLICT',
    'NO_NEXT_ORDINAL',
    'LEAGUE_DISABLED',
    'LEAGUE_SEASON_MISSING',
    'PROJECTION_TAMPERED',
    'WEEK_NOT_FINAL',
    'LOTTERY_COMMITMENT_MISMATCH',
  };

  Future<UatHttpResult> get(String path, {String? traceId}) =>
      _send('GET', path, null, traceId: traceId);

  /// 32-hex correlation id safe for logs and the report schema.
  static String newCorrelationId() => _newDiagnosticId();

  /// Traced variant without changing the existing mockable GET contract.
  Future<UatHttpResult> getTraced(String path, {required String traceId}) =>
      _send('GET', path, null, traceId: traceId);

  Future<UatHttpResult> patch(String path) => _send('PATCH', path, null);

  Future<UatHttpResult> patchJson(String path, Object body) =>
      _send('PATCH', path, body);

  Future<UatHttpResult> put(String path, [Object? body]) =>
      _send('PUT', path, body);

  Future<UatHttpResult> putBytes(String path, List<int> bytes) =>
      _send('PUT', path, null, rawBody: bytes);

  /// Authenticated JPEG only. Oversized or non-JPEG bodies are discarded.
  Future<Uint8List?> getJpeg(String path, {int maxBytes = 81920}) async {
    final started = Stopwatch()..start();
    final requestId = newCorrelationId();
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.httpStarted,
          operation: 'tournament_http',
          requestId: requestId,
        ),
      ),
    );
    var status = 0;
    try {
      final request = await _connectionClient
          .openUrl('GET', Uri.parse('$baseUrl$path'))
          .timeout(_connectTimeout);
      final token = accessTokenProvider == null
          ? bearer
          : normalizeBearer(await accessTokenProvider!());
      request.headers.set(HttpHeaders.authorizationHeader, token);
      request.headers.set('x-request-id', requestId);
      request.contentLength = 0;
      final response = await request.close().timeout(_responseTimeout);
      status = response.statusCode;
      final jpeg = response.headers.contentType?.mimeType == 'image/jpeg';
      if (status != 200 || !jpeg) {
        await response.drain<void>();
        return null;
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in response.timeout(_responseTimeout)) {
        if (builder.length + chunk.length > maxBytes) {
          await response.drain<void>();
          return null;
        }
        builder.add(chunk);
      }
      final bytes = builder.takeBytes();
      if (bytes.length < 3 || bytes[0] != 0xff || bytes[1] != 0xd8) return null;
      return bytes;
    } catch (_) {
      return null;
    } finally {
      recordTransportDiagnostic(
        method: 'GET',
        status: status,
        requestId: requestId,
        durationMs: started.elapsedMilliseconds,
      );
    }
  }

  Future<UatHttpResult> delete(String path) => _send('DELETE', path, null);

  Future<UatHttpResult> post(
    String path, [
    Object? body,
    String? sessionSecretOverride,
  ]) => _send('POST', path, body, sessionSecretOverride: sessionSecretOverride);

  /// Wombo proof is account-bound: never read a new account's mutable token
  /// or ranked session secret after the asynchronous HTTP connection opens.
  Future<UatHttpResult> postWomboReplay(
    Map<String, Object?> body, {
    required String accessToken,
  }) => _send(
    'POST',
    '/v1/wombo/replay',
    body,
    bearerOverride: normalizeBearer(accessToken),
    sessionSecretOverride: '',
  );

  /// Same HTTP operation, with a safe per-move correlation ID.
  ///
  /// [sessionSecretOverride] is sent only on this request. It does not replace
  /// [sessionSecret], so a candidate session cannot leak into other calls.
  Future<UatHttpResult> postTraced(
    String path,
    Object? body, {
    required String traceId,
    String? sessionSecretOverride,
  }) => _send(
    'POST',
    path,
    body,
    traceId: traceId,
    sessionSecretOverride: sessionSecretOverride,
  );

  /// Test capture for transport events emitted by [_send] and scripted doubles.
  /// Production leaves this false. Events still use the report schema.
  static bool captureTransportDiagnostics = false;
  static final List<LogEvent> capturedTransportDiagnostics = [];

  static void recordTransportDiagnostic({
    required String method,
    required int status,
    required String requestId,
    String? traceId,
    String? errorCode,
    required int durationMs,
  }) {
    final verb = switch (method) {
      'GET' => HttpVerb.get,
      'POST' => HttpVerb.post,
      'PATCH' => HttpVerb.patch,
      'PUT' => HttpVerb.put,
      _ => HttpVerb.delete,
    };
    final event = LogEvent(
      level: status >= 200 && status < 400 ? LogLevel.info : LogLevel.warning,
      code: status >= 200 && status < 400
          ? LogCode.httpCompleted
          : LogCode.httpFailed,
      operation: 'tournament_http',
      requestId: requestId,
      traceId: traceId,
      errorCode: errorCode,
      httpVerb: verb,
      httpStatus: status == 0 ? null : status,
      durationMs: durationMs,
    );
    if (captureTransportDiagnostics) capturedTransportDiagnostics.add(event);
    unawaited(DiagnosticRuntime.logger.log(event));
  }

  Future<UatHttpResult> _send(
    String method,
    String path,
    Object? body, {
    String? traceId,
    String? sessionSecretOverride,
    List<int>? rawBody,
    String? bearerOverride,
  }) async {
    final started = Stopwatch()..start();
    final requestId = _newDiagnosticId();
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.info,
          code: LogCode.httpStarted,
          operation: 'tournament_http',
          requestId: requestId,
          traceId: traceId,
        ),
      ),
    );
    final client = _connectionClient;
    var diagnosticStatus = 0;
    String? diagnosticErrorCodeValue;
    try {
      final uri = Uri.parse('$baseUrl$path');
      final request = await client
          .openUrl(method, uri)
          .timeout(
            _connectTimeout,
            onTimeout: () => throw const _UatTimeout('connect'),
          );
      final token = bearerOverride ??
          (accessTokenProvider == null
              ? bearer
              : normalizeBearer(await accessTokenProvider!()));
      request.headers.set(HttpHeaders.authorizationHeader, token);
      request.headers.set('x-request-id', requestId);
      if (tournamentPathname(path).startsWith('/v1/tournament/')) {
        request.headers.set('x-pzd-ranked-rules', clientRankedRulesHeader);
      }
      final secret = sessionSecretOverride ?? sessionSecret;
      if (secret != null && secret.isNotEmpty) {
        request.headers.set('x-pzd-session-secret', secret);
      }
      if (rawBody != null) {
        request.headers.contentType = ContentType(
          'application',
          'octet-stream',
        );
        request.contentLength = rawBody.length;
        request.add(rawBody);
      } else if (body == null) {
        // Unknown length becomes Transfer-Encoding: chunked, which readBody rejects.
        request.contentLength = 0;
      } else {
        final bytes = utf8.encode(jsonEncode(body));
        request.headers.contentType = ContentType.json;
        request.contentLength = bytes.length;
        request.add(bytes);
      }
      final response = await request.close().timeout(
        _responseTimeout,
        onTimeout: () => throw const _UatTimeout('response'),
      );
      diagnosticStatus = response.statusCode;
      final text = await utf8
          .decodeStream(response)
          .timeout(
            _responseTimeout,
            onTimeout: () => throw const _UatTimeout('response'),
          );
      Object? json;
      if (text.isNotEmpty) {
        try {
          json = jsonDecode(text);
        } on FormatException {
          return UatHttpResult(response.statusCode, {
            'error': 'MALFORMED_BODY',
          }, category: UatFailureCategory.malformed);
        }
      }
      final category = categoryForStatus(response.statusCode);
      diagnosticErrorCodeValue = json is Map
          ? diagnosticErrorCode(json['error']?.toString())
          : null;
      _structuredAuthStatus(
        response.statusCode,
        json,
        requestId,
        path,
        traceId,
      );

      return UatHttpResult(response.statusCode, json, category: category);
    } on _UatTimeout catch (error) {
      final category = error.phase == 'connect'
          ? UatFailureCategory.connectTimeout
          : UatFailureCategory.responseTimeout;

      return UatHttpResult(0, {
        'error': 'TIMEOUT',
        'timeoutPhase': error.phase,
      }, category: category);
    } on SocketException {
      return const UatHttpResult(0, {
        'error': 'OFFLINE',
      }, category: UatFailureCategory.offline);
    } on HttpException {
      return const UatHttpResult(0, {
        'error': 'OFFLINE',
      }, category: UatFailureCategory.offline);
    } on TimeoutException {
      return const UatHttpResult(0, {
        'error': 'TIMEOUT',
        'timeoutPhase': 'response',
      }, category: UatFailureCategory.responseTimeout);
    } on Exception {
      return const UatHttpResult(0, {
        'error': 'OFFLINE',
      }, category: UatFailureCategory.other);
    } finally {
      started.stop();
      _structuredHttp(
        method: method,
        status: diagnosticStatus,
        requestId: requestId,
        traceId: traceId,
        errorCode: diagnosticErrorCodeValue,
        durationMs: started.elapsedMilliseconds,
      );
      // Preserve pooled keep-alive sockets for the next ranked request.
      // Do not force-close an entire pool after a successful HTTP response.
    }
  }

  static void _structuredAuthStatus(
    int status,
    Object? response,
    String requestId,
    String path,
    String? traceId,
  ) {
    LogCode? code;
    String? reason;
    var operation = 'tournament_session';
    if (status == 401) {
      code = LogCode.authExpired;
      // HTTP 401 is not proof that the account JWT expired. Account-scoped
      // routes fail the bearer; tournament routes also fail a dead session.
      final reported = response is Map
          ? diagnosticErrorCode(response['error']?.toString())
          : null;
      reason = reported ?? 'UNAUTHENTICATED';
      if (isDiagnosticReportPath(path) || isAccountAuthenticatedPath(path)) {
        operation = 'account_access_rejected';
      } else if (isSessionBootstrapPath(path) ||
          isTournamentSessionReadPath(path) ||
          tournamentPathname(path).startsWith('/v1/tournament/')) {
        operation = 'tournament_session_rejected';
      }
    } else if (status == 409 && response is Map) {
      final safeCode = diagnosticErrorCode(response['error']?.toString());
      if (safeCode == 'STALE_WRITER' ||
          safeCode == 'WRITER_NOT_AUTHORIZED' ||
          safeCode == 'WRITER_STILL_ACTIVE') {
        code = LogCode.writerBindingRejected;
        reason = safeCode;
      }
    }
    if (code == null) return;
    unawaited(
      DiagnosticRuntime.logger.log(
        LogEvent(
          level: LogLevel.warning,
          code: code,
          operation: operation,
          requestId: requestId,
          traceId: traceId,
          errorCode: reason,
          httpStatus: status,
        ),
      ),
    );
  }

  static String _newDiagnosticId() {
    final random = Random.secure();
    return List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
  }

  static void _structuredHttp({
    required String method,
    required int status,
    required String requestId,
    String? traceId,
    String? errorCode,
    required int durationMs,
  }) {
    recordTransportDiagnostic(
      method: method,
      status: status,
      requestId: requestId,
      traceId: traceId,
      errorCode: errorCode,
      durationMs: durationMs,
    );
  }

  static const _connectTimeout = Duration(seconds: 8);
  static const _responseTimeout = Duration(seconds: 12);

  /// Maps HTTP status to a safe diagnostic category (never auth material).
  static UatFailureCategory categoryForStatus(int status) {
    if (status >= 200 && status < 300) return UatFailureCategory.ok;
    if (status == 401) return UatFailureCategory.unauthenticated;
    if (status == 0) return UatFailureCategory.offline;
    if (status >= 500) return UatFailureCategory.server;
    if (status >= 400) return UatFailureCategory.client;
    return UatFailureCategory.other;
  }

  /// Only known protocol error codes may enter diagnostics. Never log an
  /// arbitrary response string (which could accidentally contain secrets).
  static String? diagnosticErrorCode(String? code) {
    if (code == null) return null;
    return const {
          'SERIES_NOT_OWNED',
          'RECOVERY_NOT_ELIGIBLE',
          'RECOVERY_PROOF_INVALID',
          'WRITER_STILL_ACTIVE',
          'STALE_WRITER',
          'SERIES_TERMINAL',
          'IDLE_EXPIRED',
          'HARD_CUTOFF_EXPIRED',
          'SERIES_STATE_INCONSISTENT',
          'WRITER_NOT_AUTHORIZED',
          'NOT_FOUND',
          'UNAUTHENTICATED',
          'STATE_CONFLICT',
          'CLAIM_WINDOW_CLOSED',
          'TIMEOUT',
          'OFFLINE',
          'MALFORMED_REQUEST',
          'REQUEST_FAILED',
          'ACCOUNT_TRANSITION',
          'RANKED_AUTH_REQUIRED',
          'ACCOUNT_CONFLICT',
          'GUEST_PROOF_REQUIRED',
          'INVALID_PROVIDER_ASSERTION',
          'INVALID_PROVIDER_CHALLENGE',
          'AUTH_UNAVAILABLE',
          'PROVIDER_CONFIG_MISSING',
          'PROVIDER_SIGN_IN_CANCELLED',
          'STALE_CREDENTIAL_RESPONSE',
          'SECURE_STORE_UNAVAILABLE',
          'SECURE_STORE_VERIFY_FAILED',
          'GUEST_IDENTITY_CHANGED',
          'PROVIDER_LINK_RECOVERY_apple',
          'PROVIDER_LINK_RECOVERY_google',
          'PROVIDER_LINK_RECOVERY_APPLE',
          'PROVIDER_LINK_RECOVERY_GOOGLE',
          'AUTH_NETWORK_UNAVAILABLE',
          'RECOVERY_IDENTITY_MISMATCH',
          'RECOVERY_PROVIDER_MISMATCH',
          'RECOVERY_MARKER_MISSING',
          'RECOVERY_NOT_LINKED',
          'RECOVERY_RETRY_LINK',
          'NICKNAME_INVALID',
          'NICKNAME_TAKEN',
          'NICKNAME_RESERVED',
          'NICKNAME_COOLDOWN',
          'REVISION_CONFLICT',
          'SHOWCASE_INVALID',
          'AVATAR_INVALID',
          'AVATAR_TOO_LARGE',
          'AVATAR_STORAGE_UNCONFIGURED',
          'AVATAR_RATE_LIMITED',
          'TERMS_REQUIRED',
          'ALREADY_REPORTED',
          'AVATAR_UGC_DISABLED',
          'MODERATION_FORBIDDEN',
          'SUPPORT_UNCONFIGURED',
          'SCHEMA_NOT_READY',
          'CLIENT_UPGRADE_REQUIRED',
          'VERIFICATION_QUEUE_BUSY',
          'WOMBO_QUEUE_BUSY',
          'ADVANCE_NOT_ELIGIBLE',
          'IDEMPOTENCY_PAYLOAD_CONFLICT',
          'NO_NEXT_ORDINAL',
          'LEAGUE_DISABLED',
          'LEAGUE_SEASON_MISSING',
          'PROJECTION_TAMPERED',
          'WEEK_NOT_FINAL',
          'LOTTERY_COMMITMENT_MISMATCH',
        }.contains(code)
        ? code
        : null;
  }
}

enum UatFailureCategory {
  ok,
  offline,
  connectTimeout,
  responseTimeout,
  malformed,
  unauthenticated,
  client,
  server,
  other,
}

final class UatHttpResult {
  const UatHttpResult(
    this.status,
    this.json, {
    this.category = UatFailureCategory.ok,
  });

  final int status;
  final Object? json;
  final UatFailureCategory category;

  Map<String, Object?> get map {
    final value = json;
    if (value is Map) {
      return value.map((key, item) => MapEntry(key.toString(), item));
    }
    return const {};
  }

  String get error => map['error']?.toString() ?? 'REQUEST_FAILED';

  bool get isTimeout =>
      category == UatFailureCategory.connectTimeout ||
      category == UatFailureCategory.responseTimeout ||
      error == 'TIMEOUT';
}

final class _UatTimeout implements Exception {
  const _UatTimeout(this.phase);
  final String phase;
}
