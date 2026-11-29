import 'dart:convert';

import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_prediction_config.dart';
import 'package:puzzle_duel_rules/puzzle_duel_rules.dart';

/// Lifecycle of one queued Tournament move command.
enum TournamentCommandStatus {
  /// Predicted locally; waiting for FIFO HTTP dispatch.
  queued,

  /// POST in flight (at most one).
  inFlight,

  /// Authoritatively confirmed and removed from the head.
  confirmed,

  /// Rejected / mismatched — dependents must not dispatch.
  failed,

  /// Transport timeout / status 0 — outcome unknown; retry with same key.
  unknown,
}

/// One predicted move retained until authoritative confirmation.
final class TournamentQueuedCommand {
  TournamentQueuedCommand({
    required this.idempotencyKey,
    required this.expectedBoardRevision,
    required this.writerGeneration,
    required this.seriesId,
    required this.ordinal,
    required this.accountScopeKey,
    required this.accountEpoch,
    required this.tournamentEpoch,
    required this.body,
    required this.preState,
    required this.predictedPostState,
    required this.predictedApplied,
    required this.offerIndex,
    required this.tap,
    required this.expectedPreStateHash,
    this.moveTraceId,
    this.moveClock,
    this.animationArmed = true,
    this.status = TournamentCommandStatus.queued,
    this.enqueuedAtMs,
  });

  final String idempotencyKey;
  final int expectedBoardRevision;
  final int writerGeneration;
  final String seriesId;
  final int ordinal;
  final String accountScopeKey;
  final int accountEpoch;
  final int tournamentEpoch;
  /// Immutable command envelope (idempotency key + move payload). Never mutate.
  final Map<String, Object?> body;
  final GameState preState;
  final GameState predictedPostState;
  final MoveApplied predictedApplied;
  final int offerIndex;
  final Coordinate tap;

  /// Server `stateHash` captured from the confirmed board at predict time.
  final String? expectedPreStateHash;

  final String? moveTraceId;
  final Stopwatch? moveClock;
  final bool animationArmed;
  TournamentCommandStatus status;
  final int? enqueuedAtMs;

  /// Wall-clock ms spent waiting before HTTP start (diagnostics only).
  int? queueWaitMs;

  bool matchesScope({
    required String seriesId,
    required int? ordinal,
    required String accountScopeKey,
    required int accountEpoch,
    required int tournamentEpoch,
  }) {
    return this.seriesId == seriesId &&
        this.ordinal == ordinal &&
        this.accountScopeKey == accountScopeKey &&
        this.accountEpoch == accountEpoch &&
        this.tournamentEpoch == tournamentEpoch;
  }
}

/// Bounded FIFO queue: depth ≤ [TournamentPredictionConfig.maxQueuedCommands],
/// at most one HTTP command in flight.
final class TournamentCommandQueue {
  TournamentCommandQueue({
    this.capacity = TournamentPredictionConfig.maxQueuedCommands,
  });

  final int capacity;
  final List<TournamentQueuedCommand> _commands = [];
  bool _dispatching = false;

  /// Bumped on invalidate / account fence so superseded dispatches are stale.
  int dispatchToken = 0;

  int get depth => _commands.length;
  bool get isEmpty => _commands.isEmpty;
  bool get isFull => _commands.length >= capacity;
  bool get hasInFlight =>
      _commands.any((c) => c.status == TournamentCommandStatus.inFlight);
  bool get isDispatching => _dispatching;

  TournamentQueuedCommand? get head =>
      _commands.isEmpty ? null : _commands.first;

  List<TournamentQueuedCommand> get snapshot =>
      List<TournamentQueuedCommand>.unmodifiable(_commands);

  bool canEnqueue() => !isFull;

  bool isActiveDispatch(int token) => token == dispatchToken;

  /// Enqueues when capacity remains. Returns false when full.
  bool enqueue(TournamentQueuedCommand command) {
    if (isFull) return false;
    _commands.add(command);
    return true;
  }

