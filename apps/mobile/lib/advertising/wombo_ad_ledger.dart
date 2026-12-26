import 'dart:convert';

import '../tournament/local_kv_store.dart';

/// Wombo-only interstitial cadence. Does not read or write Practice/Tournament counters.
///
/// First 9 completed Wombo games stay ad-free. After that, every second completed
/// Wombo game is an interstitial boundary: 10, 12, 14, ...
final class WomboAdLedger {
  WomboAdLedger(this._store);

  static const fileName = 'wombo_ad_frequency_v1.json';
  static const firstAdFreeGames = 9;

  final LocalKvStore _store;

  static int? boundaryForCompleted(int completed) {
    if (completed <= firstAdFreeGames) return null;
    if ((completed - 10) % 2 != 0) return null;
    return completed;
  }

  Future<int> recordCompletion(String identity) async {
    if (identity.isEmpty) return 0;
    final state = await _read();
    if (state.identities.contains(identity)) return state.completed;
    final next = _State(
      completed: state.completed + 1,
      identities: {...state.identities, identity},
      presented: state.presented,
    );
    await _write(next);
    return next.completed;
  }

  Future<bool> reserve(int boundary) async {
    final state = await _read();
    if (boundaryForCompleted(state.completed) != boundary) return false;
    if (state.presented.contains(boundary)) return false;
    await _write(
      _State(
        completed: state.completed,
        identities: state.identities,
        presented: {...state.presented, boundary},
      ),
    );
    return true;
  }

  Future<void> release(int boundary) async {
    final state = await _read();
    if (!state.presented.contains(boundary)) return;
    final presented = {...state.presented}..remove(boundary);
    await _write(
      _State(
        completed: state.completed,
        identities: state.identities,
        presented: presented,
      ),
    );
  }

  Future<_State> _read() async {
    final raw = await _store.read(fileName);
    if (raw == null || raw.isEmpty) {
      return const _State(completed: 0, identities: {}, presented: {});
    }
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      return const _State(completed: 0, identities: {}, presented: {});
    }
    final identities = <String>{
      for (final item in (decoded['identities'] as List? ?? const []))
        if (item is String) item,
    };
    final presented = <int>{
      for (final item in (decoded['presented'] as List? ?? const []))
        if (item is int) item,
    };
    final completed = decoded['completed'];
    return _State(
      completed: completed is int && completed >= 0 ? completed : 0,
      identities: identities,
      presented: presented,
    );
  }

  Future<void> _write(_State state) {
    return _store.writeAtomic(
      fileName,
      jsonEncode({
        'completed': state.completed,
        'identities': state.identities.toList()..sort(),
        'presented': state.presented.toList()..sort(),
      }),
    );
  }
}

final class _State {
  const _State({
    required this.completed,
    required this.identities,
    required this.presented,
  });

  final int completed;
  final Set<String> identities;
  final Set<int> presented;
}
