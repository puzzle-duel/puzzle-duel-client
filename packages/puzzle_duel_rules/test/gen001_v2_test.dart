import 'package:puzzle_duel_rules/core001_v4.dart';
import 'package:test/test.dart';

void main() {
  test('gen-001.v2 easy is deterministic and pins special count', () {
    final a = generateChallengeV2(profile: V4Difficulty.easy, seed: 42);
    final b = generateChallengeV2(profile: V4Difficulty.easy, seed: 42);
    expect(a.ok, isTrue);
    expect(b.ok, isTrue);
    expect(a.specialIndices, hasLength(5));
    expect(a.specialIndices, b.specialIndices);
    expect(a.state!.toJson(), b.state!.toJson());
    expect(a.state!.offers.length, 3);
    expect(a.state!.futurePieces.length, a.state!.baseMoveLimit + a.state!.bonusCap - 1);
    // First three supply indices are never special.
    for (final idx in a.specialIndices!) {
      expect(idx, greaterThanOrEqualTo(3));
    }
  });

  test('gen-001.v2 medium/hard special budgets 4/3', () {
    final m = generateChallengeV2(profile: V4Difficulty.medium, seed: 7);
    final h = generateChallengeV2(profile: V4Difficulty.hard, seed: 7);
    expect(m.ok, isTrue);
    expect(h.ok, isTrue);
    expect(m.specialIndices, hasLength(4));
    expect(h.specialIndices, hasLength(3));
  });

  test('domain seeds differ by domain', () {
    expect(domainSeed('board', 1), isNot(domainSeed('schedule', 1)));
  });
}
