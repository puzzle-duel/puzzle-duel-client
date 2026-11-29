import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_completion_recovery.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_frequency_controller.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';

void main() {
  test('first activation ignores history; restart recovers only new committed games', () async {
    final adStore = MemoryKvStore();
    final records = MemoryKvStore();
    const scope = 'guest_00000000-0000-4000-8000-000000000001';
    final filename = 'practice-records-$scope.json';
    Map<String, Object> record(String id, String time) => {
      'sessionId': 'practice-$id',
      'source': 'local_practice',
      'completedAt': time,
      'terminalReason': 'ended',
    };
    final previous = record('old', '2026-11-28T10:00:00Z');
    await records.writeAtomic(filename, jsonEncode([previous]));
    var ledger = PzdAdFrequencyController(adStore);
    await PzdAdPracticeRecovery.reconcile(
      adStore: adStore,
      practiceStores: [records],
      ledger: ledger,
      bootTime: DateTime.parse('2026-11-29T10:00:00Z'),
    );
    expect((await ledger.snapshot())!.completedGames, 0);
    final counted = record('counted', '2026-11-29T10:05:00Z');
    final missed = record('missed', '2026-11-29T10:10:00Z');
    final future = record('current', '2026-11-29T11:30:00Z');
    await records.writeAtomic(filename, jsonEncode([previous, counted, missed, future]));
    await ledger.recordCompletion(adCompletionDigest('practice', '$scope:practice-counted'));
    ledger = PzdAdFrequencyController(adStore);
    await PzdAdPracticeRecovery.reconcile(
      adStore: adStore,
      practiceStores: [records],
      ledger: ledger,
      bootTime: DateTime.parse('2026-11-29T11:00:00Z'),
    );
    expect((await ledger.snapshot())!.completedGames, 2);
    expect(await ledger.recordCompletion(adCompletionDigest('practice', '$scope:practice-missed')), isNull);
    expect(await ledger.recordCompletion(adCompletionDigest('practice', '$scope:practice-current')), 3);
  });
}
