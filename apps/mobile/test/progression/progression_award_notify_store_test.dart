import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_award_notify_store.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';

final class _ThrowingKvStore implements LocalKvStore {
  _ThrowingKvStore({
    this.failWrites = false,
    this.failReads = false,
    Map<String, String>? seed,
  }) : _inner = MemoryKvStore(seed);

  final bool failWrites;
  final bool failReads;
  final MemoryKvStore _inner;

  @override
  Future<bool> exists(String name) => _inner.exists(name);

  @override
  Future<String?> read(String name) async {
    if (failReads) throw StateError('read failed');
    return _inner.read(name);
  }

  @override
  Future<void> writeAtomic(String name, String contents) async {
    if (failWrites) throw StateError('write failed');
    await _inner.writeAtomic(name, contents);
  }

  @override
  Future<List<String>> listFileNames() => _inner.listFileNames();
}

void main() {
  test('tryClaimNotification is atomic under concurrent same-source claims', () async {
    final store = ProgressionAwardNotifyStore(MemoryKvStore());
    const scope = 'verified:player-a';
    const key = 'official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

    final results = await Future.wait([
      for (var i = 0; i < 12; i++)
        store.tryClaimNotification(
          accountScopeKey: scope,
          canonicalSourceKey: key,
        ),
    ]);

    expect(results.where((claimed) => claimed).length, 1);
    expect(
      await store.wasNotified(accountScopeKey: scope, canonicalSourceKey: key),
      isTrue,
    );
  });

  test('concurrent different sources do not lose records', () async {
    final store = ProgressionAwardNotifyStore(MemoryKvStore());
    const scope = 'verified:player-a';
    final keys = [
      for (var i = 0; i < 40; i++)
        'official_series|${i.toString().padLeft(8, '0')}-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
    ];

    final results = await Future.wait([
      for (final key in keys)
        store.tryClaimNotification(
          accountScopeKey: scope,
          canonicalSourceKey: key,
        ),
    ]);

    expect(results.every((claimed) => claimed), isTrue);
    for (final key in keys) {
      expect(
        await store.wasNotified(accountScopeKey: scope, canonicalSourceKey: key),
        isTrue,
      );
    }
  });

  test('beyond advisory capacity still suppresses earlier keys (no eviction)', () async {
    final store = ProgressionAwardNotifyStore(MemoryKvStore());
    const scope = 'verified:player-a';
    final first = 'official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    expect(
      await store.tryClaimNotification(
        accountScopeKey: scope,
        canonicalSourceKey: first,
      ),
      isTrue,
    );

    for (var i = 0; i < ProgressionAwardNotifyStore.maxEntriesAdvisory + 10; i++) {
      final key =
          'official_series|${i.toString().padLeft(8, '0')}-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
      expect(
        await store.tryClaimNotification(
          accountScopeKey: scope,
          canonicalSourceKey: key,
        ),
        isTrue,
      );
    }

    expect(
      await store.tryClaimNotification(
        accountScopeKey: scope,
        canonicalSourceKey: first,
      ),
      isFalse,
    );
  });

  test('write failure fails soft without claiming', () async {
    final store = ProgressionAwardNotifyStore(_ThrowingKvStore(failWrites: true));
    const scope = 'verified:player-a';
    const key = 'official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
    expect(
      await store.tryClaimNotification(
        accountScopeKey: scope,
        canonicalSourceKey: key,
      ),
      isFalse,
    );
  });

  test('corrupt existing file fails closed and is not overwritten', () async {
    const scope = 'verified:player-a';
    const name = 'progression-award-notified.$scope.json';
    final kv = MemoryKvStore({name: '{not-json'});
    final store = ProgressionAwardNotifyStore(kv);
    expect(
      await store.tryClaimNotification(
        accountScopeKey: scope,
        canonicalSourceKey: 'official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      ),
      isFalse,
    );
    expect(await kv.read(name), '{not-json');
  });

  test('read failure fails closed without claiming', () async {
    const scope = 'verified:player-a';
    const name = 'progression-award-notified.$scope.json';
    final kv = _ThrowingKvStore(
      failReads: true,
      seed: {
        name:
            '{"keys":["official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"],"highWaterNotifiedAtMs":1}',
      },
    );
    final store = ProgressionAwardNotifyStore(kv);
    expect(
      await store.tryClaimNotification(
        accountScopeKey: scope,
        canonicalSourceKey: 'official_series|bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      ),
      isFalse,
    );
  });

  test('overlapping store instances serialize the same account claim', () async {
    final kv = MemoryKvStore();
    final a = ProgressionAwardNotifyStore(kv);
    final b = ProgressionAwardNotifyStore(kv);
    const scope = 'verified:player-a';
    const key = 'official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

    final results = await Future.wait([
      a.tryClaimNotification(accountScopeKey: scope, canonicalSourceKey: key),
      b.tryClaimNotification(accountScopeKey: scope, canonicalSourceKey: key),
    ]);
    expect(results.where((claimed) => claimed).length, 1);
  });

  test('legacy list payload remains readable', () async {
    final kv = MemoryKvStore({
      'progression-award-notified.verified:player-a.json':
          '["official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa"]',
    });
    final store = ProgressionAwardNotifyStore(kv);
    expect(
      await store.wasNotified(
        accountScopeKey: 'verified:player-a',
        canonicalSourceKey: 'official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      ),
      isTrue,
    );
    expect(
      await store.tryClaimNotification(
        accountScopeKey: 'verified:player-a',
        canonicalSourceKey: 'official_series|aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      ),
      isFalse,
    );
  });
}
