import 'dart:convert';

import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';

/// Account-scoped persistent dedupe of progression award banner presentations.
///
/// Keyed by canonical `sourceType|sourceId` so the same official series never
/// re-notifies across controller recreation, kill/relaunch, or same-account
/// re-login. Distinct accounts keep separate files.
final class ProgressionAwardNotifyStore {
  ProgressionAwardNotifyStore(this._kv);

  final LocalKvStore _kv;
  static const int maxEntries = 256;

  String _fileName(String accountScopeKey) =>
      'progression-award-notified.$accountScopeKey.json';

  Future<Set<String>> _load(String accountScopeKey) async {
    final raw = await _kv.read(_fileName(accountScopeKey));
    if (raw == null || raw.isEmpty) return <String>{};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return <String>{};
      return {
        for (final item in decoded)
          if (item is String && item.isNotEmpty) item,
      };
    } catch (_) {
      return <String>{};
    }
  }

  Future<void> _save(String accountScopeKey, Set<String> ids) async {
    final ordered = ids.toList(growable: false);
    final trimmed = ordered.length <= maxEntries
        ? ordered
        : ordered.sublist(ordered.length - maxEntries);
    await _kv.writeAtomic(
      _fileName(accountScopeKey),
      jsonEncode(trimmed),
    );
  }

  /// Returns true if this canonical source was already presented for [scope].
  Future<bool> wasNotified({
    required String accountScopeKey,
    required String canonicalSourceKey,
  }) async {
    final set = await _load(accountScopeKey);
    return set.contains(canonicalSourceKey);
  }

  Future<void> markNotified({
    required String accountScopeKey,
    required String canonicalSourceKey,
  }) async {
    final set = await _load(accountScopeKey);
    if (set.contains(canonicalSourceKey)) return;
    set.add(canonicalSourceKey);
    await _save(accountScopeKey, set);
  }

  Future<void> clearScope(String accountScopeKey) async {
    await _kv.writeAtomic(_fileName(accountScopeKey), '[]');
  }
}
