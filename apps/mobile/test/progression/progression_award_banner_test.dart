import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

Map<String, Object?> loadAwardFixture() {
  final file = File(
    'test/progression/fixtures/progression_award_receipt.official_series.v1.json',
  );
  return Map<String, Object?>.from(jsonDecode(file.readAsStringSync()) as Map);
}

void main() {
  late Directory temp;
  late TournamentController controller;
  late TournamentCopy copy;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pzd63-banner');
    final identity = PracticeIdentityStore(temp);
    controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'Test',
      ),
      stateDirectory: temp,
      identity: identity,
    );
    copy = const TournamentCopy(Locale('en'));
  });

  tearDown(() async {
    controller.dispose();
    await temp.delete(recursive: true);
  });

  Future<void> flushMicrotasks() async {
    await Future<void>.delayed(Duration.zero);
  }

  test('presents banner from real backend fixture once (dedupe)', () async {
    final award = loadAwardFixture();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNotNull);

    controller.clearAppFeedback(controller.appFeedback!.generation);
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNull);
  });

  test('ignores non-granted or incomplete awards', () async {
    controller.results = {
      'seriesId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'progressionAward': {
        'granted': false,
        'xpDelta': 100,
        'revision': 1,
      },
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNull);

    controller.results = {
      'seriesId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'progressionAward': {
        'xpDelta': 100,
        'level': 2,
        'levelsGained': 1,
        'totalXP': 100,
      },
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNull);
  });

  test('A→B→A account switch clears dedupe; stale epoch does not present', () async {
    final award = loadAwardFixture();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNotNull);

    // Switch account (A→B): clear pending feedback + dedupe.
    controller.markAccountStateUpdated();
    expect(controller.appFeedback, isNull);

    // B has no award in results → no banner.
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': {'granted': false},
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNull);

    // Back to A (A→B→A): new epoch allows same award identity again.
    controller.markAccountStateUpdated();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNotNull);
  });

  test('new results map with different revision notifies again', () async {
    final award = loadAwardFixture();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNotNull);
    controller.clearAppFeedback(controller.appFeedback!.generation);

    final next = Map<String, Object?>.from(award);
    next['revision'] = 2;
    next['awardedTotalXP'] = 200;
    next['previousLevel'] = 2;
    next['awardedLevel'] = 3;
    next['levelsGained'] = 1;
    // Level 3 still neutral frame.
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': next,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNotNull);
  });

  test('controller recreation resets dedupe', () async {
    final award = loadAwardFixture();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(controller.appFeedback, isNotNull);

    final identity = PracticeIdentityStore(temp);
    final fresh = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'Test',
      ),
      stateDirectory: temp,
      identity: identity,
    );
    addTearDown(fresh.dispose);
    fresh.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    fresh.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flushMicrotasks();
    expect(fresh.appFeedback, isNotNull);
  });
}
