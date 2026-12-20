import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/application/action_single_flight.dart';

void main() {
  test('concurrent callers join the in-flight future', () async {
    final flight = ActionSingleFlight();
    var starts = 0;
    var duplicates = 0;
    final gate = Completer<void>();
    Future<void> action() async {
      starts++;
      await gate.future;
    }

    final first = flight.run(action, onDuplicate: () => duplicates++);
    final second = flight.run(action, onDuplicate: () => duplicates++);
    expect(flight.isRunning, isTrue);
    expect(starts, 1);
    expect(duplicates, 1);
    gate.complete();
    await Future.wait([first, second]);
    expect(flight.isRunning, isFalse);

    await flight.run(action);
    expect(starts, 2);
  });

  test('failure clears the guard so a later call can run', () async {
    final flight = ActionSingleFlight();
    await expectLater(
      flight.run(() async => throw StateError('boom')),
      throwsStateError,
    );
    expect(flight.isRunning, isFalse);
    var ran = false;
    await flight.run(() async {
      ran = true;
    });
    expect(ran, isTrue);
  });

  test('a newer epoch does not join a stale in-flight call', () async {
    final flight = ActionSingleFlight<void>();
    var starts = 0;
    final firstGate = Completer<void>();
    final secondGate = Completer<void>();
    final first = flight.run(() async {
      starts++;
      await firstGate.future;
    }, epoch: 1);
    final second = flight.run(() async {
      starts++;
      await secondGate.future;
    }, epoch: 2);
    expect(starts, 2);
    firstGate.complete();
    await first;
    expect(flight.isRunning, isTrue);
    secondGate.complete();
    await second;
    expect(flight.isRunning, isFalse);
  });
}
