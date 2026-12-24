import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Cold-start Home readiness. Splash/cloud handoff waits for a stable first
/// Home (or tutorial) frame. Later in-app navigation does not use this gate.
final class HomePresentationGate {
  HomePresentationGate._();

  static final HomePresentationGate instance = HomePresentationGate._();

  Completer<void>? _ready;

  void prepare() {
    _ready = Completer<void>();
  }

  void markReady() {
    final ready = _ready ??= Completer<void>();
    if (!ready.isCompleted) ready.complete();
  }

  Future<void> waitUntilReady({
    Duration timeout = const Duration(seconds: 15),
  }) async {
    final ready = _ready ??= Completer<void>();
    try {
      await ready.future.timeout(timeout);
    } on TimeoutException {
      // Fail open to the existing Home retry/error surface. Never hang splash.
      markReady();
    }
  }

  void restart() {
    _ready = null;
  }

  @visibleForTesting
  void reset() => restart();
}
