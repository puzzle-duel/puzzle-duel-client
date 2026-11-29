import 'dart:convert';

import '../tournament/local_kv_store.dart';

/// Remote values may only increase the approved minimum cadence.
final class PzdAdCadence {
  const PzdAdCadence({this.first = 10, this.second = 8, this.recurring = 6});
  factory PzdAdCadence.clamped({
    required int first,
    required int second,
    required int recurring,
  }) => PzdAdCadence(
    first: first >= 10 && first <= 1000 ? first : 10,
    second: second >= 8 && second <= 1000 ? second : 8,
    recurring: recurring >= 6 && recurring <= 1000 ? recurring : 6,
  );
  final int first;
  final int second;
  final int recurring;
}

/// Installation-scoped, SDK-independent interstitial frequency persistence.
/// Use one controller with the application-support root (not a guest slot).
/// A completion key is a stable, domain-separated 64-hex digest of an
/// authoritative completion identity. Do not pass raw account identifiers.
final class PzdAdFrequencyController {
  PzdAdFrequencyController(this._store);

  static const fileName = 'ad_frequency_v1.json';
  static const firstGame = 10;
  static const secondGap = 8;
  static const recurringGap = 6;
  static const _maxCompletions = 100000;
  static final _digest = RegExp(r'^[a-f0-9]{64}$');

  final LocalKvStore _store;
  Future<void> _tail = Future<void>.value();
  _FrequencyState? _state;
  bool _unavailable = false;

  /// All read-modify-write operations use the same queue. A failed or corrupt
  /// store is never overwritten with a fresh counter; ads fail closed.
  Future<T> _serialize<T>(T fallback, Future<T> Function() action) {
    final result = _tail.then((_) async {
      if (_unavailable) return fallback;
      try {
        await _restore();
        return await action();
      } catch (_) {
        _unavailable = true;
        return fallback;
      }
    });
    _tail = result.then<void>((_) {});
    return result;
  }

  Future<void> _restore() async {
    if (_state != null) return;
    final raw = await _store.read(fileName);
    final state = raw == null ? _FrequencyState.empty() : _FrequencyState.decode(raw);
    // A reservation surviving a process kill may have displayed an ad. Keep
    // the confirmed stage unchanged but defer any retry by a full safe gap.
    if (state.reserved != null) {
      final gap = state.stage == 0 ? secondGap : recurringGap;
      final until = state.reserved! + gap;
      await _save(state.copy(
        reserved: null,
        cooldownUntil: until > state.cooldownUntil ? until : state.cooldownUntil,
      ));
    } else {
      _state = state;
    }
  }

  Future<void> _save(_FrequencyState next) async {
    await _store.writeAtomic(fileName, next.encode());
    _state = next;
  }

  Future<PzdAdFrequencySnapshot?> snapshot({PzdAdCadence cadence = const PzdAdCadence()}) =>
      _serialize<PzdAdFrequencySnapshot?>(null, () async => _state!.snapshot(cadence));

  /// Returns the new boundary number, or null for duplicates/invalid storage.
  /// Only call after a completed Practice or accepted Tournament board has
  /// been committed. Starting, resuming and revisiting must not call this.
  Future<int?> recordCompletion(String completionDigest) =>
      _serialize<int?>(null, () async {
        final state = _state!;
        if (!_digest.hasMatch(completionDigest) ||
            state.completed.contains(completionDigest)) {
          return null;
        }
        // Never evict old identities and thereby allow a replay to count twice.
        if (state.completed.length >= _maxCompletions) {
          _unavailable = true;
          return null;
        }
        final next = state.copy(completed: {...state.completed, completionDigest});
        await _save(next);
        return next.completed.length;
      });

  /// Reserve only when a loaded ad can be presented at a current result
  /// navigation boundary. No-fill never reserves, and never advances stage.
  /// Persist BEFORE invoking the SDK to fence a process kill or rapid tap.
  Future<bool> reservePresentation(int boundary, {PzdAdCadence cadence = const PzdAdCadence()}) =>
      _serialize<bool>(false, () async {
        final state = _state!;
        if (boundary != state.completed.length ||
            !state.snapshot(cadence).eligible ||
            state.reserved != null ||
            boundary <= state.lastAttempt) {
          return false;
        }
        await _save(state.copy(reserved: boundary, lastAttempt: boundary));
        return true;
      });

  /// Invoke only on the SDK's confirmed full-screen presentation callback,
  /// never merely after load/show invocation. Duplicate/stale callbacks no-op.
  Future<bool> confirmPresentation(int boundary) =>
      _serialize<bool>(false, () async {
        final state = _state!;
        if (state.reserved != boundary) return false;
        await _save(state.copy(
          reserved: null,
          stage: state.stage < 2 ? state.stage + 1 : 2,
          lastShown: boundary,
        ));
        return true;
      });

