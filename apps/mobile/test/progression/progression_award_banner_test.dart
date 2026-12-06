import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_controller.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';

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

  test('dedupes progression award banner by series and revision', () {
    controller.results = {
      'seriesId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'progressionAward': {
        'granted': true,
        'xpDelta': 100,
        'revision': 2,
        'level': 5,
        'levelsGained': 1,
      },
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    expect(controller.appFeedback, isNotNull);
    controller.clearAppFeedback(controller.appFeedback!.generation);
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    expect(controller.appFeedback, isNull);
  });

  test('ignores non-granted or zero xp awards', () {
    controller.results = {
      'seriesId': 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
      'progressionAward': {'granted': false, 'xpDelta': 100, 'revision': 1},
    };
    controller.maybePresentProgressionAwardBanner(
      copy,
      progressionEnabled: true,
    );
    expect(controller.appFeedback, isNull);
  });
}