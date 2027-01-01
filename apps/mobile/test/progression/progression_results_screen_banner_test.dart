import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:puzzle_duel_mobile/tournament/local_kv_store.dart';
import 'package:puzzle_duel_mobile/tournament/practice_identity.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_copy.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_nav.dart';
import 'package:puzzle_duel_mobile/tournament/tournament_uat_app.dart';

Map<String, Object?> loadAwardFixture() {
  final file = File(
    'test/progression/fixtures/progression_award_receipt.official_series.v1.json',
  );
  return Map<String, Object?>.from(jsonDecode(file.readAsStringSync()) as Map);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late MemoryKvStore kv;
  late TournamentController controller;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pzd63-results');
    kv = MemoryKvStore();
    controller = TournamentController(
      config: const UatConfig(
        baseUrl: 'http://127.0.0.1',
        bearer: 'Bearer test',
        playerLabel: 'Test',
      ),
      stateDirectory: temp,
      identity: PracticeIdentityStore(temp),
      kv: kv,
    );
  });

  tearDown(() async {
    controller.dispose();
    await temp.delete(recursive: true);
  });

  testWidgets(
    'ResultsScreen presents award once and detects mutable controller results updates',
    (tester) async {
      final award = loadAwardFixture();
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('en'),
          home: TournamentLocale(
            locale: const Locale('en'),
            child: AnimatedBuilder(
              animation: controller,
              builder: (context, _) => progressionResultsScreenForTest(
                controller: controller,
                progressionEnabled: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      // Same mutable controller receives a new results map after mount.
      controller.results = {
        'seriesId': award['sourceId'],
        'all': 100,
        'onTimeAwarded': false,
        'progressionAward': award,
      };
      controller.notifyListeners();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(controller.appFeedback, isNotNull);
      expect(
        controller.appFeedback!.semanticsKey,
        'progression-series-award',
      );

      controller.clearAppFeedback(controller.appFeedback!.generation);
      await tester.pump();

      controller.results = {
        'seriesId': award['sourceId'],
        'all': 100,
        'onTimeAwarded': false,
        'progressionAward': award,
      };
      controller.notifyListeners();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(controller.appFeedback, isNull);
    },
  );
  testWidgets('durable pending result has no confirmed score or XP banner', (
    tester,
  ) async {
    controller.seriesId = 'pending-series';
    controller.resultsVerificationState = TournamentVerificationState.pending;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        home: TournamentLocale(
          locale: const Locale('en'),
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) => progressionResultsScreenForTest(
              controller: controller,
              progressionEnabled: true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byKey(const Key('results-verification-status')), findsOneWidget);
    expect(find.byKey(const Key('results-verification-refresh')), findsOneWidget);
    expect(find.byKey(const Key('results-score')), findsNothing);
    expect(controller.appFeedback, isNull);

    controller.results = {
      'seriesId': 'pending-series',
      'all': 100,
      'onTimeAwarded': false,
    };
    controller.resultsVerificationState = null;
    controller.notifyListeners();
    await tester.pump();
    expect(find.byKey(const Key('results-verification-status')), findsNothing);
    expect(find.byKey(const Key('results-score')), findsOneWidget);
  });

}
