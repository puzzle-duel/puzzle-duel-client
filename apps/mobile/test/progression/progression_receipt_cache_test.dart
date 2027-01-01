import 'package:flutter_test/flutter_test.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_math.dart';
import 'package:puzzle_duel_mobile/progression/domain/progression_rule.dart';
import 'package:puzzle_duel_mobile/tournament/public_profile.dart';

PrivateProgression snapshot(int xp, int revision) {
  final value = ProgressionMath.snapshotForXp(xp);
  return PrivateProgression(
    level: value.level,
    frameTier: value.frameTier,
    totalXP: xp,
    xpIntoLevel: value.xpIntoLevel,
    xpRequiredForNextLevel: value.levelCost,
    ruleVersion: ProgressionRule.version,
    revision: revision,
  );
}

OwnPublicSettings settings(PrivateProgression? progression) => OwnPublicSettings(
  publicId: 'local-test-player',
  nickname: 'Test',
  profileRevision: 1,
  showcase: const [],
  tournamentRecords: const [],
  tournamentRecordsVisible: false,
  visibilityTermsAccepted: false,
  visibilityTermsApproved: false,
  progression: progression,
);

void main() {
  final cache = PublicProfileCache.instance;
  tearDown(() => cache.invalidate(-1));

  test('verified Wombo award before settings GET keeps full profile XP', () {
    cache.invalidate(100);
    cache.replaceProgression(100, snapshot(45, 2));
    expect(cache.own, isNull);
    expect(cache.progressionForEpoch(100)?.totalXP, 45);
    cache.publish(100, settings(snapshot(0, 1)));
    expect(cache.own?.progression?.totalXP, 45);
    expect(cache.own?.progression?.revision, 2);
  });

  test('newer cross-mode award wins; old receipts and account switch fenced', () {
    cache.invalidate(110);
    cache.publish(110, settings(snapshot(30, 2)));
    cache.replaceProgression(110, snapshot(145, 4));
    cache.replaceProgression(110, snapshot(75, 3));
    cache.publish(110, settings(snapshot(75, 3)));
    expect(cache.progressionForEpoch(110)?.totalXP, 145);
    cache.invalidate(111);
    cache.replaceProgression(110, snapshot(200, 5));
    cache.publish(110, settings(snapshot(200, 5)));
    expect(cache.progressionForEpoch(110), isNull);
    expect(cache.progressionForEpoch(111), isNull);
  });
}
