import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/advertising/wombo_ad_ledger.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';

void main() {
  test(
    'first nine Wombo completions stay ad-free and later cadence is every two',
    () async {
      expect(WomboAdLedger.boundaryForCompleted(9), isNull);
      expect(WomboAdLedger.boundaryForCompleted(10), 10);
      expect(WomboAdLedger.boundaryForCompleted(11), isNull);
      expect(WomboAdLedger.boundaryForCompleted(12), 12);

      final ledger = WomboAdLedger(MemoryKvStore());
      for (var i = 1; i <= 9; i++) {
        expect(await ledger.recordCompletion('game-$i'), i);
      }
      expect(await ledger.reserve(10), isFalse);
      expect(await ledger.recordCompletion('game-10'), 10);
      expect(await ledger.reserve(10), isTrue);
      expect(await ledger.reserve(10), isFalse);
      expect(await ledger.recordCompletion('game-10'), 10);
    },
  );
}