  /// Show failure permits a later completed-game boundary, not another
  /// presentation on the same result screen.
  Future<bool> failPresentation(int boundary) =>
      _serialize<bool>(false, () async {
        final state = _state!;
        if (state.reserved != boundary) return false;
        await _save(state.copy(reserved: null));
        return true;
      });
}

final class PzdAdFrequencySnapshot {
  const PzdAdFrequencySnapshot({
    required this.completedGames,
    required this.stage,
    required this.lastShown,
    required this.nextEligible,
    required this.eligible,
  });

  final int completedGames;
  final int stage;
  final int lastShown;
  final int nextEligible;
  final bool eligible;
}

final class _FrequencyState {
  _FrequencyState({
    required Set<String> completed,
    required this.stage,
    required this.lastShown,
    required this.lastAttempt,
    required this.reserved,
    required this.cooldownUntil,
  }) : completed = Set.unmodifiable(completed);

  factory _FrequencyState.empty() => _FrequencyState(
    completed: {},
    stage: 0,
    lastShown: 0,
    lastAttempt: 0,
    reserved: null,
    cooldownUntil: 0,
  );

  factory _FrequencyState.decode(String raw) {
    final data = jsonDecode(raw);
    if (data is! Map<String, dynamic> || data['version'] != 1) {
      throw const FormatException('Unsupported frequency schema');
    }
    final ids = data['completed'];
    final stage = data['stage'];
    final lastShown = data['lastShown'];
    final lastAttempt = data['lastAttempt'];
    final reserved = data['reserved'];
    final cooldown = data['cooldownUntil'];
    if (ids is! List ||
        ids.length > PzdAdFrequencyController._maxCompletions ||
        ids.any((id) =>
            id is! String || !PzdAdFrequencyController._digest.hasMatch(id)) ||
        ids.toSet().length != ids.length ||
        stage is! int ||
        stage < 0 ||
        stage > 2 ||
        lastShown is! int ||
        lastShown < 0 ||
        lastShown > ids.length ||
        (stage == 0 ? lastShown != 0 : lastShown < 10) ||
        (stage == 2 && lastShown < 18) ||
        lastAttempt is! int ||
        lastAttempt < lastShown ||
        lastAttempt > ids.length ||
        (reserved != null &&
            (reserved is! int || reserved != lastAttempt || reserved <= lastShown)) ||
        cooldown is! int ||
        cooldown < 0 ||
        cooldown > ids.length + PzdAdFrequencyController.secondGap) {
      throw const FormatException('Invalid frequency state');
    }
    return _FrequencyState(
      completed: ids.cast<String>().toSet(),
      stage: stage,
      lastShown: lastShown,
      lastAttempt: lastAttempt,
      reserved: reserved as int?,
      cooldownUntil: cooldown,
    );
  }

  final Set<String> completed;
  final int stage;
  final int lastShown;
  final int lastAttempt;
  final int? reserved;
  final int cooldownUntil;

  PzdAdFrequencySnapshot snapshot(PzdAdCadence cadence) {
    final scheduled = switch (stage) {
      0 => cadence.first < 10 ? 10 : cadence.first,
      1 => lastShown + (cadence.second < 8 ? 8 : cadence.second),
      _ => lastShown + (cadence.recurring < 6 ? 6 : cadence.recurring),
    };
    var threshold = scheduled;
    if (lastAttempt + 1 > threshold) threshold = lastAttempt + 1;
    if (cooldownUntil > threshold) threshold = cooldownUntil;
    return PzdAdFrequencySnapshot(
      completedGames: completed.length,
      stage: stage,
      lastShown: lastShown,
      nextEligible: threshold,
      eligible: reserved == null && completed.length >= threshold,
    );
  }

  _FrequencyState copy({
    Set<String>? completed,
    int? stage,
    int? lastShown,
    int? lastAttempt,
    Object? reserved = _unchanged,
    int? cooldownUntil,
  }) => _FrequencyState(
    completed: completed ?? this.completed,
    stage: stage ?? this.stage,
    lastShown: lastShown ?? this.lastShown,
    lastAttempt: lastAttempt ?? this.lastAttempt,
    reserved: identical(reserved, _unchanged) ? this.reserved : reserved as int?,
    cooldownUntil: cooldownUntil ?? this.cooldownUntil,
  );

  static const _unchanged = Object();

  String encode() => jsonEncode({
    'version': 1,
    'completed': completed.toList(),
    'stage': stage,
    'lastShown': lastShown,
    'lastAttempt': lastAttempt,
    'reserved': reserved,
    'cooldownUntil': cooldownUntil,
  });
}
