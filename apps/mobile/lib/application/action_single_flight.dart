import 'dart:async';

/// Action-scoped single-flight guard.
///
/// Concurrent callers join the in-flight [Future] instead of starting a second
/// network operation. Independent actions must use independent instances.
/// A newer [epoch] does not join a stale in-flight call from a previous account.
final class ActionSingleFlight<T> {
  Future<T>? _inFlight;
  int? _epoch;
  int _token = 0;

  bool get isRunning => _inFlight != null;

  Future<T> run(
    Future<T> Function() action, {
    void Function()? onDuplicate,
    int? epoch,
  }) {
    final existing = _inFlight;
    if (existing != null && (epoch == null || epoch == _epoch)) {
      onDuplicate?.call();
      return existing;
    }
    final token = ++_token;
    _epoch = epoch;
    final done = Completer<T>();
    _inFlight = done.future;
    () async {
      try {
        done.complete(await action());
      } catch (error, stack) {
        done.completeError(error, stack);
      } finally {
        if (_token == token && identical(_inFlight, done.future)) {
          _inFlight = null;
        }
      }
    }();
    return done.future;
  }
}
