import 'package:puzzle_duel_rules/core001_v4.dart';
import 'package:test/test.dart';

void main() {
  test('production occupied defaults remain 10/15/22', () {
    expect(V4Difficulty.easy.occupied, 10);
    expect(V4Difficulty.medium.occupied, 15);
    expect(V4Difficulty.hard.occupied, 22);
  });

  test('uatOccupied getter exposes 16/15/18 without mutating enum', () {
    expect(V4Difficulty.easy.uatOccupied, kGameplay2UatOccupiedEasy);
    expect(V4Difficulty.medium.uatOccupied, kGameplay2UatOccupiedMedium);
    expect(V4Difficulty.hard.uatOccupied, kGameplay2UatOccupiedHard);
    expect(kGameplay2UatOccupiedEasy, 16);
    expect(kGameplay2UatOccupiedMedium, 15);
    expect(kGameplay2UatOccupiedHard, 18);
    expect(V4Difficulty.easy.occupied, isNot(kGameplay2UatOccupiedEasy));
  });

  test(
    'occupiedOverride affects generated occupancy; default uses production',
    () {
      const seed = 99;
      final production = generateChallengeV2Raw(
        profile: V4Difficulty.easy,
        seed: seed,
      );
      final uat = generateChallengeV2Raw(
        profile: V4Difficulty.easy,
        seed: seed,
        occupiedOverride: V4Difficulty.easy.uatOccupied,
      );
      expect(production.ok, isTrue);
      expect(uat.ok, isTrue);
      expect(
        occupiedCount(production.state!.cells),
        V4Difficulty.easy.occupied,
      );
      expect(occupiedCount(uat.state!.cells), V4Difficulty.easy.uatOccupied);
      expect(production.state!.toJson(), isNot(uat.state!.toJson()));
    },
  );

  test('COE path honors uat occupied override', () {
    final result = generateChallengeV2WithOpportunity(
      profile: V4Difficulty.medium,
      seed: 7,
      maxCandidates: 6,
      nodeBudget: 600,
      occupiedOverride: V4Difficulty.medium.uatOccupied,
    );
    expect(result.ok, isTrue);
    expect(occupiedCount(result.state!.cells), V4Difficulty.medium.uatOccupied);
  });
}
