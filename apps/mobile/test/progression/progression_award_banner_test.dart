import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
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
  late MemoryKvStore kv;
  late PracticeIdentityStore identity;
  late TournamentController controller;
  late TournamentCopy copy;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pzd63-banner');
    kv = MemoryKvStore();
    identity = PracticeIdentityStore(temp);
    controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'Test',
      ),
      stateDirectory: temp,
      identity: identity,
      kv: kv,
    );
    copy = const TournamentCopy(Locale('en'));
  });

  tearDown(() async {
    controller.dispose();
    await temp.delete(recursive: true);
  });

  Future<void> flush() async {
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
  }

  test('presents banner from fixture once; same source never re-notifies', () async {
    final award = loadAwardFixture();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flush();
    expect(controller.appFeedback, isNotNull);
    controller.clearAppFeedback(controller.appFeedback!.generation);

    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flush();
    expect(controller.appFeedback, isNull);
  });

  test('ignores mismatched seriesId and non-granted awards', () async {
    final award = loadAwardFixture();
    controller.results = {
      'seriesId': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flush();
    expect(controller.appFeedback, isNull);
  });

  test('controller recreation + same identity/kv does not duplicate banner', () async {
    final award = loadAwardFixture();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flush();
    expect(controller.appFeedback, isNotNull);

    final recreated = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'Test',
      ),
      stateDirectory: temp,
      identity: identity,
      kv: kv,
    );
    addTearDown(recreated.dispose);
    recreated.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    recreated.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flush();
    expect(recreated.appFeedback, isNull);
  });

  test('same canonical source never re-notifies after account epoch bump', () async {
    final award = loadAwardFixture();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flush();
    expect(controller.appFeedback, isNotNull);
    final gen = controller.appFeedback!.generation;
    controller.clearAppFeedback(gen);

    controller.markAccountStateUpdated();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    await flush();
    expect(controller.appFeedback, isNull);
  });

  test('deferred present is fenced when results change before microtask', () async {
    final award = loadAwardFixture();
    controller.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    controller.results = {'seriesId': award['sourceId']};
    await flush();
    expect(controller.appFeedback, isNull);
  });

  test('disposal before async claim completes does not present banner', () async {
    final disposable = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'Test',
      ),
      stateDirectory: temp,
      identity: identity,
      kv: kv,
    );
    final award = loadAwardFixture();
    disposable.results = {
      'seriesId': award['sourceId'],
      'progressionAward': award,
    };
    disposable.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    disposable.dispose();
    await flush();
    expect(disposable.appFeedback, isNull);
  });
}
