import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/advertising/pzd_ad_frequency_controller.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';

String _id(int n) => n.toRadixString(16).padLeft(64, '0');

void main() {
  test(
    'first nine mixed games stay ad-free; Wombo shows every two after that',
    () async {
      final ledger = PzdAdFrequencyController(MemoryKvStore());
      for (var i = 1; i <= 9; i++) {
        expect(await ledger.recordWomboCompletion(_id(i)), i);
        expect((await ledger.womboSnapshot())!.eligible, isFalse);
      }
      expect(await ledger.recordWomboCompletion(_id(10)), 10);
      expect((await ledger.womboSnapshot())!.eligible, isTrue);
      expect(await ledger.reserveWomboPresentation(10), isTrue);
      expect(await ledger.confirmWomboPresentation(10), isTrue);
      expect(await ledger.recordWomboCompletion(_id(11)), 11);
      expect((await ledger.womboSnapshot())!.eligible, isFalse);
      expect(await ledger.recordWomboCompletion(_id(12)), 12);
      expect((await ledger.womboSnapshot())!.eligible, isTrue);
    },
  );

  test('duplicate Wombo completion does not increment the counter', () async {
    final ledger = PzdAdFrequencyController(MemoryKvStore());
    expect(await ledger.recordWomboCompletion(_id(1)), 1);
    expect(await ledger.recordWomboCompletion(_id(1)), isNull);
    expect((await ledger.womboSnapshot())!.womboCompleted, 1);
  });

  test('Practice 10/8/6 cadence stays on practice completions', () async {
    final ledger = PzdAdFrequencyController(MemoryKvStore());
    for (var i = 1; i <= 9; i++) {
      await ledger.recordCompletion(_id(100 + i));
    }
    await ledger.recordWomboCompletion(_id(1));
    expect((await ledger.snapshot())!.eligible, isFalse);
    await ledger.recordCompletion(_id(110));
    expect((await ledger.snapshot())!.completedGames, 10);
    expect((await ledger.snapshot())!.eligible, isTrue);
  });
}
