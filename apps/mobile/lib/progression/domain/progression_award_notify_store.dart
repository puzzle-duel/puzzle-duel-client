import 'dart:async';
import 'dart:convert';

import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';

/// Account-scoped persistent dedupe of progression award banner presentations.
///
/// Keyed by canonical `sourceType|sourceId` so the same official series never
/// re-notifies across controller recreation, kill/relaunch, or same-account
/// re-login. Distinct accounts keep separate files.
///
/// Policy: notified source keys are retained without FIFO eviction so capacity
/// trimming cannot resurrect an older receipt toast. [clearScope] is the only
/// wipe (account purge / test). Claims are serialized per account file.
final class ProgressionAwardNotifyStore {
  ProgressionAwardNotifyStore(this._kv);

  final LocalKvStore _kv;

  /// Soft advisory size for diagnostics/tests; entries are not dropped.
  static const int maxEntriesAdvisory = 256;

  final Map<String, Future<void>> _locks = <String, Future<void>>{};

  String _fileName(String accountScopeKey) =>
      'progression-award-notified.$accountScopeKey.json';

  Future<T> _withLock<T>(String accountScopeKey, Future<T> Function() body) async {
    final previous = _locks[accountScopeKey] ?? Future<void>.value();
    final gate = Completer<void>();
    _locks[accountScopeKey] = gate.future;
    try {
      await previous;
      return await body();
    } finally {
      gate.complete();
      if (identical(_locks[accountScopeKey], gate.future)) {
        _locks.remove(accountScopeKey);
      }
    }
  }

  Future<_StoreSnapshot> _load(String accountScopeKey) async {
    try {
      final raw = await _kv.read(_fileName(accountScopeKey));
      if (raw == null || raw.isEmpty) {
        return const _StoreSnapshot(keys: <String>[], highWaterNotifiedAtMs: 0);
      }
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        // Legacy list-only payload.
        final keys = <String>[
          for (final item in decoded)
            if (item is String && item.isNotEmpty) item,
        ];
        return _StoreSnapshot(keys: keys, highWaterNotifiedAtMs: 0);
      }
      if (decoded is! Map) {
        return const _StoreSnapshot(keys: <String>[], highWaterNotifiedAtMs: 0);
      }
      final rawKeys = decoded['keys'];
      final keys = <String>[];
      if (rawKeys is List) {
        for (final item in rawKeys) {
          if (item is String && item.isNotEmpty) keys.add(item);
        }
      }
      final hw = decoded['highWaterNotifiedAtMs'];
      final highWater = hw is int
          ? hw
          : hw is num
              ? hw.toInt()
              : 0;
      return _StoreSnapshot(
        keys: keys,
        highWaterNotifiedAtMs: highWater < 0 ? 0 : highWater,
      );
    } catch (_) {
      // Fail closed on corrupt/unreadable payload.
      return const _StoreSnapshot(keys: <String>[], highWaterNotifiedAtMs: 0);
    }
  }

  Future<bool> _save(String accountScopeKey, _StoreSnapshot snap) async {
    try {
      await _kv.writeAtomic(
        _fileName(accountScopeKey),
        jsonEncode(<String, Object?>{
          'keys': snap.keys,
          'highWaterNotifiedAtMs': snap.highWaterNotifiedAtMs,
        }),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Atomically claims [canonicalSourceKey] for [accountScopeKey].
  ///
  /// Returns `true` only when this call newly persisted the claim (caller may
  /// present). Returns `false` when already notified, on I/O failure, or when
  /// another concurrent claim won the race.
  Future<bool> tryClaimNotification({
    required String accountScopeKey,
    required String canonicalSourceKey,
    int? notifiedAtMs,
  }) {
    if (accountScopeKey.isEmpty || canonicalSourceKey.isEmpty) {
      return Future<bool>.value(false);
    }
    final at = notifiedAtMs ?? DateTime.now().millisecondsSinceEpoch;
    return _withLock(accountScopeKey, () async {
      final snap = await _load(accountScopeKey);
      if (snap.keys.contains(canonicalSourceKey)) return false;
      final nextKeys = List<String>.of(snap.keys)..add(canonicalSourceKey);
      final nextHw =
          at > snap.highWaterNotifiedAtMs ? at : snap.highWaterNotifiedAtMs;
      final saved = await _save(
        accountScopeKey,
        _StoreSnapshot(keys: nextKeys, highWaterNotifiedAtMs: nextHw),
      );
      return saved;
    });
  }

  /// Read-only probe (tests / diagnostics). Prefer [tryClaimNotification].
  Future<bool> wasNotified({
    required String accountScopeKey,
    required String canonicalSourceKey,
  }) {
    return _withLock(accountScopeKey, () async {
      final snap = await _load(accountScopeKey);
      return snap.keys.contains(canonicalSourceKey);
    });
  }

  Future<void> clearScope(String accountScopeKey) {
    return _withLock(accountScopeKey, () async {
      await _save(
        accountScopeKey,
        const _StoreSnapshot(keys: <String>[], highWaterNotifiedAtMs: 0),
      );
    });
  }
}

final class _StoreSnapshot {
  const _StoreSnapshot({
    required this.keys,
    required this.highWaterNotifiedAtMs,
  });

  final List<String> keys;
  final int highWaterNotifiedAtMs;
}