  /// Marks head in-flight. Returns null when empty or already dispatching.
  /// [recoveringUnknown] is true when the head was an unresolved timeout.
  ({TournamentQueuedCommand command, int token, bool recoveringUnknown})?
  beginDispatch() {
    if (_dispatching || _commands.isEmpty) return null;
    final next = _commands.first;
    if (next.status != TournamentCommandStatus.queued &&
        next.status != TournamentCommandStatus.unknown) {
      return null;
    }
    final recoveringUnknown = next.status == TournamentCommandStatus.unknown;
    _dispatching = true;
    final token = ++dispatchToken;
    next.status = TournamentCommandStatus.inFlight;
    final enqueued = next.enqueuedAtMs;
    if (enqueued != null) {
      next.queueWaitMs =
          DateTime.now().toUtc().millisecondsSinceEpoch - enqueued;
    }
    return (
      command: next,
      token: token,
      recoveringUnknown: recoveringUnknown,
    );
  }

  /// Releases the dispatch latch only for the active [token].
  void endDispatch(int token) {
    if (token != dispatchToken) return;
    _dispatching = false;
  }

  /// Confirms and removes the head when [idempotencyKey] matches.
  TournamentQueuedCommand? confirmHead(String idempotencyKey, int token) {
    if (token != dispatchToken) return null;
    final current = head;
    if (current == null || current.idempotencyKey != idempotencyKey) {
      return null;
    }
    current.status = TournamentCommandStatus.confirmed;
    _commands.removeAt(0);
    _dispatching = false;
    return current;
  }

  /// Marks head failed and drops all dependents (do not blind-replay).
  List<TournamentQueuedCommand> failHeadAndInvalidateDependents(
    String idempotencyKey,
    int token,
  ) {
    if (token != dispatchToken) return const [];
    final current = head;
    if (current == null || current.idempotencyKey != idempotencyKey) {
      return const [];
    }
    current.status = TournamentCommandStatus.failed;
    final dropped = List<TournamentQueuedCommand>.from(_commands);
    _commands.clear();
    _dispatching = false;
    return dropped;
  }

  /// Timeout is not rejection — keep head for idempotent retry.
  TournamentQueuedCommand? markHeadUnknown(String idempotencyKey, int token) {
    if (token != dispatchToken) return null;
    final current = head;
    if (current == null || current.idempotencyKey != idempotencyKey) {
      return null;
    }
    current.status = TournamentCommandStatus.unknown;
    _dispatching = false;
    return current;
  }

  /// Drops the entire queue (account switch, cutoff, terminal, mismatch).
  List<TournamentQueuedCommand> invalidateAll() {
    dispatchToken++;
    final dropped = List<TournamentQueuedCommand>.from(_commands);
    _commands.clear();
    _dispatching = false;
    return dropped;
  }

  void clear() => invalidateAll();
}

/// Minimal durable journal for an in-flight / unknown command (no credentials).
final class TournamentCommandJournal {
  TournamentCommandJournal(this.kv);

  final LocalKvStore kv;

  static String fileName(String accountScopeKey) =>
      'tournament-cmd-journal-$accountScopeKey.json';

  Future<void> _chain = Future<void>.value();

  /// Serializes journal write/clear so persistence cannot race.
  Future<T> _serialized<T>(Future<T> Function() op) {
    final next = _chain.then((_) => op());
    _chain = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  Future<void> writeInFlight({
    required String accountScopeKey,
    required String seriesId,
    required int ordinal,
    required String idempotencyKey,
    required int expectedBoardRevision,
    required int writerGeneration,
    required int offerIndex,
    required int tapRow,
    required int tapColumn,
    required Map<String, Object?> body,
  }) {
    return _serialized(() async {
      final payload = <String, Object?>{
        'v': 1,
        'scope': accountScopeKey,
        'seriesId': seriesId,
        'ordinal': ordinal,
        'idempotencyKey': idempotencyKey,
        'expectedBoardRevision': expectedBoardRevision,
        'writerGeneration': writerGeneration,
        'offerIndex': offerIndex,
        'tapRow': tapRow,
        'tapColumn': tapColumn,
        'body': body,
        'status': 'inFlight',
        'updatedAtMs': DateTime.now().toUtc().millisecondsSinceEpoch,
      };
      await kv.writeAtomic(fileName(accountScopeKey), jsonEncode(payload));
    });
  }

  Future<Map<String, Object?>?> read(String accountScopeKey) async {
    final raw = await kv.read(fileName(accountScopeKey));
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final map = Map<String, Object?>.from(decoded);
      if (map['scope'] != accountScopeKey) return null;
      if (map['v'] != 1) return null;
      return map;
    } catch (_) {
      return null;
    }
  }

  Future<void> clear(String accountScopeKey) {
    return _serialized(() async {
      await kv.writeAtomic(fileName(accountScopeKey), '');
    });
  }
}
